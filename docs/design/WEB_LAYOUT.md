# MEDS on wide screens (web and tablet)

The app is designed for a phone: a single scrolling column, a bottom bar with
a docked Live button (`lib/main.dart:150-168`), and no width limits (no screen
uses `NavigationRail`, and only 8 places check width). On a 1440 px laptop,
cards stretch edge to edge and text lines get very long.

This layout plan works for web **and** Android tablets, so it isn't web-only
code.

## 1. Breakpoints (Material 3 window size classes)

| Width | Class | Navigation | Content |
|---|---|---|---|
| < 600 | Compact (phone) | Bottom bar plus docked Live button, **unchanged** | One column, full width, 16 px gutters |
| 600–839 | Medium (small tablet, narrow browser) | `NavigationRail`, icons with labels | One column, **max width 720**, centred |
| ≥ 840 | Expanded (laptop) | `NavigationRail` (extended with labels at ≥ 1200) | **Max width 1120**, dashboard uses 2 columns |

Pick one with `LayoutBuilder` (or `MediaQuery.sizeOf(context).width`) in
`MainShell` and `AdminShell`. Nothing else in the app needs to know the
breakpoint except the dashboard grid (section 3).

## 2. Navigation: rail instead of bottom bar

```
┌──────┬──────────────────────────────────────────────┐
│ MEDS │                                              │
│      │     ┌─────────── max 1120 ───────────┐       │
│ [▶]  │     │  Good morning, <name>    🔔     │       │
│ Live │     │                                 │       │
│      │     │  ┌ Status ─────┐ ┌ Quick ─────┐ │       │
│ 🏠   │     │  │             │ │ overview   │ │       │
│ Home │     │  └─────────────┘ └────────────┘ │       │
│ 🕘   │     │  ┌ Recent ─────┐ ┌ AI insight ┐ │       │
│ Hist │     │  └─────────────┘ └────────────┘ │       │
│ 📈   │     │  ┌ Weekly trends (full width) ┐ │       │
│ Ins. │     │  └────────────────────────────┘ │       │
│ 👤   │     └─────────────────────────────────┘       │
│ Prof │                                              │
└──────┴──────────────────────────────────────────────┘
```

- **Live** moves into the rail's `leading:` slot as a `FloatingActionButton`
  (same `tooltip: 'Start a live session'`). It stays the most visible action.
- Destinations stay in the same order as the bottom bar: Home · History ·
  Insights · Profile. The admin shell uses its five: Dashboard · Sessions ·
  Insights · Users · Settings.
- Rail colours come from the theme (`colorScheme.primary`, the new `muted`
  from `UI_REVIEW.md` 1.1), not `medsNavAccent`.
- `IndexedStack` stays as it is. Only the frame around it changes.

## 3. Dashboard grid

Home (`home_screen.dart:262-335`) is a `ListView` of sections: Status card,
Quick Overview, Recent Session, AI Insight, Weekly Trends.

At ≥ 840 px:
- Row 1: **Status** | **Quick overview**
- Row 2: **Recent session** | **AI insight**
- Row 3: **Weekly trends**, full width (charts need the space)

Use a `Wrap` or two `Expanded` columns in a `Row`, **not** a `GridView` with a
fixed aspect ratio: card heights differ, and fixed ratios clip text when the
font is scaled.

Same idea for other screens:
- **History:** list on the left (max 480) and session details on the right
  (master–detail) at ≥ 1200. Below that, keep pushing a new page as now.
- **Insights / Emotion analytics:** 2-column chart grid at ≥ 840.
- **Admin dashboard:** metric cards in 4 columns at ≥ 1200, 2 at ≥ 840.
- **Settings, profile, forms:** single column, max width **640**. Forms
  stretched to 1120 are hard to read.

## 4. "Use the Android app" state (web only)

Shown wherever a phone-only feature would start: the Live button, session
readiness, device check, ESP32 sensor settings. One shared widget, e.g.
`MobileOnlyNotice`, used everywhere so the message is consistent.

```
┌──────────────────────────────────────────────┐
│            📱  (icon in accent circle)        │
│                                              │
│   Live detection works in the Android app    │
│                                              │
│   Emotion detection, voice check-in and the  │
│   heart-rate sensor run on your phone. Your  │
│   sessions sync here, so you can review      │
│   them on this screen.                       │
│                                              │
│   [ Get the Android app ]   [ View history ] │
│                                              │
│   Have a Bluetooth heart-rate watch? Coming  │
│   soon to the web version.  (only until the  │
│   smartwatch feature ships)                  │
└──────────────────────────────────────────────┘
```

Rules:
- **Don't hide** the Live button on web. Keep it, and open this notice when
  it's tapped. A missing main button confuses people more than an explained one.
- The primary button links to the GitHub Release (and later the Play Store).
  The secondary button goes to History, so there is always a useful next step.
- Reuse `EmptyState` from `lib/widgets/ui_kit.dart:102`. It already has an
  icon, title, body and action. Don't make a new card style.
- Wording: say what works **here** ("review your sessions"), not only what
  doesn't. Avoid "not supported" or "error".
- On iPhone Safari, change the button to "Android only for now", because the
  APK can't be installed there.

### 4.1 Final spec for `lib/widgets/mobile_only_screen.dart` (decided)
Keep its `AppBar` + `EmptyState` structure and change the content:
- **Icon:** `Icons.phone_android`, 64 px, in the accent colour on a circle
  tinted with the accent at 12% (whatever `EmptyState` already does).
- **Title:** "Live detection works in the Android app"
- **Body:** "Emotion detection, the voice check-in and the heart-rate sensor
  run on your phone. Sessions you record there show up here, so you can
  review them on this screen."
- **Primary:** `FilledButton.icon(Icons.download)` **"Get the Android app"**
  → `https://github.com/Mirulfiz04/MEDS/releases/latest` (opened in a new
  tab). Show the same URL under the buttons as **selectable text**, so people
  on a laptop can type it into their phone.
- **Secondary:** `OutlinedButton` **"View my sessions"** → History tab
  (replaces "Back" as the main way out; the AppBar back arrow stays).
- **No QR code for now.** It would need a new package (`qr_flutter`). Add one
  later if testers ask.
- **iPhone/iPad browsers** (`defaultTargetPlatform == TargetPlatform.iOS`):
  hide the primary button and change the body's last sentence to "The app is
  Android-only for now."

Settings → Sensor device on web: instead of the plain card, use the same text
in a small form: `ListTile` with `Icons.phone_android`, title "Sensor setup is
in the Android app", subtitle "Pair the MEDS sensor or a smartwatch from your
phone." No button.

### 4.2 Where "Start session" goes on desktop
In the `NavigationRail`'s `leading:` slot:
- 600–1199 px: `FloatingActionButton` (icon `center_focus_strong`, same
  tooltip as the phone button).
- ≥ 1200 px (rail extended): `FloatingActionButton.extended` with the label
  "Start session".
On web it opens `MobileOnlyScreen` exactly as it does now. Keep the purple
`medsNavAccent` for this branch. The move to one theme colour (UI_REVIEW 1.1)
comes later in its own PR, to avoid conflicts.

### 4.3 Web polish (web branch owns these files)
| Item | Value |
|---|---|
| `web/index.html` `<title>` | `MEDS` |
| `web/index.html` description meta | `MEDS: track your emotions with your camera, voice and heart rate, with AI insights.` |
| `web/manifest.json` `name` / `short_name` | `MEDS` / `MEDS` |
| `web/manifest.json` `theme_color` / `background_color` | `#6A5AE0` / `#F4F6FB` |
| Favicon / icons | Leave the Flutter ones for now. They get replaced from the icon master once the user approves the concept (`STORE_ASSETS.md`) |
| Login hero (`assets/images/login_hero.png` missing) | Don't ship a placeholder. Draw the hero in code instead: a 120 px rounded square with the `MedsColors.heroGradient`-style purple gradient `#6A5AE0 → #8B5CF6` and a white `Icons.monitor_heart` (64 px), above the "MEDS" title. No asset needed, and it works on mobile too |

## 5. Other web details
- **Pointer:** cards with `onTap` should show a hover colour. `InkWell` already
  does this, so just make sure custom `GestureDetector`s
  (`session_history_card.dart:67`) also use `InkWell` or `MouseRegion`.
- **Keyboard:** Tab order should follow the visual order. Rail destinations
  and cards are reachable with Tab and Enter (true by default for `InkWell`,
  `FilledButton` and `NavigationRail`).
- **Charts:** `fl_chart` tooltips open on hover on web. Check they don't cover
  the cursor.
- **Browser tab:** title "MEDS", favicon is the new icon (see `STORE_ASSETS.md`).
