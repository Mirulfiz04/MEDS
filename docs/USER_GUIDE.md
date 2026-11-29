# MEDS user guide

MEDS helps you notice how you feel over time. In a monitoring session, the
phone camera reads your facial expression. You can add a heart-rate sensor and
a short voice check-in. Afterwards, MEDS shows your history, trends and
AI-written insights.

MEDS is for wellbeing and education only. It is not a medical device and does
not diagnose anything. If you are struggling, talk to someone you trust or a
professional.

## Getting started

**Create Account.** Enter your name, email and a password (at least 6
characters). The "About you" questions (age group, gender, category,
monitoring goal, notification preference) are optional and help group results.
You must accept the privacy consent and the "not a medical diagnostic tool"
notice. Then confirm your email address and sign in.

**Login.** Sign in with your email and password. If your account was
deactivated or blocked by an administrator, you'll see a notice instead of the
app.

## The main screens (bottom bar)

| Tab | What it shows |
|---|---|
| **Home** | Your current status, a stress indicator, recent results and quick links. The ☰ menu opens My sessions, My analytics, Notifications, Settings and Sign out. |
| **History** | Every session you've run. Search and filter them, tap one to open **Session Details**, or long-press to select several and export them. |
| **Live** (purple centre button) | Starts a new monitoring session (see below). |
| **Insights** | Choose a period to see summary cards, a weekly trend chart, emotion distribution, an AI insight, a weekly overview and your emotional pattern. |
| **Profile** | Your account and all settings. |

## Running a session

1. **Session Readiness.** Tap **Live**. MEDS checks the camera, face
   visibility, internet, database, AI service and (if used) the sensor and
   microphone. Each item shows Ready, a warning, or an action such as **Allow
   Camera** or **Retry Connection**.
2. **Session options.**
   - **Face recognition** is always on.
   - **Heart-rate sensor**: turn it off to run in camera-only mode. When it's
     on, MEDS measures a **baseline BPM** first. Rest your finger on the sensor
     and stay still.
   - **Voice recognition**: tap **Test Microphone** and speak. The bar should
     move. Turn it off if you don't want the voice check-in.
3. **Preparation checklist.** Confirm that you're seated and ready and your face
   is clearly visible, then tap **Start Session**. If some checks still show
   warnings, MEDS asks whether to **Start anyway**.
4. **Live session.** You see the camera preview, your current emotion, heart
   rate and SpO2 (when a sensor is used), and live tips. A reading is saved
   every 5 seconds. If your face leaves the frame, the light is poor, or the
   sensor disconnects, a banner tells you. When asked **"Are you OK?"**, speak
   for 3 seconds. Your tone is analysed on the phone and the audio isn't kept.
5. **Stop** the session to see its summary.

## Session Details

Open any session from History. It shows the dominant emotion, emotion
distribution, a heart-rate chart, data-quality notes, recent readings and an
**AI summary**. Tap the **email icon** (top right) to send that session as a
PDF and/or CSV, or to share it as a file.

## Notifications

The bell shows the **Notification Centre**, newest first. Tap a notification to
open it, or mark one or all as read. You can choose which ones you get in
**Profile → Notification Preferences**: Session completed, AI summary ready,
Weekly emotional trends, and Sensor & Camera alerts. Critical camera and sensor
warnings still appear on screen during a session.

## Profile menu

| Item | What it does |
|---|---|
| **Personal Information** | View your details. **Edit** changes your name, photo, age, gender, contact number and location. |
| **Connected Devices** | Status of the ESP32 heart-rate sensor. Enter its address (default `192.168.4.1`) and tap **Connect Device**. |
| **Notification Preferences** | Choose which notifications you get. |
| **Appearance** | Light, Dark or System theme. |
| **Privacy & Security** | Change password (reset link by email), sign out from all devices, the data privacy notice, **Export & email my data**, **Delete session history**, **Delete account**. |
| **Help & Support** | FAQ (sensor, face position, camera, connection) and contact options. |
| **About App** | Version, disclaimer, terms and privacy summary. |
| **Log Out** | Signs you out of this phone. |

### Using the ESP32 sensor

1. Power on the sensor and join its `MEDS_ESP32` Wi-Fi network on your phone.
   Keep mobile data on so MEDS stays online.
2. In **Connected Devices**, keep the address `192.168.4.1`, or enter the IP
   shown on the sensor's serial monitor if it's on your home Wi-Fi. Then tap
   **Connect Device**.
3. During the baseline and the session, keep your fingertip still on the
   sensor.

## Admin panel (administrators only)

Accounts with the admin role open a separate panel with five tabs:

- **Dashboard**: totals, recent activity and system shortcuts.
- **Sessions**: every user's sessions, with details and an AI session review.
- **Insights**: analytics across users, AI trend analysis (weekly/monthly) and
  AI reports.
- **Users**: search users, view a user's detail and analytics, add a user,
  deactivate, block or delete an account.
- **Settings**: profile, password, notifications, security, system status
  and other system preferences.

## Need help?

See **Profile → Help & Support**, or report a problem to the MEDS team.

## Using MEDS in a web browser

The website (<https://mirulfiz04.github.io/MEDS/>) has the same Home, History,
Insights and Profile screens, and the same account. The **Start session**
button only explains that live detection needs the Android app. Voice
check-in, the ESP32 sensor and phone notifications are also Android-only. See
[WEB.md](WEB.md) for details.
