# MEDS tester guide

Thanks for testing MEDS. It takes about 15 minutes.

- **Android app download:** <https://github.com/Mirulfiz04/MEDS/releases/latest> (ask the team if the page is empty)
- **Web version (no camera detection):** <https://mirulfiz04.github.io/MEDS/>

MEDS is a student wellness project, not a medical device.

## 1. Install the app (Android phone)

1. Open the download link on your phone and download the `.apk` file.
2. Tap the file. When Android asks whether to allow installs from this source,
   tap **Settings**, turn on **Allow from this source**, go back and tap
   **Install**.
3. If Play Protect warns about an unknown app, tap **More details → Install
   anyway**. The warning appears because the app isn't from the Play Store.
4. To update, install the new APK over the old one. Your account and data stay.

There's no iPhone app yet. iPhone users can try the web version link.

## 2. Create an account

1. Open MEDS and tap **Create Account**.
2. Enter your name, email and a password of at least 6 characters. The "About
   you" questions are optional.
3. Tick both boxes: the privacy consent and the "not a medical diagnostic tool"
   notice.
4. Confirm your address from the email we send, then sign in. If nothing
   arrives within a few minutes, check spam and then report it (see §5).

## 3. Session without a sensor (camera only)

1. Tap the purple **Live** button in the middle of the bottom bar.
2. **Session Readiness** checks the camera, internet, database and AI service.
   Allow **camera** access when asked.
3. Under **Session options**, switch **Heart-rate sensor** off. Leave **Voice
   recognition** on if you want to try the voice check-in, and allow the
   microphone.
4. Tick the preparation checklist and tap **Start Session**.
5. Face the front camera in even light for at least a minute and try a few
   expressions. If voice is on, answer the "Are you OK?" prompt by speaking
   for 3 seconds.
6. Stop the session. Open it from **History** and check the summary, charts and
   **AI summary**.

## 4. Session with the ESP32 sensor (if you were given one)

1. Power on the sensor and join the `MEDS_ESP32` Wi-Fi on your phone. Keep
   mobile data on so the app stays online.
2. Go to **Profile → Connected Devices**. Leave the address as
   `192.168.4.1`, or use the IP shown on the sensor's serial monitor, and tap
   **Connect Device**.
3. Start a session with **Heart-rate sensor** on. Rest your finger on the
   sensor and keep still while the **baseline BPM** is measured.

## 5. Other things to try, and how to report bugs

Please also try the **Insights** tab, the bell (notifications), **Profile →
Privacy & Security → Export & email my data**, **Profile → Appearance** (dark
mode), and denying the camera permission once.

**To report a bug**, open an issue at
<https://github.com/Mirulfiz04/MEDS/issues/new> or message the team. Include:

- what you did, step by step
- what you expected and what happened instead
- your phone model and Android version
- a screenshot or screen recording, if you can

Don't put passwords or personal health details in a report.
