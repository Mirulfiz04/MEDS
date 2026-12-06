# MEDS UI review

Reviewed from the code on `main` at `49b6268`. I didn't run the app, so this
covers what the code does, not how it looks on a device. Contrast ratios were
calculated with the WCAG 2.x formula. AA needs **4.5:1** for normal text and
**3:1** for large text (≥ 24 px, or ≥ 18.7 px bold) and for icons and borders.

Priority: **P1** = accessibility failure or user-visible inconsistency, fix
first. **P2** = polish. **P3** = nice to have.

## 1. Colour

### 1.1 P1: the app has three accent colours, and the theme picks a different one from the screens
| Where | Colour | Used for |
|---|---|---|
| `lib/theme/app_theme.dart:112` (theme `primary`, light) | green `#00A84B` | Filled buttons, inputs, progress, `NavigationBar` theme |
| `lib/widgets/meds_bottom_bar.dart:4` `medsNavAccent`, plus **34 private `_accent = Color(0xFF6A5AE0)` copies in 31 files** (`home_screen.dart:29`, `history_screen.dart:19`, `about_app_screen.dart:6`, …) | purple `#6A5AE0` | Bottom bar, the Live button, headers, most screen accents |
| `lib/theme/app_theme.dart:75` `authAccent` | purple `#8B5CF6` | Login and register |

So a default `FilledButton` is green, but the screen around it is purple, and
the login purple is a third shade.

**Fix:** make purple the one interactive accent and keep green for
"good / positive / Happy" meaning.
- Add `MedsColors.accent = Color(0xFF6A5AE0)` (light) and
  `MedsColors.accentOnDark = Color(0xFFA99FF7)` (dark, 7.6:1 on `darkSurface`).
- Set the light theme `primary` to `accent`, and the dark theme `primary` to
  `accentOnDark` with `onPrimary` set to `darkSurface`.
- Replace every `const Color _accent = Color(0xFF6A5AE0)` with
  `Theme.of(context).colorScheme.primary`. That is mechanical: one grep, 31 files.
- Set `authAccent` to `MedsColors.accent`.

### 1.2 P1: contrast failures in the light theme
| Pair | Ratio | Where it shows up | Fix |
|---|---|---|---|
| White on green `#00A84B` | **3.13** ❌ | Every light-theme `FilledButton` label (`app_theme.dart:112-116`) | Fixed by 1.1 (white on `#6A5AE0` = 5.06 ✅). If green stays primary, use `#007A3D` (5.45) |
| `MedsColors.muted #7A8699` on white | **3.69** ❌ | Secondary text everywhere (`app_theme.dart:29`) | `#5F6B7D`: 5.4 on white, 5.0 on `lightBg` |
| `muted` on `lightBg #F4F6FB` | **3.41** ❌ | Screen-background captions | Same |
| `medsNavMuted #9AA3B2` on white | **2.54** ❌ | Unselected bottom-bar icons and labels (`meds_bottom_bar.dart:5`) | Use the new `muted` |
| `Colors.grey` text (61 uses), e.g. sensor help `settings_screen.dart:535, 587, 630` | ~3.5 ❌ on white | Help text | Use `muted` |
| Emotion colours as **text** on white: Surprise teal 2.49, Disgust amber 1.96, Neutral 2.46, Sad blue 2.97 | ❌ | Wherever the emotion colour is the text colour | Keep them for chart fills and dots. For text, use `onSurface` next to a coloured dot |
| `#6A5AE0` on dark surface | **3.52** ❌ for text | Purple text in dark mode | `accentOnDark #A99FF7` |

Dark mode is mostly fine: `muted` on `darkSurface` is 4.83.

### 1.3 P2: theme ignores the system setting
`app_theme.dart:269` defaults to `ThemeMode.light`. Default to
`ThemeMode.system`. People who use dark mode on their phone or laptop expect
it, and on web it matches the browser.

## 2. Typography

### 2.1 P1: lots of very small text
There are 560 hard-coded `fontSize:` values. **132 are 11 px or smaller**, and
some are 9-10 px. For example:
- `admin_ai_trends_screen.dart:239` is 9 px **and** `Colors.grey`, which is
  both too small and too low-contrast.
- `emotion_analytics_screen.dart:322, 396, 430`, `admin_dashboard_screen.dart:477`,
  `admin_session_detail_screen.dart:628`, and the admin bottom-bar labels at
  10.5 px (`admin_bottom_navigation.dart:60`).

**Fix:** set a floor of 12 px for anything users have to read, and 11 px only
for chart axis ticks. Add a `TextTheme` to `_base()` in `app_theme.dart`
(`titleLarge 20/bold`, `titleMedium 16/bold`, `bodyMedium 14`,
`bodySmall 12`, `labelSmall 11`). New code should use
`Theme.of(context).textTheme.*` instead of raw sizes. Move existing screens
over gradually, starting with any size under 12.

### 2.2 P2: text scaling not tested
Nothing clamps or handles `textScaler`. That's correct, because user font size
should be respected. But fixed-height containers like the 66 px bottom bars
and the 58 px Live button label row clip at 1.3× and above. Test at 130% and
200% system font size and use `maxLines` + `TextOverflow.ellipsis` where rows
overflow.

## 3. Navigation and tap targets

### 3.1 P1: custom bottom bars don't tell screen readers which tab is selected
`meds_bottom_bar.dart:49-75` and `admin_bottom_navigation.dart` build tabs
from `InkWell` + `Column`. TalkBack reads "Home" but not "selected, tab 1 of 4".
**Fix:** wrap each item in
`Semantics(selected: selected, button: true, label: label, child: …)`, or
switch to the theme's `NavigationBar`, which already has the right semantics
and styling (`app_theme.dart:211`).

### 3.2 P1: "Live" label isn't connected to the Live button
`meds_bottom_bar.dart:29-41` draws "Live" as plain text under the floating
button. Screen readers announce a separate "Live" text and then the button's
tooltip. **Fix:** wrap the label in `ExcludeSemantics`, since the button
already has `tooltip: 'Start a live session'` (`main.dart:160`).

### 3.3 P1: icon buttons with no label
These `IconButton`s have no `tooltip`, so screen readers say "button" with no
label:
- Refresh: `admin_ai_session_screen.dart:98`, `admin_ai_trends_screen.dart:153`,
  `admin_analytics_screen.dart:53`, `admin_reports_screen.dart:154`,
  `admin_status_screen.dart:158`, `admin_user_detail_screen.dart:63`,
  `sessions_screen.dart:49`
- Show/hide password: `login_screen.dart:223`, `register_screen.dart:258, 282`,
  `admin_add_user_screen.dart:112`
- `history_screen.dart:435`

**Fix:** add `tooltip: 'Refresh'` or `tooltip: obscure ? 'Show password' : 'Hide password'`.

### 3.4 P2: long-press is the only way into selection mode
`session_history_card.dart:67` uses `GestureDetector(onLongPress: …)`.
Long-press is hard to discover and awkward with TalkBack. **Fix:** add a
"Select" action to the History app bar, and add
`Semantics(onLongPressHint: 'Select session')`.

### 3.5 P2: emoji with no text alternative
Emotion emoji (`MedsColors.emoji`) appear at 9 places
(`home_screen.dart:761, 1052`, `dashboard_screen.dart:575`,
`session_history_card.dart:142`, …). Screen readers read "smiling face with
smiling eyes" instead of "Happy". Wherever the emoji stands alone without the
emotion name next to it, wrap it in `Semantics(label: emotion, child: ExcludeSemantics(child: Text(emoji)))`.

## 4. Consistency between user and admin screens

- **Good:** both shells share the bottom-bar look (`admin_bottom_navigation.dart`
  reuses `medsNavAccent`), and both use the same `AppCard` / `SectionHeader` /
  `Pill` from `lib/widgets/ui_kit.dart`.
- **P2:** admin labels are 10.5 px / w700, user labels are 11 px / w600.
  Use one style, 12 px w600.
- **P2:** cards mix `ui_kit.dart` `AppCard` with private `_Card` widgets (e.g.
  `settings_screen.dart` `_buildSensorCard`). Use `AppCard` everywhere so
  radius, shadow and padding match.
- **P3:** the hero gradient (`MedsColors.heroGradient`) is green, but headers
  around it are purple. After 1.1, either change the gradient to purple
  (`#6A5AE0 → #8B5CF6`) or keep green only for positive status cards.

## 5. Web and store details (outside `lib/`)
- **P1:** `web/manifest.json:2-7` still says `meds_app` with Flutter blue
  `#0175C2`. `web/index.html:21, 32` still have "A new Flutter project." and the
  title `meds_app`. Set the name to "MEDS", add a real description, and use
  `#6A5AE0` as the theme colour. The web branch owns these files, so this is
  listed for them.
- **P1:** the app and web icons are still the default Flutter logo (see
  `STORE_ASSETS.md`).

## Top 5 changes to make once the web branch is merged
1. **One accent and readable colours:** add `MedsColors.accent`,
   `accentOnDark` and the darker `muted` in `app_theme.dart`, make purple the
   theme `primary`, and replace the 34 `_accent` copies with
   `colorScheme.primary`. This fixes 1.1 and most of 1.2.
2. **Screen-reader labels:** `Semantics(selected:)` on both bottom bars,
   `ExcludeSemantics` on the "Live" label, and `tooltip:` on the 12 icon
   buttons listed in 3.3.
3. **12 px text floor:** add a `TextTheme` to `_base()` and raise every size
   under 12 (start with admin screens and `emotion_analytics_screen.dart`).
   Swap `Colors.grey` text for `muted`.
4. **Wide-screen layout:** content max width and a `NavigationRail` above
   840 px (see `WEB_LAYOUT.md`).
5. **Real app icon and web manifest:** replace the Flutter logo and the
   `meds_app` name (see `STORE_ASSETS.md`).

## 6. One set of stress levels for users and admins (decided)

Stress = share of face readings that are Angry, Fear, Sad or Disgust.

| Level | Share |
|---|---|
| Low | under 25% |
| Moderate | 25% to under 50% |
| Elevated | 50% or more |

These are the cut-offs `models/session_analytics.dart` already uses. Not yet
changed in the app:
- `models/admin_insights_model.dart`: the at-risk rule uses 45 and 70 and a
  separate "High" level. Use the table above for stress. AI estimates are shown
  as context and don't set the level. Heart-rate triggers (95 and 105 bpm) are
  not stress cut-offs; keep or drop them separately.
- `screens/home_screen.dart`: replace the 1–5 stress index with the same levels.
- AI summaries use four levels (`services/ai_service.dart`). Label them
  "AI estimate".
