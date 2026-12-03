# DebSecOS Mirror (Android)

Sends your phone's screen to a DebSecOS desktop. Nothing else.

- Kotlin, framework only (no AndroidX, no Compose, no Google Play Services) – small and debloated.
- minSdk 29 (Android 10), targetSdk 36.
- Hardware H.264 encoding (`MediaCodec`), TLS 1.3, pairing with the 6-digit code shown on the desktop, certificate pinned afterwards. Protocol: [../docs/mirroring.md](../docs/mirroring.md).
- Liquid glass on the single control card (Android 13+, AGSL). Off when battery saver is on, flat card on older Android.
- One screen: pick desktop → (first time) code → one round button. Long-press a desktop to forget the pairing.

## Build

```sh
./gradlew assembleDebug          # needs the Android SDK (ANDROID_HOME)
```

CI builds the debug APK on every push and attaches it as the artifact `debsecos-mirror-apk`.

## Not included on purpose

Remote control, audio, file transfer, notifications. See docs/mirroring.md.
