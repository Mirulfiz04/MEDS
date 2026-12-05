#!/usr/bin/env bash
# Runs the Maestro flows on the CI emulator. Called by .github/workflows/maestro.yml.
set -uo pipefail
cd "$(dirname "$0")"
OUT="${OUT:-$PWD/screenshots}"

APP_ID=$(grep -oP 'applicationId\s*=\s*"\K[^"]+' ../../android/app/build.gradle.kts)
[ -n "$APP_ID" ] || { echo "applicationId not found"; exit 1; }
adb install -r ../../build/app/outputs/flutter-apk/app-debug.apk || exit 1
# A slow CI emulator raises "Pixel Launcher isn't responding", which covers the app.
adb shell settings put global hide_error_dialogs 1
adb shell am broadcast -a android.intent.action.CLOSE_SYSTEM_DIALOGS

flows=(login_negative register_validation)
if [ -n "${TEST_USER_EMAIL:-}" ] && [ -n "${TEST_USER_PASSWORD:-}" ]; then
  flows+=(login tabs logout)
  # The session flow writes real rows and clears history, so it needs an explicit opt-in.
  [ "${DEDICATED_ACCOUNT:-}" = "yes" ] && flows+=(camera_only_session)
else
  echo "::warning::MAESTRO_TEST_EMAIL / MAESTRO_TEST_PASSWORD not set - running signed-out flows only."
fi

mkdir -p "$OUT"
failed=()
for f in "${flows[@]}"; do
  echo "::group::$f"
  maestro test \
    -e APP_ID="$APP_ID" \
    -e TEST_USER_EMAIL="${TEST_USER_EMAIL:-}" \
    -e TEST_USER_PASSWORD="${TEST_USER_PASSWORD:-}" \
    -e CONFIRM_DEDICATED_ACCOUNT="${DEDICATED_ACCOUNT:-no}" \
    "flows/$f.yaml" || { failed+=("$f"); adb exec-out screencap -p > "$OUT/$f.png"; }
  echo "::endgroup::"
done

echo "ran: ${flows[*]}"
[ ${#failed[@]} -eq 0 ] || { echo "::error::Maestro flows failed: ${failed[*]}"; exit 1; }
