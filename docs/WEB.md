# MEDS on the web

The same Flutter code that builds the Android app also builds a website, so
people can try MEDS from a link on a laptop or iPhone.

**Live site:** <https://mirulfiz04.github.io/MEDS/> (after the setup below)

## What works on the web

| Works in the browser | Android app only |
|---|---|
| Sign up, sign in, forgot password | Voice check-in ("Are you OK?") |
| **Live session with webcam emotion detection** (camera-only) | ESP32 sensor (Wi-Fi or Bluetooth) |
| Home, History, Insights, session details and charts | OS notifications (in-app notifications still show) |
| AI summaries and insights (via the `ai-proxy` function) | |
| Profile, edit profile, profile picture upload | |
| Settings, theme, notification preferences | |
| Email export, and "share as file" (browser share/download) | |
| Admin screens | |

**Start session** opens the same Session Readiness screen as the app. The
browser asks for the webcam there (not when the site opens). Face recognition
is the only signal on the web: the heart-rate sensor and voice switches are
shown off, marked "Android app only". The live session then reads the face
every 1.5 s and saves a reading every 5 s, exactly like the app, so the
session shows up in History, Insights and the AI summary.

If the browser has no webcam or the user blocks it, the screen says
*"No camera available"*, explains how to allow it, and offers **Get the
Android app** (the latest GitHub Release, link also shown as text to copy to a
phone) and **View my sessions**. On iPhone/iPad browsers the download button is
hidden ("Android-only for now").

## Layout

- Browser window **under 600 px wide**: the same bottom bar as the phone app.
- **600 px and wider**: a side navigation rail (Home, History, Insights,
  Profile) with the **Start session** button at the top, and content centred
  with a maximum width of 720 px (up to 839 px) or 1120 px (840 px and wider).
  The rail shows labels from 1200 px.
- Only the web build gets the rail; the Android app is unchanged, including on
  tablets. Admin screens still use the bottom bar on web.
- **Home** at 840 px and wider: Status | Quick overview, then Recent session |
  AI insight side by side, Weekly trends full width.
- **History** at 1200 px and wider: the list (480 px) on the left and the
  selected session's details on the right; narrower windows open a page.
- Layout rules come from `docs/design/WEB_LAYOUT.md` (design branch). Not done
  yet from that spec: 640 px width cap on forms, 2-column Insights charts and
  the admin rail.

## One-time setup (repo owner)

1. **Turn on GitHub Pages:** GitHub repo → **Settings → Pages → Build and
   deployment → Source: GitHub Actions**.
2. **Allow the site in Supabase Auth:** Supabase dashboard → **Authentication →
   URL Configuration** → under **Redirect URLs** add:

   ```
   https://mirulfiz04.github.io/MEDS/
   ```

   Without it, password-reset and email-confirmation links can't send people
   back to the website. Leave the **Site URL** as it is unless you want those
   emails to open the website by default.
3. Push to `main` (or run the **Web (GitHub Pages)** workflow by hand from the
   **Actions** tab). The first deploy takes ~5 minutes.

## How it works

- Workflow: `.github/workflows/web.yml` builds with
  `flutter build web --release --base-href /MEDS/` on every push to `main` and
  publishes `build/web` to Pages. Pull requests run the same build without
  publishing. It is separate from `ci.yml`.
- Phone-only code is kept out of the web build with conditional imports, so
  the Android code is unchanged:
  - `lib/services/emotion_classifier.dart` exports
    `emotion_classifier_mobile.dart` (tflite + ML Kit) on phones and
    `emotion_classifier_web.dart` in the browser. The web one calls
    `web/meds_emotion.js`, which runs the **same `assets/model.tflite`** with
    the TFLite WebAssembly runtime (`@tensorflow/tfjs-tflite`) on a face crop
    from Google's MediaPipe face detector: same 1.4x padded square crop, eyes
    levelled, 224x224, RGB scaled to [-1, 1]. Frames stay in the browser; only
    the libraries come from the jsDelivr CDN (pinned versions), and only when a
    session starts. One frame takes about 0.7 s on a laptop CPU. On web the
    body cues get head roll only (no pitch/yaw, eye-open or smile scores).
  - `lib/services/voice_classifier.dart` imports `tflite_web_stub.dart`
    instead of `tflite_flutter` in the browser.
- Runtime guards (`kIsWeb`): no camera list at startup (Session Readiness
  asks for it instead), no local-notification plugin, sensor setup hidden in
  Settings, and the sensor/voice switches locked off in Session Readiness.
  `lib/widgets/mobile_only_screen.dart` shows when there is no usable webcam. The rail
  is `MainShell._railLayout` in `lib/main.dart`.
- The "Get the Android app" button opens
  `https://github.com/Mirulfiz04/MEDS/releases/latest`, which is empty until a
  release is published (see `docs/RELEASE.md` on the release branch).
- Avatar upload takes the picker's `XFile` and uploads bytes, so it works with
  browser files too.

## Build and run it yourself

```bash
flutter build web --base-href /MEDS/
# serve build/web under /MEDS/, e.g. copy it to site/MEDS and run:
python -m http.server 8765 --directory site
# open http://127.0.0.1:8765/MEDS/
```

For quick development, `flutter run -d chrome` also works (no base href needed).

## Notes

- The web uses the same Supabase project and accounts as the app; data is
  shared.
- The voice check-in on the web would need the voice model run the same way
  plus the app's audio preprocessing in JavaScript — not done yet. The ESP32
  can't be reached from an `https` page over its `http` Wi-Fi hotspot; Web
  Bluetooth (Chrome/Edge only) is the possible route.
