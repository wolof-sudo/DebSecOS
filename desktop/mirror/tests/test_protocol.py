"""End-to-end protocol test: a fake phone pairs with a code, sends packets,
then reconnects with the stored device key. Also checks a wrong code and a
man-in-the-middle tag (computed over another certificate) are rejected."""
import hashlib
import json
import socket
import ssl
import sys
import tempfile
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import debsecos_mirror as m  # noqa: E402


def phone(port, secret, device_id="dev1", fp_override=None, packets=3):
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
    ctx.check_hostname = False
    ctx.verify_mode = ssl.CERT_NONE   # the real app pins the fingerprint instead
    with socket.create_connection(("127.0.0.1", port)) as raw, ctx.wrap_socket(raw) as s:
        fp = fp_override or hashlib.sha256(s.getpeercert(binary_form=True)).digest()
        f = s.makefile("rwb")
        hello = {"v": 1, "id": device_id, "name": "Test", "w": 1080, "h": 2400, "auth": m.auth_tag(secret, fp)}
        f.write((json.dumps(hello) + "\n").encode()); f.flush()
        reply = json.loads(f.readline())
        if reply.get("ok"):
            f.write(m.HEADER.pack(10, 0, m.FLAG_CONFIG) + b"\x00\x00\x00\x01" + b"g" * 6)
            for i in range(packets):
                f.write(m.HEADER.pack(5, i * 33333, m.FLAG_KEYFRAME if i == 0 else 0) + b"\x00\x00\x01e" + bytes([i]))
            f.flush()
        return reply


def run():
    tmp = Path(tempfile.mkdtemp())
    m.RUN_DIR = tmp / "run"
    sinks = []

    def factory():
        s = m.NullSink(); sinks.append(s); return s

    started = threading.Event()
    box = {}

    def ready(port, pairing, fp):
        box.update(port=port, pairing=pairing, fp=fp); started.set()

    t = threading.Thread(target=lambda: m.serve(0, factory, data_dir=tmp / "data", ready=ready), daemon=True)
    t.start(); assert started.wait(10)
    port, pairing = box["port"], box["pairing"]

    # 1. wrong code is rejected and burns the code
    old = pairing.code
    r = phone(port, "000000" if old != "000000" else "111111"); time.sleep(0.2)
    assert r == {"ok": False, "reason": "pairing failed"}, r
    assert pairing.code != old, "code must change after a failed attempt"

    # 2. MITM: correct code but tag over a different certificate
    r = phone(port, pairing.code, fp_override=hashlib.sha256(b"attacker cert").digest()); time.sleep(0.2)
    assert not r["ok"], "MITM tag must be rejected"

    # 3. correct code pairs, returns a device key, packets arrive
    r = phone(port, pairing.code); time.sleep(0.3)
    assert r["ok"] and len(r["key"]) == 64, r
    assert sinks[-1].packets == 4 and sinks[-1].bytes == 25, (sinks[-1].packets, sinks[-1].bytes)
    key = r["key"]

    # 4. reconnect with device key, no code needed
    r = phone(port, key); time.sleep(0.3)
    assert r == {"ok": True}, r

    # 5. key for another device id is not accepted
    r = phone(port, key, device_id="other"); time.sleep(0.2)
    assert not r["ok"]

    # 6. rate limit: 5 failures block pairing, even with the right code
    for _ in range(4):
        phone(port, "x"); time.sleep(0.1)
    r = phone(port, pairing.code); time.sleep(0.2)
    assert r == {"ok": False, "reason": "try again later"}, r

    # 7. state file for the shell exists
    state = json.loads((m.RUN_DIR / "mirror.json").read_text())
    assert state["status"] == "waiting" and len(state["code"]) == 6
    # 8. private files are not world-readable
    assert ((tmp / "data/key.pem").stat().st_mode & 0o077) == 0
    assert ((tmp / "data/devices.json").stat().st_mode & 0o077) == 0
    print("all mirror protocol tests passed")


if __name__ == "__main__":
    run()
