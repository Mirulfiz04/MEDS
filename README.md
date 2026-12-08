# MEDS — Multimodal Emotion Detection System

MEDS is an Android app for emotional-wellness monitoring. During a session it
reads your facial expression with the phone camera. It can also combine that
with heart rate and SpO2 from an ESP32 sensor, plus a short voice check-in, and
turns the results into history, charts and AI-written insights.

> MEDS is a final-year Software Engineering project (UTeM). It is for
> emotional awareness and research only. It is **not** a medical device and
> does not diagnose anything.

## Start here: which doc is for you?

| I want to... | Read |
|---|---|
| **Try the app** (tester) | [docs/TESTER_GUIDE.md](docs/TESTER_GUIDE.md): install the APK or open the website, then what to test and how to report bugs |
| **Learn how to use MEDS** | [docs/USER_GUIDE.md](docs/USER_GUIDE.md): every screen and the session flow |
| **Run or change the code** | [Developer setup](#developer-setup) below |
| **Understand the backend** (database, security rules, admin) | [BACKEND.md](BACKEND.md) |
| **Set up AI summaries** (Claude key, `ai-proxy`) | [AI_SETUP.md](AI_SETUP.md) |
| **Set up email export** (Resend or SendGrid) | [EMAIL_EXPORT_SETUP.md](EMAIL_EXPORT_SETUP.md) |
| **Use or deploy the web version** | [docs/WEB.md](docs/WEB.md) |
| **Build a signed release** (keystore, app ID, GitHub Release, Play Store) | [docs/RELEASE.md](docs/RELEASE.md) |
| **Retrain the emotion models** | [training/README_TRAINING.md](training/README_TRAINING.md) |

## Try it

- **Android app:** download the latest APK from the
  [Releases page](https://github.com/Mirulfiz04/MEDS/releases/latest)
  (see the tester guide for install steps). If there is no release yet, the
  APK from the latest successful run in the
  [Actions tab](https://github.com/Mirulfiz04/MEDS/actions) works too.
- **Web:** <https://mirulfiz04.github.io/MEDS/>. Everything works except live
  camera detection, voice check-in and the ESP32 sensor, which need the Android
  app. See [docs/WEB.md](docs/WEB.md).
- **iPhone:** no app yet. Use the web version.

## Features

| Feature | How it works |
|---|---|
| **Camera emotion detection** | On-device. ML Kit finds your face and a TensorFlow Lite model (`assets/model.tflite`) classifies the expression. Camera frames are not uploaded. |
| **Voice check-in** | Optional "Are you OK?" prompt during a session. Records 3 s of audio in memory, classifies its tone on-device (`assets/voice_model.tflite`) and blends it into the emotion for a few seconds. Audio is never saved or uploaded. |
| **ESP32 heart-rate / SpO2 sensor** | Optional. Connects over Wi-Fi (default `http://192.168.4.1`, the `MEDS_ESP32` hotspot) or Bluetooth LE (device name `MEDS_ESP32`). A baseline BPM is measured before the session. Note: the Wi-Fi / Bluetooth / Simulated picker is in `settings_screen.dart`, which no menu currently opens, so the app uses Wi-Fi. |
| **Camera-only mode** | Turn the heart-rate sensor off in Session Readiness, and emotion detection still works. |
| **Simulated sensor** | Fake heart-rate readings for demos and the emulator (`SensorTransport.simulated`; needs the settings screen above to be reachable). |
| **History, analytics, insights** | Each session saves one reading every 5 s and appears in history, charts, weekly trends and emotion distribution. |
| **AI insights** | Session summaries, per-user insights and admin trend reports, written by Claude through the `ai-proxy` Edge Function. |
| **Data export** | Email your data as PDF and/or CSV, or share it as a file. |
| **Notifications** | Session completed, AI summary ready, weekly trends, sensor/camera alerts. |
| **Admin panel** | Users with `role = 'admin'` get a separate app: dashboard, all sessions, insights and AI reports, user management (add, block, delete), system status. |

## Architecture

```mermaid
flowchart LR
  subgraph Phone["Android app (Flutter)"]
    Cam[Camera + ML Kit + TFLite] --> Ctrl[LiveSessionController]
    Mic[Mic + voice TFLite] --> Ctrl
    S[ESP32 over Wi-Fi / BLE] --> Ctrl
  end
  Ctrl -- "reading every 5 s" --> SB[(Supabase: Auth, Postgres + RLS, Storage)]
  Phone -- "functions.invoke" --> EF[Edge Functions]
  EF --> Claude[Claude API]
  EF --> Mail[Resend / SendGrid]
```

- **Flutter app** (`lib/`): `screens/` (UI), `viewmodels/` (state),
  `services/` (Supabase, sensors, ML, AI, export), `models/`, `widgets/`. One
  codebase builds both the Android app and the website; phone-only code
  (camera ML, Bluetooth, notifications) is swapped for stubs in the web build.
- **Backend**: Supabase. Tables, RLS policies and functions live in the
  `supabase_setup*.sql` files, and Edge Functions in `supabase/functions/`.
  See **[BACKEND.md](BACKEND.md)** for the full picture.
- **AI**: **[AI_SETUP.md](AI_SETUP.md)**. The app holds no API key.
- **Email export**: **[EMAIL_EXPORT_SETUP.md](EMAIL_EXPORT_SETUP.md)**.
- **Web**: **[docs/WEB.md](docs/WEB.md)**.
- **Model training**: `training/` (Python). See
  [training/README_TRAINING.md](training/README_TRAINING.md).

## Developer setup

You need Flutter **3.38.3** (the version CI uses), Java 17 and the Android SDK.
The camera model and Bluetooth need a physical Android phone. On the emulator, use camera-only mode.

```bash
git clone https://github.com/Mirulfiz04/MEDS.git
cd MEDS
flutter pub get
flutter run            # debug build on a connected phone
flutter analyze
flutter test
```

The app talks to the live Supabase project (`lib/services/supabase_service.dart`).
The publishable key in that file is meant to be public, because the database's
RLS rules enforce security. To use your own Supabase project instead, run the
SQL files in the order listed in
[BACKEND.md §5](BACKEND.md#5-where-the-backend-is-defined), then follow
AI_SETUP.md and EMAIL_EXPORT_SETUP.md.

Backend security tests: `cd supabase/tests && npm install && npm test`.

**iPhone (on a Mac).** The repo has no `ios/` folder yet. Generate it, then put
the MEDS icon and launch screen into it:

```bash
flutter create --platforms=ios --project-name meds_flutter_no_python .
sh tool/ios_icon.sh
```

The generated folder has no camera or microphone permission text and no signing
setup, so add those in Xcode before running on a phone.

## CI/CD

`.github/workflows/ci.yml` runs on every pull request and every push to `main`:

| Job | What it does |
|---|---|
| `flutter` | `flutter analyze` (errors fail the run, lint hints don't) and `flutter test` |
| `python` | Runs the `training/test_*.py` self-checks |
| `edge-functions` | `deno check` on the Edge Functions |
| `ios-build` | Experimental iOS compile check; never fails the run |
| `android-apk` | On push to `main`: builds the release APK, downloadable from the run page |
| `deploy-functions` | On push to `main`: deploys `supabase/functions/*` (needs the `SUPABASE_ACCESS_TOKEN` secret) |

A separate workflow, `.github/workflows/web.yml`, builds the website and
publishes it to GitHub Pages on every push to `main`.

The APK is signed with the release keystore when the `ANDROID_KEYSTORE_*`
secrets are set, and with the debug key otherwise (fine for testers, not for
the Play Store). See [docs/RELEASE.md](docs/RELEASE.md).

## Known limitations

- Live emotion detection, voice check-in and the ESP32 sensor work only in the
  Android app, not in the browser.
- The Wi-Fi / Bluetooth / Simulated sensor picker (`settings_screen.dart`) isn't
  reachable from any menu yet, so the app uses Wi-Fi to talk to the sensor.

## Contributing and license

See [CONTRIBUTING.md](CONTRIBUTING.md). In short: branch from `main`, run
`flutter analyze` and `flutter test`, and open a pull request. CI must be green
before merging, and pushes to `main` redeploy the Edge Functions and the
website.

MEDS is released under the [MIT License](LICENSE).
