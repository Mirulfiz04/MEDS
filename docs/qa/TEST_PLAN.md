# MEDS test plan

Baseline: `main` at `23ad605`. Test cases are in [TEST_CASES.md](TEST_CASES.md).

## 1. Scope

**In scope**

- The Flutter app: sign up, log in, live session (camera), voice check-in, heart-rate sensor
  (ESP32 over Wi-Fi or Bluetooth, and simulated), history, insights and trends, profile and
  settings, notifications, data export, admin screens.
- The web build on GitHub Pages: everything except live detection and sensors.

**Out of scope**

- Medical or clinical accuracy. MEDS is not a medical device.
- Model training quality (tracked as the `[AI-xx]` issues).
- Smartwatch heart rate: not on `main` yet (PR #27). Add its cases when it merges.
- iOS on a device. CI only checks that it compiles.
- Load and performance testing beyond the long-session case.
- Security testing: tracked separately.

## 2. Environments

| Env | What | Used for | Limits |
|---|---|---|---|
| CI | `flutter analyze` and `flutter test` on every PR | Logic and widget tests | No device, no backend |
| Emulator | Android API 34, Pixel 6, on GitHub Actions | Maestro flows on every branch push | Camera is fake; no Bluetooth, sensor or real voice |
| Android phone | Real phone, Android 12+ (used so far: Xiaomi Mi 11, Android 13) | Camera, voice, permissions, notifications, sensor | Manual; ideally also one Android 11 or older for the Bluetooth permission path |
| Web | Chrome, Edge, Firefox, Safari; 375 px and 1440 px | Web build | No live detection by design |
| Sensor bench | ESP32 board with MAX30102 | `SEN` cases | Needs the hardware |

All environments use the **one live Supabase project**. So:

- Use dedicated test accounts only: one normal user, one admin, one blocked user.
- Never run cases that change or delete data on a personal account.
- Every test session writes real rows; delete them afterwards.

## 3. Test types

| Type | Tool | Where | When |
|---|---|---|---|
| Static analysis | `flutter analyze` | CI | Every PR. Lint rules are currently off (#42) |
| Unit and widget | `flutter test` (191 tests passed at `23ad605`) | CI | Every PR |
| Script self-checks | `training/test_*.py` | CI | Every PR |
| Edge Function type check | `deno check` | CI | Every PR |
| End-to-end UI | Maestro ([meds-e2e](https://github.com/Mirulfiz04/meds-e2e)) | Emulator in CI | Every branch push and fork PR |
| Manual functional | [TEST_CASES.md](TEST_CASES.md) | Phone, web, sensor bench | Before each release |
| Exploratory | Free-form | Phone | After UI changes |
| Accessibility | TalkBack, large font, dark mode | Phone | Before each release (#66, #67, #68) |

## 4. Entry criteria

Start a manual test pass when all of these hold:

- The build is a named commit or tag on `main`.
- CI is green on that commit.
- The Maestro **job** succeeded. The job does not fail the workflow run yet, so open the job.
- Test accounts exist and the Supabase project is active (it pauses when idle).
- The phone has the build installed; sensor cases also need the board flashed and charged.

## 5. Exit criteria

A build can go to testers when:

- All P1 cases were run on that build, with no P1 failure.
- No open P1 defect without a written decision to accept it.
- P2 failures are filed as issues.
- Results are recorded with the build and the device.

## 6. Priority, status and defects

- **Priority:** P1 must pass before anyone gets a link. P2 should pass. P3 nice to have.
- **Status:** `Not run`, `Pass`, `Partial` (automation covers only part and that part passed),
  `Fail`, `Blocked`. `Pass` and `Partial` name the build.
- **Defects:** search open and closed issues first, then file on GitHub. Close only when the fix
  is merged to `main` and checked.

## 7. Risks

| Risk | Effect | Mitigation |
|---|---|---|
| One live backend for testing and users | Test data mixes with real data; a test can destroy data | Dedicated accounts; no destructive cases on personal accounts; see `docs/ENVIRONMENTS.md` |
| Every push to `main` deploys the web app and Edge Functions (#71) | A defect reaches users before manual testing | Finish checks on the branch before merging |
| Supabase free project pauses when idle | Deploys and sign-in fail | Check it is active before testing |
| Emulator cannot cover camera quality, voice, Bluetooth or the sensor | Hardware defects pass CI | Manual phone and bench pass before release |
| Maestro job is non-blocking (`continue-on-error`) | A failing flow is easy to miss | Read the job result; make it blocking once stable |
| Selectors use visible text | UI wording changes break flows | Move to the accessibility ids added in PR #46 |
| Only one phone model tested | Device-specific defects (permissions, battery limits) | Add a second Android version when possible |
| Release build fails locally with Android Studio's JDK 25 (#63) | Local builds fail | Build with JDK 17 |
| Face model weak on some emotions (#56, #59, #60, #72) | Emotion labels unreliable | Do not use emotion accuracy as a pass criterion |

## 8. Automation not yet built

Maestro: camera-only session in CI (the flow exists but is switched off), history filters,
insights periods, profile edit, admin screens. Test input injection for face, heart rate and
voice is tracked in #10, #11, #12.
