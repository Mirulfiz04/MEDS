# MEDS end-to-end flows (Maestro)

**Status: new.** The signed-out flows passed locally on a 15 Nov build; CI checks the current one.
The signed-in flows have not run yet.
CI runs them from `.github/workflows/maestro.yml` on every pushed branch (see that file for the secrets).

Layout (Page Object Model):

- `elements/pages.js`: every selector, one object per screen. Change a label here only.
- `common/`: shared steps. `flows/`: one test each, tagged `smoke`, `auth` or `destructive`.
- `config.yaml`: `maestro test e2e/maestro --include-tags=smoke -e APP_ID=...`

| Flow | What it checks | Test plan IDs |
|---|---|---|
| `flows/login.yaml` | Sign in, land on Home | A-02 |
| `flows/login_negative.yaml` | Empty and malformed input, unknown account stays on Login | A-03 |
| `flows/register_validation.yaml` | Registration form errors (creates no account) | A-01 (validation part) |
| `flows/tabs.yaml` | Home, History, Insights, Profile navigation | H-01 (navigation part) |
| `flows/logout.yaml` | Scroll to the end, Log Out, confirm | A-02 |
| `flows/camera_only_session.yaml` | Camera-only session start to stop, session appears in History | L-01, L-03, L-04, L-08 |
| `common/login.yaml`, `common/delete_history.yaml` | Shared steps (not run on their own) | |

Not automatable here: ESP32, smartwatch and voice (real hardware, microphone), emotion accuracy
(the emulator has no face), push notifications, email export.

## Rules

- **Credentials never go in files.** Use a **dedicated test account**, not a personal one.
  Pass them only with `-e` at run time. Note that Maestro stores run variables in plaintext under
  `~/.maestro/tests/`: delete old run folders, and never reuse a real password.
- The flows run against the **production Supabase project**. Every session is a real row.
  Use `CONFIRM_DEDICATED_ACCOUNT=yes` (clears that account's session history) only on a dedicated account.
- `APP_ID` is `com.mirulfiz.meds` on the `release/signing` branch and later. Older builds use
  `com.example.meds_flutter_no_python`.

## Prerequisites

1. An Android emulator or phone with the MEDS app installed (a debug or release APK).
   - Build needs **JDK 17 or 21** (Gradle 8.14 does not run on JDK 25) and Flutter 3.38.3, or
     download the `meds-apk` artifact from a green `main` run in GitHub Actions.
2. [Maestro](https://maestro.mobile.dev) CLI.
3. `adb` on the PATH (`%LOCALAPPDATA%\Android\Sdk\platform-tools`).

## Run (PowerShell)

Install the app:

```powershell
adb install -r app-release.apk
```

Set the test account for this terminal only (placeholders, use your own dedicated account):

```powershell
$env:TEST_USER_EMAIL = "<dedicated-test-account-email>"
```

```powershell
$env:TEST_USER_PASSWORD = "<its-password>"
```

Run one flow:

```powershell
maestro test -e APP_ID=com.mirulfiz.meds -e TEST_USER_EMAIL=$env:TEST_USER_EMAIL -e TEST_USER_PASSWORD=$env:TEST_USER_PASSWORD e2e/maestro/flows/login.yaml
```

Run all flows (dedicated account, clears its history):

```powershell
maestro test -e APP_ID=com.mirulfiz.meds -e CONFIRM_DEDICATED_ACCOUNT=yes -e TEST_USER_EMAIL=$env:TEST_USER_EMAIL -e TEST_USER_PASSWORD=$env:TEST_USER_PASSWORD e2e/maestro
```

Add `--exclude-tags=destructive` to leave out the flow that writes sessions and clears history.

Failure screenshots and logs land in `~/.maestro/tests/<timestamp>/`.

## Known limits

- `camera_only_session.yaml` uses two fixed waits (8 s and 5 s) because the screens show no text to wait on.
- The results page after "End Session" is not asserted (its text is unknown); the flow checks History instead.
- If `appId: ${APP_ID}` is rejected by your Maestro version, replace it with the literal id in each file.
- The CI job never fails the run yet (`continue-on-error`).
