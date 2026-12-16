# Store and brand assets plan

## 1. App icon: currently the default Flutter logo (P1)
- `android/app/src/main/res/mipmap-{m,h,xh,xxh,xxxh}dpi/ic_launcher.png`
  (48–192 px) and `web/icons/Icon-{192,512}.png`, `Icon-maskable-*.png`,
  `web/favicon.png` are all the **stock Flutter logo**.
- There is **no adaptive icon** (`mipmap-anydpi-v26/ic_launcher.xml`), so on
  Android 8+ the launcher squeezes the square PNG into a circle or squircle
  with a white border.
- Play rejects nothing for this, but testers will see "Flutter", and it looks
  unfinished next to other apps.

### Icon concept
Rough sketch: [`mockups/icon_concept.svg`](mockups/icon_concept.svg) (open in
a browser). It shows the idea only, not final art.
- **Idea:** a heart outline whose inner line is a pulse trace ending in a
  small smile curve. It combines *heart rate* and *emotion* in one mark and
  stays readable at 48 px.
- **Colours:** white mark on the accent purple `#6A5AE0`, with an optional
  subtle gradient to `#8B5CF6` (the same colours as the Live button and
  `UI_REVIEW.md` 1.1). Avoid the bright green `#00DC64` as a background: white
  on it is 1.84:1 and disappears.
- **No text** in the icon. "MEDS" sits under it on the home screen anyway.
- Keep the mark inside the centre **66%** (the adaptive-icon safe zone).

### Files to produce (one 1024 px master SVG/PNG → generated)
| File | Size | Notes |
|---|---|---|
| Master `assets/branding/icon_foreground.png` | 1024×1024, transparent | Mark only, inside the 66% safe zone |
| Master `assets/branding/icon_full.png` | 1024×1024 | Mark on the purple background |
| Android legacy `mipmap-*/ic_launcher.png` | 48/72/96/144/192 | Generated |
| Android adaptive `mipmap-anydpi-v26/ic_launcher.xml` + foreground/background | 108 dp | Background = solid `#6A5AE0` |
| Android 13 themed icon (monochrome layer) | 108 dp | Same mark, single colour |
| Web `Icon-192/512.png`, `Icon-maskable-192/512.png`, `favicon.png` | as named | Maskable uses the safe zone |
| Play Store icon | **512×512** PNG, 32-bit, ≤ 1 MB | Full square. Play applies the mask |

Lazy route: add `flutter_launcher_icons` as a **dev** dependency with a
`flutter_launcher_icons:` block in `pubspec.yaml` (android + web + adaptive +
monochrome). One command then generates all the files from the two masters.
This touches `pubspec.yaml`, so do it after the release and web branches are
merged.

## 2. Play feature graphic
- **1024×500** PNG/JPG, no transparency.
- Layout: left ~45% holds the icon (≈ 220 px) and the name **MEDS** with the
  tagline "Understand how you feel — face, voice and heart rate". Right ~55%
  shows one phone frame tilted about 6° with the **live session** screen.
- Background: accent purple gradient `#6A5AE0 → #8B5CF6`, with a faint pulse
  line across.
- Keep important content away from the edges (Play sometimes crops for promo
  placements), and use no small text.

## 3. Phone screenshots for Play
Play needs 2–8 phone screenshots, 16:9 or 9:16, each side 320–3840 px. Take
them at **1080×1920** (or 1080×2340) on an emulator, in light theme, using a
**demo account with realistic sample data** (never a real user's sessions).

| # | Screen | File in `lib/screens/` | Caption above the screenshot |
|---|---|---|---|
| 1 | Live session with face detected and heart rate | `live_session_screen.dart` | "See your emotion live" |
| 2 | Session readiness / sensor choice | `session_readiness_screen.dart` | "Camera only, or add a heart-rate sensor" |
| 3 | Home dashboard | `home_screen.dart` | "Your day at a glance" |
| 4 | Session details with AI summary | `session_details_page.dart` | "AI summary after every session" |
| 5 | Insights / weekly trends | `insights_screen.dart` | "Spot patterns over the week" |
| 6 | Emotion analytics | `emotion_analytics_screen.dart` | "Which emotions show up most" |
| 7 | Privacy & security | `privacy_security_screen.dart` | "Your data, your control" |
| 8 (optional) | Dark theme of #3 | `home_screen.dart` | "Light or dark" |

- Captions: 1 short line, ≥ 48 px, white on the purple band at the top
  (about 18% of the height).
- Admin screens are **not** shown in the store. They are for staff, not users.
- Hide the status-bar clock/battery with emulator demo mode
  (`adb shell settings put global sysui_demo_allowed 1`).
- Tablet screenshots (7" and 10") are optional. Add them after the wide layout
  in `WEB_LAYOUT.md` ships, because they'd look stretched right now.

## 4. Other Play listing text that touches design
- **App name:** "MEDS – Emotion & Heart Rate" (≤ 30 chars).
- **Short description (≤ 80):** "Track your emotions with your camera, voice
  and heart rate, with AI insights."
- The privacy policy URL and Data Safety form come from the docs session
  (`docs/PRIVACY_POLICY.md`). The screenshots must not show data the privacy
  policy doesn't mention.

## 5. Who does what
| Item | Owner |
|---|---|
| Icon master art (mark + background) | Designer / user's choice of artist or tool. **Needs the user's approval of the concept first** |
| `flutter_launcher_icons` setup and generation | Developer, after the branches merge |
| Feature graphic and screenshot frames | Designer |
| Demo account with sample data | QA |
