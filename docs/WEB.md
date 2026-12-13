# MEDS on the web

The same Flutter code that builds the Android app also builds a website, so
people can try MEDS from a link on a laptop or iPhone.

**Live site:** <https://mirulfiz04.github.io/MEDS/> (after the setup below)

## What works on the web

| Works in the browser | Android app only |
|---|---|
| Sign up, sign in, forgot password | ESP32 sensor over Wi-Fi |
| **Live session with webcam emotion detection** | |
| **Voice check-in ("Are you OK?")** with the microphone | |
| **ESP32 heart-rate sensor over Bluetooth** (Chrome or Edge) | |
| **OS notifications** (allowed in Notification settings), and with the site closed for ones from your other devices once server push is set up | |
| Home, History, Insights, session details and charts | |
| AI summaries and insights (via the `ai-proxy` function) | |
| Profile, edit profile, profile picture upload | |
| Settings, theme, notification preferences | |
| Email export, and "share as file" (browser share/download) | |
| Admin screens | |

**Start session** opens the same Session Readiness screen as the app. The
browser asks for the webcam there (not when the site opens). The heart-rate
sensor starts off. Switching it on opens the browser's Bluetooth device picker
(listing only `MEDS_ESP32`); once it is picked, finger detection, the baseline
reading and the live heart rate work as in the app. Web Bluetooth is in Chrome
and Edge only, so in other browsers the sensor shows "Disconnected". Voice recognition can be
switched on as in the app: the browser then asks for the microphone, and the
check-in records 3 s, cuts the silence and runs the same voice model. The live session then reads the face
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

### Server push (optional)

Lets a browser show the account's notifications from its other devices (a
session finished in the Android app, its AI insight, the weekly trend) while
the website is closed. Only those four types are pushed: sensor and camera
alerts stay on the device running the session. Until all four steps are done,
nothing is pushed and the website works as before.

1. **Table:** run `supabase_setup_web_push.sql` in the Supabase **SQL Editor**.
2. **Keys:** make a VAPID key pair and store it as function secrets (the
   private key never goes in the repo):

   ```
   npx web-push generate-vapid-keys
   supabase secrets set --project-ref vcgbfnuopsiraxhgwtgb VAPID_PUBLIC_KEY=<public> VAPID_PRIVATE_KEY=<private>
   ```

   Optional: `VAPID_SUBJECT` (a `mailto:` or `https:` contact for the push
   services; defaults to the website's URL).
3. **Function:** merge to `main`; CI deploys `supabase/functions/web-push`
   with the others.
4. **Webhook:** Supabase dashboard → **Database → Webhooks → Create a new
   hook**: table `notifications`, event **Insert**, type **Supabase Edge
   Functions**, function `web-push`, method POST, and **Add auth header with
   service key** (the function only accepts the service-role key).
   To check: allow notifications on the website, finish a session in the
   app, then look at the `web-push` function's logs. `sent: 1` means it
   works; a 403 means the webhook's auth header isn't the service-role key
   the function compares against (`SUPABASE_SERVICE_ROLE_KEY`), and a 401
   means the gateway rejected it before the function ran.

Each browser subscribes when the user taps **Allow** in Notification
settings, and again on each sign-in once allowed. Signing out removes that
browser's subscription; **Sign out everywhere** and deleting the account
remove all of them.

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
  - `lib/services/voice_classifier.dart` imports `tflite_web.dart` instead of
    `tflite_flutter` in the browser. It runs `assets/voice_model.tflite`
    through `medsEmotion.voice` in `web/meds_emotion.js`; recording (the
    `record` plugin resamples the mic to 16 kHz) and the silence trimming stay
    the same Dart code as the app. The runtime gets this model's first run
    after loading wrong (all zeros), so the JS spends one run on silence first.
- Runtime guards (`kIsWeb`): no camera list at startup (Session Readiness
  asks for it instead), OS notifications through a service worker instead
  of the local-notification plugin (`web/push/sw.js`, registered by
  `web/meds_push.js` in its own `push/` scope so it never touches Flutter's;
  called from `LocalNotifications` via `browser_notifications_web.dart`). No
  permission prompt at startup: the **Allow** button in Notification settings
  asks. Notifications are tagged with their row id, so a server push of a row
  the open site already showed replaces it instead of showing twice. A click
  focuses the site and opens the deep link, or opens the site on
  `?deeplink=…` (`LocalNotifications.launchDeepLink`). Server push:
  `WebPush` saves the browser's subscription in `push_subscriptions`; the
  `web-push` function, called by the database webhook, sends to the user's
  browsers and deletes the ones the push service reports gone. Sensor setup hidden in
  Settings (the website always uses Bluetooth: `createSensorService` returns
  `BleSensorService` on web). A browser only opens the device picker straight
  after a tap, so on web `BleSensorService.fetchReading` never connects by
  itself; Session Readiness connects from the sensor switch, **Retry
  Connection** and **Check Again**. The web plugin doesn't report a link the
  ESP32 dropped, so on web a connection with no frame for 5 s counts as gone
  and the next of those taps reconnects. If the link drops during a live
  session, the "Heart-rate sensor disconnected" banner's **Retry Connection**
  button reconnects the same way (`LiveSessionController.retrySensor`).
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

### Notification click test

Browsers give automation no way to click an OS notification, so this test
needs a person:

```bash
flutter build web
node tool/notification_click_test.mjs
```

It opens a separate Chrome (its own throwaway profile) on `build/web`, shows
a "MEDS click test" notification and waits. Click it; then click the second
one, which it shows after closing the site's tab. Each click must land on
Session Details: the first in the open site, the second by reopening the site
on `?deeplink=`. It prints PASS or FAIL for each and exits 0 only if both
pass. The notifications are Chrome's own popups at the bottom right of the
screen, not Windows ones (a Windows notification's click goes to your normal
Chrome profile, never to the test's), and they stay until clicked. Click the
text, not the X. Being signed out is fine.

## Notes

- The web uses the same Supabase project and accounts as the app; data is
  shared.
- The ESP32 can't be reached from an `https` page over its `http` Wi-Fi
  hotspot, which is why the website uses Bluetooth only.
