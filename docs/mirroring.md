# Phone mirroring

Goal: the **real phone screen** live on the desktop, in the OS design – not just notifications. The Android app does exactly one thing: send the screen. No file transfer, no notification sync, no remote control (see "Not included").

## Flow

1. User opens **Phone** on the desktop (capsule or launcher) → `debsecos-mirror` starts, shows a 6-digit code and announces itself on the local network (mDNS `_debsecos-mirror._tcp`).
2. User opens **DebSecOS Mirror** on Android → the desktop appears in the list → tap → enter code.
3. Android asks for screen capture permission (system dialog, required by Android).
4. The screen appears in a floating, rounded window on the desktop. Stop from the phone notification, the app, or the capsule.

## Protocol (v1)

- Transport: TCP + **TLS 1.3**. The desktop creates a self-signed certificate once (`~/.local/share/debsecos/mirror/`).
- Pairing: phone sends `HMAC-SHA256(key = code, msg = SHA-256(server certificate DER))`. The desktop checks it against its own certificate. A man-in-the-middle presents a different certificate, so the HMAC fails. After one failed attempt the code is replaced.
- After pairing the phone pins the certificate fingerprint (trust on first pairing); later connections need no code.
- Messages after the TLS handshake:
  - Phone → desktop, one JSON line: `{"v":1,"auth":"<hex hmac>","name":"Pixel 8","w":1080,"h":2400}`
  - Desktop → phone, one JSON line: `{"ok":true}` or `{"ok":false,"reason":"..."}`
  - Then video packets: `uint32 length (big endian) | uint64 pts_us | uint8 flags (1=config, 2=keyframe) | H.264 Annex-B payload`.
- Video: H.264, hardware encoder via `MediaCodec`, max 1920 px on the long side, 30 fps, 6 Mbit/s, keyframe every 2 s.

## Not included (on purpose)

- **Control** from the desktop (mouse/keyboard): would need an Accessibility Service on the phone – a large permission. Use `scrcpy` over USB if you need control (`sudo apt install scrcpy`; recommended by `debsecos-tools`, not in the ISO because its install script downloads a file from GitHub).
- **Audio**: possible from Android 10 via playback capture; later, if wanted.
- **iPhone**: view only via UxPlay (Phase 5).
