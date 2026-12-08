# MEDS test cases

Plan and status rules: [TEST_PLAN.md](TEST_PLAN.md). Baseline `main` at `23ad605`.

- **Automated by:** `flutter` = `flutter test`, `Maestro` = [meds-e2e](https://github.com/Mirulfiz04/meds-e2e) flow, `manual`.
- `Pass` / `Partial` without a note mean the named automated check passed in CI at `23ad605`.
  `phone` means checked by hand on a Xiaomi Mi 11 (Android 13), read-only pass: no session,
  log-out or edit. HI-04 was blocked because a session existed that day.
- Preconditions: **U** = signed in as the normal test user, **A** = signed in as the test admin,
  **P** = Android phone, **E** = ESP32 sensor, **W** = web build.

## 1. Sign up

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| SU-01 | Signed out | Create New Account, fill all required fields with a new email, Create Account | Account created; confirm-email message if confirmation is on; lands on the next screen without error | P1 | manual | Not run | |
| SU-02 | Signed out, on Create Account | Tap Create Account with the form empty | Name, email, password and confirm errors shown | P1 | Maestro `register_validation` | Pass (`23ad605`) | |
| SU-03 | Signed out, on Create Account, scrolled to the bottom | Tap Create Account with required fields empty | The user can see why nothing happened (error in view or a message) | P2 | manual | Not run | #79 |
| SU-04 | Signed out | Enter two different passwords | "Passwords do not match"; no account created | P2 | manual | Not run | |
| SU-05 | Existing account | Sign up again with the same email | Clear message; no duplicate account | P2 | manual | Not run | |
| SU-06 | Signed out | Choose the user category "Other" and leave the detail empty | Asks to specify the category | P3 | manual | Not run | |

## 2. Log in

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| LI-01 | Existing account | Enter email and password, Login | Home opens | P1 | Maestro `login` | Pass (`23ad605`) | |
| LI-02 | Signed out | Login with empty fields, then a malformed email | Field errors; stays on Login | P1 | Maestro `login_negative` | Pass (`23ad605`) | |
| LI-03 | Signed out | Login with an email that has no account | Stays on Login; no crash | P1 | Maestro `login_negative` | Pass (`23ad605`) | |
| LI-04 | Existing account | Login with a wrong password | Clear error; stays on Login | P1 | manual | Not run | |
| LI-05 | U | Kill the app and reopen | Still signed in, opens Home | P1 | manual | Pass (`23ad605`, phone) | |
| LI-06 | U | Profile, scroll to the end, Log Out, confirm | Login screen; app tabs gone | P1 | Maestro `logout`; flutter `profile` 9-11 | Pass (`23ad605`) | |
| LI-07 | U | Profile, Log Out, Cancel | Stays signed in | P2 | manual | Pass (`23ad605`, phone) | |
| LI-08 | Phone offline, signed out | Login | Friendly offline message; no crash | P2 | manual | Not run | |
| LI-09 | Signed out | Forgot Password?, enter email, Send Link | "Reset link sent" confirmation | P2 | manual | Not run | |

## 3. Live session

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| LS-01 | U, P | Start New Session, turn Heart-rate sensor off, pass the checks | Start Session enabled without a sensor | P1 | flutter `session_readiness` 11 | Partial (`23ad605`) | |
| LS-02 | U, P, camera denied | Open Session Readiness | Camera check fails with a way to grant it; start blocked | P1 | flutter `session_readiness` 2 | Partial (`23ad605`) | |
| LS-03 | U, P | On Session Readiness, keep the face out of view | Face Visibility reflects what the camera sees | P2 | manual | Not run | #13 |
| LS-04 | U, P | Camera-only session, face the camera for 2 min | Emotion updates; "Camera-only mode" card; no heart-rate numbers | P1 | flutter `live_session` 11; Maestro `camera_only_session` (off in CI) | Partial (`23ad605`) | #19 |
| LS-05 | LS-04 running | Leave the frame for 10 s | "Face is not clearly visible." | P2 | manual | Not run | |
| LS-06 | Session running | Pause 30 s, resume | Timer stops and resumes; nothing saved while paused | P1 | flutter `live_session` 2 | Partial (`23ad605`) | |
| LS-07 | Session running | End Session, confirm | Summary shown; session in History as completed | P1 | flutter `live_session` 8; Maestro `camera_only_session` (off in CI) | Partial (`23ad605`) | |
| LS-08 | Session running | Watch the timer for 1 min | Timer counts up from 00:00 | P1 | manual | Not run | #8 |
| LS-09 | Session running, then offline | End Session | Says the session could not be saved; no false success | P1 | flutter `live_session` 9 | Partial (`23ad605`) | #38, #44 |
| LS-10 | U, P | End a session before any reading is taken | No invented emotion, stress or state | P2 | flutter `defect_fixes` | Partial (`23ad605`) | #80 |
| LS-11 | Session running | Background the app for 1 min, return | Camera recovers; no crash | P2 | manual | Not run | |
| LS-12 | Session running | Leave with Back without ending | The session is later shown as completed, not "Live" | P2 | flutter `admin_sessions` (abandoned session) | Partial (`23ad605`) | #14 |
| LS-13 | U, P | 30-minute session | No slowdown or crash; app storage does not keep growing | P2 | manual | Not run | #35 |
| LS-14 | W | Open the live session / start flow | "Live detection works in the Android app" with View my sessions | P1 | flutter `mobile_only_screen` | Partial (`23ad605`) | #49 |

## 4. Voice check-in

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| VO-01 | U, P, Voice recognition on | During a session, answer "Are you OK?" for 3 s | Level meter moves; a voice result is shown | P1 | manual | Not run | #17 |
| VO-02 | U, P, microphone denied | Open Session Readiness with voice on | Explains how to enable it; the user can turn voice off and continue | P1 | flutter `session_readiness` (voice) | Partial (`23ad605`) | |
| VO-03 | U, P | Run the Voice Test on Session Readiness, say nothing | Warns; does not block the session | P2 | flutter `session_readiness` (voice) | Partial (`23ad605`) | |
| VO-04 | Session running, neutral face | Answer in a clearly sad tone | Mismatch hint shown for a while | P2 | flutter `voice_check_in` (mismatch) | Partial (`23ad605`) | |
| VO-05 | After a check-in | Wait 20 s | The voice no longer influences the shown emotion | P3 | flutter `voice_check_in` (fade) | Pass (`23ad605`) | |
| VO-06 | Session running | Answer while watching the screen | The screen does not freeze during analysis | P2 | manual | Not run | #62 |
| VO-07 | U, P, Voice recognition off | Run a session | No voice prompt and no microphone use | P2 | manual | Not run | |

## 5. History

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| HI-01 | U with 3+ sessions | Open History | Newest first; only own sessions | P1 | flutter `history` 1 | Partial (`23ad605`) | |
| HI-02 | U with sessions | Use Today / week / month filters | List and summary match the filter | P2 | flutter `history` 2, 5 | Pass (`23ad605`) | |
| HI-03 | U with sessions | Search, and filter by emotion and state | Matching sessions only | P2 | flutter `history` 3, 4 | Pass (`23ad605`) | |
| HI-04 | U, no session today, older ones exist | On the empty Today view tap Clear filters | Older sessions are shown, or the button is not offered | P2 | manual | Blocked (`23ad605`, phone) | #81 |
| HI-05 | U, no sessions | Open History | Empty state with Start New Session | P2 | flutter `history` 7 | Pass (`23ad605`) | |
| HI-06 | U, offline | Open History, then reconnect and Try Again | Error with retry; retry recovers | P2 | flutter `history` 8 | Pass (`23ad605`) | |
| HI-07 | U with a session | Open View Summary | The matching session: timeline, valid heart-rate values only, summary | P1 | flutter `history` 6; `session_details` 2, 3 | Partial (`23ad605`) | #39, #98 |
| HI-08 | U with a session | Open a finished session after a minute | AI summary goes from pending to ready, or shows a readable failure | P1 | flutter `session_details` 11 | Pass (`23ad605`, phone) | #89 |
| HI-09 | U with sessions | Select sessions and export | A file with the selected sessions | P2 | manual | Not run | |
| HI-10 | U with more than 1,000 readings | Open History and details | Nothing is cut off | P3 | flutter `paged_fetch` | Partial (`23ad605`) | #50 (closed) |

## 6. Insights and trends

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| IN-01 | U | Open the Insights tab | Header, period selector and content, or an empty state | P1 | Maestro `tabs` | Pass (`23ad605`, phone) | |
| IN-02 | U with sessions | Change the period, including a custom range | Numbers follow the period | P2 | flutter `insights` 1, 10 | Pass (`23ad605`) | |
| IN-03 | U with valid and invalid readings | Compare averages | Invalid sessions excluded; average heart rate and dominant emotion correct | P1 | flutter `insights` 2-5 | Pass (`23ad605`) | #39 |
| IN-04 | U with one session | Open Insights | Says there is not enough data | P3 | flutter `insights` 6, 7 | Pass (`23ad605`) | |
| IN-05 | AI summary failed | Tap retry | Generation runs again | P2 | flutter `insights` 8 | Pass (`23ad605`) | |
| IN-06 | U with 2+ weeks of data | Open Trends | Weekly trend covers the older week too | P2 | flutter `notifications` (trend) | Partial (`23ad605`) | #41 |
| IN-07 | U, small phone | Open Insights | No overflow or cut-off labels | P2 | manual | Fail (`23ad605`, phone) | #82 |
| IN-08 | U with a known session | Compare stress wording on user and admin screens | Same level for the same data | P2 | manual | Not run | #64, #69 |

## 7. Profile and settings

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| PR-01 | U | Open Home, History, Insights, Profile | Each tab opens | P1 | Maestro `tabs` | Pass (`23ad605`) | |
| PR-02 | U | Personal Information, edit and save | New values shown after reopening | P1 | flutter `profile` 3, 4 | Partial (`23ad605`) | |
| PR-03 | U | Enter an invalid email in the profile | Rejected with a message | P2 | flutter `profile` 5 | Pass (`23ad605`) | |
| PR-04 | U, P | Add a photo, then remove it | Avatar changes; initials return after removal | P2 | flutter `profile` 2 | Partial (`23ad605`) | |
| PR-05 | U | Open each Profile card | Each opens its screen | P2 | flutter `profile` 6-8 | Pass (`23ad605`, phone) | #99 |
| PR-06 | U | Appearance: Light, Dark, System | Applied and kept after restart | P2 | manual | Not run | |
| PR-07 | U | Help & Support | Contact details are real | P2 | manual | Fail (`23ad605`, phone) | #55 |
| PR-08 | U | Turn notification preferences off, finish a session | No notification or in-app entry for the disabled types | P2 | flutter `notifications` (off switches) | Partial (`23ad605`) | |
| PR-09 | U, P, Android 13+ | First launch, deny notifications | App works without OS notifications | P2 | manual | Not run | |
| PR-10 | U | Finish a session, tap the notification | Opens that session | P2 | flutter `notifications` (deep link) | Partial (`23ad605`) | |
| PR-11 | U | Privacy & Security, Export & email my data | Report arrives, or a share-as-file fallback with a readable message | P1 | manual | Not run | |
| PR-12 | Dedicated test account | Privacy & Security, Delete session history | History empty; profile kept | P2 | Maestro `common/delete_history` (off in CI) | Not run | |
| PR-13 | U, TalkBack and large font | Walk through the main screens | Controls announced; text readable; no overflow | P2 | flutter `a11y_labels` | Partial (`23ad605`) | #66, #67, #68, #99 |

## 8. Admin

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| AD-01 | A | Sign in | Admin dashboard with headline metrics | P1 | flutter `admin_dashboard` | Partial (`23ad605`) | |
| AD-02 | A | Users: search, filter tabs | List narrows correctly | P2 | flutter `admin_users` | Pass (`23ad605`) | |
| AD-03 | A | Add a test user | User appears and can sign in | P1 | manual | Not run | |
| AD-04 | A, test user | Block, then activate the user | Confirmation asked; status updates | P1 | flutter `admin_users` (block dialog) | Partial (`23ad605`) | |
| AD-05 | A, test user | Delete the user | Removed from the list | P1 | manual | Not run | |
| AD-06 | A | Sessions: tabs and search | Correct list; abandoned sessions not "Live" | P2 | flutter `admin_sessions` | Pass (`23ad605`) | |
| AD-07 | A | Open a session's detail | All sections, with retry on error | P2 | flutter `admin_session_detail` | Pass (`23ad605`) | |
| AD-08 | A, another user's test session | Delete session, then refresh | The session is gone, or the app says it was not deleted | P1 | manual | Not run | #36 |
| AD-09 | A | Analytics and insights, change the period | Metrics reload and match the data | P2 | flutter `admin_insights` | Partial (`23ad605`) | |
| AD-10 | A | Generate the AI report | Report sections, or a readable error | P2 | flutter `admin_ai_report` | Partial (`23ad605`) | |
| AD-11 | A | Settings, Log Out, Cancel, then confirm | Cancel keeps the session; confirm signs out | P2 | flutter `admin_settings` | Pass (`23ad605`) | |

## 9. Sensor (ESP32)

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| SEN-01 | P, E on its Wi-Fi hotspot, mobile data on | Connected Devices, connect | Connects and shows readings | P1 | manual | Not run | #53 |
| SEN-02 | P, E, Bluetooth | Pair and start a session | Heart rate and SpO2 within about 10 s | P1 | manual | Not run | #43 |
| SEN-03 | U | Find the control to choose Wi-Fi, Bluetooth or Simulated | A normal user can reach it | P2 | manual | Fail (`23ad605`, phone) | #54 |
| SEN-04 | Session with sensor | Lift the finger | NO FINGER shown; no stale number | P1 | manual | Not run | #51, #52 |
| SEN-05 | Session with sensor | Power the ESP32 off, then on | DISCONNECTED warning, then recovery | P1 | flutter `notifications` (disconnect) | Partial (`23ad605`) | #37 |
| SEN-06 | After SEN-05 | Check averages and trends | Disconnected period not counted | P2 | manual | Not run | #39 |
| SEN-07 | P, E, heart rate above 100 after exercise | Start a session | The real heart rate is accepted | P1 | manual | Not run | #40 |
| SEN-08 | Bad signal | Watch the card | Invalid values not shown as heart rate; warnings not repeated constantly | P2 | flutter `live_session` 5, 6 | Partial (`23ad605`) | |
| SEN-09 | Readiness, sensor on but absent | Open Session Readiness | Start blocked until connected or sensor turned off | P1 | flutter `session_readiness` 3, 11 | Partial (`23ad605`) | |
| SEN-10 | Session with sensor | Compare the on-screen range with the alert | They agree | P3 | manual | Not run | #65 |

## 10. Web

| ID | Preconditions | Steps | Expected result | Pri | Automated by | Status | Issue |
|---|---|---|---|---|---|---|---|
| WEB-01 | W | Open the site in Chrome, Edge, Firefox, Safari | Loads; refresh does not 404 | P1 | manual | Not run | |
| WEB-02 | W, U | Login, History, Insights, Profile | Same data as on the phone | P1 | manual | Not run | |
| WEB-03 | W | Open Settings sensor section | "Sensor setup is in the Android app" | P2 | manual | Not run | |
| WEB-04 | W | Resize between 375 px and 1440 px | Usable layout, no overflow | P2 | manual | Not run | |
| WEB-05 | W, iPhone | Open the live flow | Says Android only; no download button | P3 | flutter `mobile_only_screen` | Partial (`23ad605`) | |
