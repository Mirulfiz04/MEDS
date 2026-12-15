# MEDS progress log

A dated record of what changed, what is open and what is waiting on the
owner. Newest first. Numbers link to pull requests (PR) and issues on
<https://github.com/Mirulfiz04/MEDS>.

## Sprints

**Sprint 1** (closed 2026-12-15): 14 issues done. Highlights: sessions on
face, heart rate or voice alone or together; ESP32 "no finger" handling,
overlapping polls and stale heart rate; the Bluetooth device pick; contrast
and accessibility; the real face check on the readiness screen; the
release workflow re-run fix; iPhone permission text.

**Sprint 2** (started 2026-12-15, 14 days, to about 2027-01-04): 21 open
issues carried over, in four groups:

- Heart rate and sensor: filter range and sticky values (40, 95, 104), a
  resent reading saved twice (158), test-only input injection (10, 11, 12).
- AI: the insight is too long (139), a generic failure message (89), the
  face model's weak classes and input format (56, 60), a real spoken-answer
  test (17).
- App and website: a friendlier look (140), notification badge (134),
  placeholder support email (55), empty releases page link (49), admin
  "Delete session" (36), session end before start (14), blank emulator
  camera preview (19).
- Delivery: every push to `main` deploys straight to live (71), and the
  tracker for clearing open issues (102).

Sprint week notes are added below as the sprint goes on.

## 2026-12-15

**Merged**

- PR 167: the opening logo glides to the logo on the first page instead of
  jumping; reduced motion and tap-to-skip stay instant.
- PR 166: on wide screens (the website) every page sits in one centred
  480-pixel column, using the phone layout; the web side rail is gone.
- PR 165: this progress log and the case study.
- PR 163: each reading gets an id on the device, so a resend after a timeout
  is not saved twice. It needs one database script run on the live database;
  until then readings save as before.
- PR 164: Home and Insights show the same four cards (Sessions, Heart rate,
  Emotion, Stress). Cards and the weekly chart count only sessions that have
  results. History shows "N sessions · M with results" instead of a total
  cell. Bottom tabs fade and slide, and the animation is off when the phone
  turns animations off.
- PR 162: three minor bugs from the QA pass.
- PR 157: plain error messages instead of exception text.
- PR 156: a time limit on Supabase requests, so a slow network no longer
  leaves the app waiting forever.
- PR 155: the face crop is levelled using the eye positions, so tilted heads
  reach the emotion model straighter.
- PR 154: Gradle runs on JDK 17 so local release builds work on JDK 25.
- PR 153: a 3D beating-heart demo page at `/heart3d/` on the website.
- PR 152: the iOS compile check runs on an Intel Mac runner.
- Insights consistency fixes (same numbers on Home and Insights).

**Settings**

- The Maestro device-flow test is set not to use a dedicated account for now
  (`MAESTRO_DEDICATED_ACCOUNT` = no).

**In progress**

- Draft PR 168: heart-rate filter range (40 to 180) and accepting a lasting
  change after 5 agreeing readings. Held until it is checked on a real ESP32,
  because it changes which heart rate is shown.

## 2026-12-14

- PR 151: Go Live starts the session without a checklist.
- PR 150: phone feedback: notification icon, portrait lock, fewer animations.
- PR 149: notifications reload when the list opens and when the app resumes.
- PR 148: admin changes that did not happen are now reported.
- PR 147: readings are kept and resent when a save fails.
- PR 141: AI insight uses short, plain words, with details behind "More".
- PR 132: fixes from a Xiaomi phone test: face-only Insights, 125% text size.
- PR 131: the AI summary reads readings in time order.

## 2026-12-13

- PR 130: the website gets live webcam emotion detection, voice check-in,
  Bluetooth heart-rate sensor support, notifications and wide layouts.
- PR 129: the iOS check retries the CocoaPods download.
- PR 128: status and accent text reach 4.5:1 contrast in both themes.
- PR 127: the camera alert shows for any camera start failure.
- PR 126: session times, home labels and the Insights button fit a phone.

## 2026-12-08 and 2026-12-09

A large batch of fixes and features:

- Sessions can run on face, heart rate or voice, in any combination (PR 97).
- Voice check-in runs the speech check and rejects sounds that are not speech
  (PR 117, 109).
- A real face is checked before a session, and heart rate is kept without one
  (PR 124).
- Backend hardening: session delete, request checks, policy cleanup (PR 118,
  121).
- Email export goes to the account address (PR 120).
- Heart-rate fixes: stale values, overlapping polls, sensor matching and the
  ESP32 "no finger" status (PR 111, 85).
- Face model input and resize fixes; training scripts report accuracy
  honestly (PR 86, 106).
- New logo, app-open animation and loading animation (PR 112); iOS icon and
  permission text (PR 114, 116).
- CI: Supabase security tests on pull requests, Gradle cache, safer tag
  releases (PR 103, 122, 84).
- QA test plan and test cases (PR 88).

## 2026-12-06 and 2026-12-07

- PR 25, 76, 77: README, tester guide, user guide, CONTRIBUTING.md, MIT
  LICENSE and the release guide link. Issue 15 closed.
- PR 26: signed Android release workflow, package `com.mirulfiz.meds`.
- PR 45: Maestro device flows run on an Android emulator in CI.
- PR 46: accessibility labels, tooltips and test identifiers.
- PR 73, 74: face crop levelling and paging through results past 1000 rows.
- PR 75: a study concluded no part of MEDS is worth moving to Rust.

## Before 2026-12-06

- 2026-11-29, PR 24: the web version (same app in the browser, GitHub Pages).
- 2026-11-14 to 2026-11-17: first fixes, session options (heart-rate sensor
  and voice), microphone level, backend hardening and the backend guide,
  experimental iOS compile check.

## Open pull requests (not merged)

Draft 168 (heart-rate filter, waits for a real ESP32 check; it replaces the
closed PR 110), 78 (replaying scripted heart-rate readings through the
filter), 87 (in-app assistant study), 33 (promo
media), 32, 31, 30, 28 (research, hardware, design and AI review notes), 29
(backend migrations and account deletion), 27 (smartwatch heart-rate service).

## Waiting on the owner

- Decisions on the open pull requests above.
- A real ESP32 check of PR 168 before it can merge.
- Running the database script for reading ids (PR 163) on the live database.
- The Amazfit watch test, which gates smartwatch support.
- A Play Store developer account, if the app goes to the Play Store.

## Not working or switched off

- The Go Live device test in CI is off for now.
- There is no iPhone app; iPhone users use the website.
- The Wi-Fi / Bluetooth / Simulated sensor picker is not reachable from any
  menu yet.
