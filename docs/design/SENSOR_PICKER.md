# Sensor picker (Camera only / ESP32 / Smartwatch)

## Today
- **Session readiness** (`session_readiness_screen.dart:355-372`) has an
  on/off switch: "Heart-rate sensor: ESP32 sensor + baseline reading".
- **Settings** (`settings_screen.dart:494-525`) has a `SegmentedButton` that
  chooses the **connection type**: Wi-Fi · Bluetooth · Simulated.

Problem: users think in terms of **which device** they have, but the app asks
**how it connects**. A smartwatch would add a fourth meaning to the
"Bluetooth" segment. "Simulated" is a developer option shown to every user.

## Proposal: pick a device, then the app figures out the connection

### 1. Where it appears
- **Settings → Heart-rate sensor:** the saved default.
- **Session readiness → "Heart-rate sensor" row:** shows the saved choice with
  a "Change" link that opens the same picker as a bottom sheet. The on/off
  switch is replaced by the "Camera only" option, so there's one control
  instead of two.

### 2. The picker (radio cards, one tap to choose)

```
Heart-rate source
┌─────────────────────────────────────────────┐
│ ◉  📷  Camera only                           │
│        Emotion from your face. No extra      │
│        device.                               │
├─────────────────────────────────────────────┤
│ ○  ⌚  Smartwatch or HR strap                │
│        Heart rate from a watch that can      │
│        broadcast it (Garmin, Polar, Amazfit…)│
│        Heart rate only, no blood oxygen.     │
├─────────────────────────────────────────────┤
│ ○  🔌  MEDS sensor (ESP32)                   │
│        Heart rate + blood oxygen (SpO2).     │
│        Connects by Bluetooth or Wi-Fi.       │
└─────────────────────────────────────────────┘
          Developer: Simulated sensor  (only in debug builds)
```

- `RadioListTile`s inside `AppCard`s. The whole card is the tap target, and
  `Semantics` reads "Smartwatch or HR strap, radio button, 2 of 3".
- **Show the SpO2 difference on the card itself** ("Heart rate only, no
  blood oxygen"), not hidden in help text, so nobody is surprised later.
- Hide "Simulated" behind `kDebugMode` (or an admin-only setting).
- ESP32 Wi-Fi vs Bluetooth moves **inside** the ESP32 setup step (an
  "Advanced: connect over Wi-Fi" link). Bluetooth is the default because it
  needs no IP address.
- **Web:** only "Camera only" (as review-only, see `WEB_LAYOUT.md` §4) and
  "Smartwatch" (Chrome Web Bluetooth) are shown. ESP32 shows "Android app only".

### 3. Pairing flow (Smartwatch, also used for ESP32 over Bluetooth)

```
Step 1  Prepare          Step 2  Find             Step 3  Confirm
┌──────────────────┐     ┌──────────────────┐     ┌──────────────────┐
│ Turn on heart-   │     │ Looking for      │     │ ✓ Amazfit Active │
│ rate broadcast   │     │ devices… (spin)  │     │   2 connected    │
│ on your watch:   │ ──► │                  │ ──► │                  │
│ • Amazfit: Heart │     │ ⌚ Amazfit Act… ▸│     │   ♥ 72 bpm       │
│   rate → Broad-  │     │ ⌚ Polar H10    ▸│     │   (live preview) │
│   cast           │     │                  │     │                  │
│ • Garmin: …      │     │ Not listed? Tips │     │ [ Use this watch]│
│ [ Next ]         │     │                  │     │  Try another     │
└──────────────────┘     └──────────────────┘     └──────────────────┘
```

- **Step 1** is a short checklist per brand, collapsed by default except the
  one picked last time. Tell people to close the Zepp/Garmin app or pause sync
  if the watch doesn't show up, because some watches allow only one connection.
- **Step 2:** only list devices that advertise the standard Heart Rate service
  (`0x180D`), so headphones and TVs don't clutter the list. Show the signal as
  "near / far", not dBm. After 15 s with no results, show a "Not listed?" panel
  with the step 1 tips and a **Try again** button. Never spin forever.
- **Step 3:** show a live bpm **before** saving. That's the proof it works.
  Remember the device so next time it connects automatically.
- **Permissions:** ask for Bluetooth permission at the start of step 2, with a
  one-line reason first ("MEDS needs Bluetooth to read your watch's heart
  rate"). If refused, show a card with **Open settings**, not a dead end.
- **Web:** step 2 is replaced by Chrome's own device chooser
  (`navigator.bluetooth.requestDevice`). Keep steps 1 and 3 the same.

### 4. During a session: connection lost
Use the existing `SessionAlertBanner` / `SessionStatusBanner`
(`lib/widgets/session_alert_banner.dart`, `session_status_banner.dart`). Don't
add a new pop-up style.

| Time since last reading | What the user sees | What the app does |
|---|---|---|
| 0–5 s | Nothing | Normal gaps between watch updates |
| 5–15 s | Heart-rate card shows "Reconnecting…" in `muted`; last bpm greyed out | Retries automatically |
| > 15 s | Amber banner: "Heart-rate sensor disconnected. Emotion detection continues." with **Reconnect** / **Continue camera only** | Session keeps running in camera-only mode, which already exists (`live_session_screen.dart:365` "Camera-only mode") |
| Reconnected | Green banner for 3 s: "Sensor back" | Resumes heart rate |

Rules:
- **Never stop the session** because the sensor dropped. Emotion data is the
  main value.
- Don't use red for a disconnect. Red is for the user's own health alerts
  (`MedsColors.stress('High')`). Amber is for device problems.
- Session summary: show "Heart rate covered 78% of the session" when there
  were gaps, so trends aren't misread.

### 5. Explaining SpO2
- On the picker card (see §2).
- On the live screen with a watch: **hide** the SpO2 tile, instead of showing
  "–" or "0%". A greyed-out tile looks like a fault.
- In session details and history, only show SpO2 charts when the session has
  SpO2 data. If the source was a watch, add a small caption: "Blood oxygen
  needs the MEDS sensor".
- Wording to avoid: "SpO2 not supported". Use: "Blood oxygen (SpO2) is
  measured by the MEDS sensor only".

### 6. Copy cheat sheet
| Use | Avoid |
|---|---|
| Heart-rate source | Transport, sensor mode |
| MEDS sensor (ESP32) | ESP32 (alone, on user screens) |
| Smartwatch or HR strap | BLE HR device |
| Blood oxygen (SpO2) | SpO2 (alone) |
| Disconnected — emotion detection continues | Sensor error |
