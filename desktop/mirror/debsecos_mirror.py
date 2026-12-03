#!/usr/bin/env python3
"""debsecos-mirror – receive an Android phone's screen from the DebSecOS Mirror app.

Protocol v1 (see docs/mirroring.md):
  TLS 1.3 with a self-signed certificate; the phone authenticates with
  HMAC-SHA256(key=<6-digit code or paired device key>, msg=SHA-256(cert DER)).
  Then: one JSON line each way, followed by video packets
  [uint32 len][uint64 pts_us][uint8 flags][H.264 Annex-B payload].

Runs only while open (principle 2). Writes its state for the shell to
$XDG_RUNTIME_DIR/debsecos/mirror.json.
"""
import argparse
import hashlib
import hmac
import json
import os
import secrets
import socket
import ssl
import struct
import subprocess
import sys
import time
from pathlib import Path

SERVICE_TYPE = "_debsecos-mirror._tcp.local."
PROTOCOL_VERSION = 1
HEADER = struct.Struct(">IQB")
MAX_PACKET = 8 * 1024 * 1024
FLAG_CONFIG = 1
FLAG_KEYFRAME = 2

DATA_DIR = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "debsecos/mirror"
RUN_DIR = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "debsecos"


# ---------- identity & pairing ----------

def ensure_certificate(data_dir: Path):
    data_dir.mkdir(parents=True, exist_ok=True)
    os.chmod(data_dir, 0o700)
    cert, key = data_dir / "cert.pem", data_dir / "key.pem"
    if not cert.exists() or not key.exists():
        subprocess.run(
            ["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1",
             "-nodes", "-keyout", str(key), "-out", str(cert), "-days", "3650",
             "-subj", "/CN=" + socket.gethostname() + " (DebSecOS Mirror)"],
            check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        os.chmod(key, 0o600)
    der = ssl.PEM_cert_to_DER_cert(cert.read_text())
    return cert, key, hashlib.sha256(der).digest()


def auth_tag(secret: str, fingerprint: bytes) -> str:
    return hmac.new(secret.encode(), fingerprint, hashlib.sha256).hexdigest()


class Pairing:
    """One-time code for new phones, stored keys for paired phones."""

    def __init__(self, data_dir: Path):
        self.path = data_dir / "devices.json"
        self.devices = json.loads(self.path.read_text()) if self.path.exists() else {}
        self.new_code()

    def new_code(self):
        self.code = f"{secrets.randbelow(10**6):06d}"

    # Brute force guard: after 5 failed attempts within 60 s, refuse all pairing for 60 s.
    failures: list = []
    blocked_until = 0.0

    def blocked(self, now: float) -> bool:
        return now < self.blocked_until

    def failed(self, now: float):
        self.failures = [t for t in self.failures if now - t < 60] + [now]
        if len(self.failures) >= 5:
            self.blocked_until = now + 60
            self.failures = []

    def save(self):
        tmp = self.path.with_suffix(".tmp")
        tmp.write_text(json.dumps(self.devices, indent=1))
        os.chmod(tmp, 0o600)
        tmp.replace(self.path)

    def check(self, hello: dict, fingerprint: bytes):
        """Return (ok, reply_dict)."""
        now = time.monotonic()
        if self.blocked(now):
            return False, {"ok": False, "reason": "try again later"}
        device_id = str(hello.get("id", ""))[:64]
        tag = str(hello.get("auth", ""))
        known = self.devices.get(device_id)
        if known and hmac.compare_digest(tag, auth_tag(known["key"], fingerprint)):
            return True, {"ok": True}
        if hmac.compare_digest(tag, auth_tag(self.code, fingerprint)):
            key = secrets.token_hex(32)
            self.devices[device_id] = {"key": key, "name": str(hello.get("name", "Phone"))[:64]}
            self.save()
            self.new_code()
            return True, {"ok": True, "key": key}
        # wrong code (or a man-in-the-middle): burn the code
        self.failed(now)
        self.new_code()
        return False, {"ok": False, "reason": "pairing failed"}


# ---------- state for the shell ----------

def write_state(**state):
    RUN_DIR.mkdir(parents=True, exist_ok=True)
    tmp = RUN_DIR / "mirror.json.tmp"
    tmp.write_text(json.dumps(state))
    tmp.replace(RUN_DIR / "mirror.json")


# ---------- video ----------

class NullSink:
    """Counts packets; used for tests and --no-video."""

    def __init__(self):
        self.packets = 0
        self.bytes = 0

    def start(self, w, h, name):
        pass

    def push(self, pts_us, flags, payload):
        self.packets += 1
        self.bytes += len(payload)

    def stop(self):
        print(f"received {self.packets} packets, {self.bytes} bytes", flush=True)


class GstSink:
    """appsrc ! h264parse ! decodebin ! videoconvert ! autovideosink (VA-API when available)."""

    def __init__(self):
        import gi
        gi.require_version("Gst", "1.0")
        from gi.repository import Gst
        Gst.init(None)
        self.Gst = Gst
        self.pipeline = None

    def start(self, w, h, name):
        Gst = self.Gst
        self.pipeline = Gst.parse_launch(
            "appsrc name=src is-live=true format=time do-timestamp=false "
            "caps=video/x-h264,stream-format=byte-stream,alignment=au ! "
            "h264parse ! decodebin ! videoconvert ! autovideosink sync=false")
        self.src = self.pipeline.get_by_name("src")
        self.pipeline.set_state(Gst.State.PLAYING)

    def push(self, pts_us, flags, payload):
        buf = self.Gst.Buffer.new_wrapped(payload)
        if not flags & FLAG_CONFIG:
            buf.pts = pts_us * 1000
        self.src.emit("push-buffer", buf)

    def stop(self):
        if self.pipeline:
            self.src.emit("end-of-stream")
            self.pipeline.set_state(self.Gst.State.NULL)


# ---------- server ----------

def read_line(f, limit=4096) -> dict:
    line = f.readline(limit)
    if not line.endswith(b"\n"):
        raise ValueError("bad hello")
    return json.loads(line)


def read_exact(f, n) -> bytes:
    data = f.read(n)
    if data is None or len(data) != n:
        raise EOFError
    return data


def handle(conn: ssl.SSLSocket, pairing: Pairing, fingerprint: bytes, sink_factory):
    f = conn.makefile("rwb")
    hello = read_line(f)
    if hello.get("v") != PROTOCOL_VERSION:
        f.write(b'{"ok":false,"reason":"version"}\n'); f.flush()
        return
    ok, reply = pairing.check(hello, fingerprint)
    f.write((json.dumps(reply) + "\n").encode()); f.flush()
    if not ok:
        write_state(status="waiting", code=pairing.code, error="pairing failed")
        return
    name = str(hello.get("name", "Phone"))[:64]
    w, h = int(hello.get("w", 0)), int(hello.get("h", 0))
    write_state(status="mirroring", device=name, width=w, height=h)
    sink = sink_factory()
    sink.start(w, h, name)
    try:
        while True:
            length, pts, flags = HEADER.unpack(read_exact(f, HEADER.size))
            if length > MAX_PACKET:
                raise ValueError("packet too large")
            sink.push(pts, flags, read_exact(f, length))
    except (EOFError, ConnectionError, ssl.SSLError):
        pass
    finally:
        sink.stop()


def advertise(port: int, fingerprint: bytes):
    try:
        from zeroconf import ServiceInfo, Zeroconf
    except ImportError:
        print("python3-zeroconf missing – phone must enter the address manually", file=sys.stderr)
        return None
    host = socket.gethostname()
    info = ServiceInfo(SERVICE_TYPE, f"{host}.{SERVICE_TYPE}", port=port,
                       properties={"v": str(PROTOCOL_VERSION), "fp": fingerprint.hex()[:16]},
                       server=f"{host}.local.")
    zc = Zeroconf()
    zc.register_service(info)
    return zc, info


def serve(port: int, sink_factory, once=False, data_dir: Path = DATA_DIR, ready=None):
    cert, key, fingerprint = ensure_certificate(data_dir)
    pairing = Pairing(data_dir)
    ctx = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    ctx.minimum_version = ssl.TLSVersion.TLSv1_3
    ctx.load_cert_chain(cert, key)

    sock = socket.create_server(("", port), family=socket.AF_INET6, dualstack_ipv6=True) \
        if socket.has_dualstack_ipv6() else socket.create_server(("", port))
    port = sock.getsockname()[1]
    zc = advertise(port, fingerprint) if not once else None
    print(f"DebSecOS Mirror on port {port} – pairing code {pairing.code}", flush=True)
    write_state(status="waiting", code=pairing.code, port=port)
    if ready:
        ready(port, pairing, fingerprint)
    try:
        while True:
            raw, addr = sock.accept()
            raw.settimeout(30)
            try:
                with ctx.wrap_socket(raw, server_side=True) as conn:
                    conn.settimeout(10)
                    handle(conn, pairing, fingerprint, sink_factory)
            except (ssl.SSLError, ValueError, OSError, json.JSONDecodeError) as e:
                print(f"connection from {addr[0]} closed: {e}", file=sys.stderr)
            write_state(status="waiting", code=pairing.code, port=port)
            print(f"waiting – pairing code {pairing.code}", flush=True)
            if once:
                break
    finally:
        if zc:
            zc[0].unregister_service(zc[1]); zc[0].close()
        sock.close()
        (RUN_DIR / "mirror.json").unlink(missing_ok=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--port", type=int, default=47100)
    ap.add_argument("--no-video", action="store_true", help="count packets instead of showing them")
    args = ap.parse_args()
    sink_factory = NullSink if args.no_video else GstSink
    try:
        serve(args.port, sink_factory)
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
