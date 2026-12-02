# Pocket Operator — Mobile Application (Flutter)

Pocket Operator is a voice-and-text AI-powered sandbox meal ordering assistant built with Flutter, GetX (feature-first MVVM), and Material 3 for the Lynky Tech Full Stack Mobile Application Developer Assessment.

> **Backend Mode Status**: This Flutter frontend defaults to `USE_MOCK_API=false` (`RealApiService` targeting the Node.js + Gemini backend via `DioClient`). A development-only `MockApiService` (`USE_MOCK_API=true`, backed by `assets/catalog.json`) is retained for isolated UI/unit tests (`MockModeBanner` renders `SizedBox.shrink()` to preserve layout).

---

## Architecture Overview

Feature-first MVVM with GetX:

```text
lib/
├── main.dart
├── app/
│   ├── bindings/initial_binding.dart      # Switches MockApiService vs RealApiService via AppConfig
│   ├── routes/                            # Named GetX routes & page bindings
│   └── theme/app_theme.dart               # Material 3 light neutral / deep navy / teal theme
├── core/
│   ├── config/app_config.dart             # --dart-define configuration (USE_MOCK_API, API_BASE_URL, REQUEST_TIMEOUT_SECONDS)
│   ├── constants/                         # ApiConstants & StorageKeys
│   ├── errors/app_exception.dart          # Typed error & STALE_PROPOSAL holder
│   ├── network/dio_client.dart            # Dio client (127.0.0.1 -> 10.0.2.2 fallback) & structured error mapping
│   ├── services/
│   │   ├── maps_service.dart              # Android geo: intent + HTTPS Maps fallback + coordinate validation
│   │   ├── speech_service.dart            # Push-to-talk en_IN / ta_IN STT with permission & lifecycle safety
│   │   └── storage_service.dart           # Persistent sessionId, chat_history_v1, activeProposalId, idempotencyKey
│   ├── utils/language_helper.dart           # English / Tamil / Tanglish script detection & friendly error localization
│   └── widgets/                           # MockModeBanner & reusable Loading/Empty/Error views
├── data/
│   ├── models/                            # Strongly typed immutable request/response models
│   ├── repositories/                      # AssistantRepository & OrderRepository
│   └── services/
│       ├── api_service.dart               # Shared API interface
│       ├── mock_api_service.dart          # Dev-only offline sample service backed by assets/catalog.json
│       └── real_api_service.dart          # Node.js REST API client
└── features/
    ├── assistant/                         # Main chat UI, voice composer, suggested prompts
    ├── order_review/                      # Explicit proposal review, stale handling, success card
    ├── order_history/                     # Backend-backed confirmed sandbox orders + directions
    └── agent_activity/                    # Observable run trace, tool inputs, outcomes, clipboard JSON export
```

---

## Prerequisites

- Flutter SDK `3.49.x` (Dart `3.12.x`)
- Android SDK / Android Studio (API 35/36 build tools, Gradle `9.1.0`, JDK 17)
- Android emulator or physical Android device (for voice recognition & Maps intent testing)

---

## Environment Configuration (`--dart-define`)

| Variable | Default | Description |
| --- | --- | --- |
| `USE_MOCK_API` | `false` | `false` binds `RealApiService` (never falls back silently to mock); `true` binds `MockApiService`. |
| `API_BASE_URL` | `http://127.0.0.1:3000` | Node.js backend base URL (automatically tries `http://10.0.2.2:3000` on connection failure when omitted). |
| `REQUEST_TIMEOUT_SECONDS` | `20` | Dio connect/send/receive timeout in seconds (`sendChat` enforces at least `65s` receive timeout). |

### Backend URL Examples
- **Android Emulator** -> local Node.js backend on host machine:
  `--dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=http://10.0.2.2:3000`
- **Physical Android Device over LAN**:
  `--dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=http://<YOUR_PC_LAN_IP>:3000`
- **Physical Android Device via USB/Wireless (`adb reverse`)**:
  Run `adb reverse tcp:3000 tcp:3000`, then run `flutter run` (uses default `http://127.0.0.1:3000`).
- **Production / Hosted HTTPS Backend**:
  `--dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=https://api.example.com`

---

## Development-Only Cleartext HTTP Configuration

- `android/app/src/main/AndroidManifest.xml` does **not** set `android:usesCleartextTraffic="true"`. Release builds enforce HTTPS by default.
- `android/app/src/debug/AndroidManifest.xml` + `android/app/src/debug/res/xml/network_security_config.xml` enable cleartext HTTP **exclusively for debug builds** so local `http://10.0.2.2:3000`, `http://127.0.0.1:3000`, and LAN HTTP testing work without loosening release security.
- If you must test a `--release` APK against a local non-HTTPS server, either use `https://`, run `adb reverse tcp:3000 tcp:3000`, or use HTTPS hosting.

---

## Install, Run, Test & Build Commands

```bash
# 1. Install dependencies
flutter pub get

# 2. Format & static analysis
dart format .
flutter analyze

# 3. Run unit & widget tests (23 tests)
flutter test

# 4. Run against local Node.js + Gemini backend (default live mode)
flutter run

# 5. Run explicitly against Android Emulator backend host alias
flutter run --dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=http://10.0.2.2:3000

# 6. Run in offline Mock Mode (dev/testing only)
flutter run --dart-define=USE_MOCK_API=true

# 7. Build installable Android release APK
flutter build apk --release --dart-define=USE_MOCK_API=false --dart-define=API_BASE_URL=https://your-backend-host.example.com
```

Built APK output path:
`build/app/outputs/flutter-apk/app-release.apk`

> **Windows IPv6 / Gradle Note**: On networks with broken IPv6 routing, set `JAVA_TOOL_OPTIONS="-Djava.net.preferIPv4Stack=true"` before running `flutter build apk --release` so Gradle wrapper and Maven artifact downloads prefer IPv4.

---

## Known Limitations

1. **Sandbox Prototype Only**: All meals, prices (INR), restaurants, and pickup orders are fictional; there are no real purchases, payments, deliveries, or Swiggy/Zomato integrations.
2. **Release Cleartext HTTP**: `--release` APKs enforce HTTPS by default unless tunneling over `adb reverse` or deploying behind HTTPS.
3. **Speech Recognition on Emulators / Offline Devices**: Emulators or devices without Google Speech Services / Tamil speech packs fall back cleanly to English voice or editable text input.
4. **External Maps App Availability**: Devices without a native `geo:` Maps handler automatically fall back to HTTPS Google Maps in the external browser (`Browser fallback opened`).
