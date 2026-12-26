#!/usr/bin/env bash
# Read-only launch and lifecycle QA against an existing signed Staging APK.
# Keep all assertions in ONE Bash process: emulator-runner starts a separate shell per script line.
set -euo pipefail
package=com.devbhoomisafar.app
mkdir -p qa-evidence
capture() {
  local result=$?
  trap - EXIT
  set +e
  adb logcat -d -b crash -v threadtime > qa-evidence/crash-log.txt
  adb logcat -d -b main -v threadtime -s AndroidRuntime ReactNativeJS ReactNative Expo > qa-evidence/runtime-log.txt
  adb shell dumpsys activity exit-info "$package" > qa-evidence/exit-info.txt
  adb shell dumpsys activity activities > qa-evidence/activity-state.txt
  adb exec-out screencap -p > qa-evidence/final-screen.png
  printf 'exit_code=%s\n' "$result" > qa-evidence/result.txt
  echo "Independent APK startup QA exit code: $result"
  if [[ "$result" != 0 ]]; then
    echo 'Crash buffer:'
    tail -n 100 qa-evidence/crash-log.txt
    echo 'Application exit info:'
    tail -n 60 qa-evidence/exit-info.txt
  fi
  exit "$result"
}
trap capture EXIT
: "${DSAFAR_QA_APK:?missing verified APK path}"
adb install -r "$DSAFAR_QA_APK"
adb shell am force-stop "$package"
adb logcat -c
component="$(adb shell cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$package" | tr -d '\r' | tail -n 1)"
[[ "$component" == "$package/"* ]]
launch() {
  local label="$1"
  adb shell am start -W -n "$component" | tee "qa-evidence/$label-start.txt"
  grep -Fq 'Status: ok' "qa-evidence/$label-start.txt"
  sleep 25
  local pid
  pid="$(adb shell pidof "$package" | tr -d '\r' || true)"
  [[ -n "$pid" ]] || { echo "FAIL: $label has no running app process"; return 1; }
  printf '%s\n' "$pid" > "qa-evidence/$label-pid.txt"
  adb shell dumpsys activity activities > "qa-evidence/$label-activities.txt"
  grep -E 'mResumedActivity|topResumedActivity|ResumedActivity' "qa-evidence/$label-activities.txt" | grep -F "$package" > "qa-evidence/$label-resumed.txt" || { echo "FAIL: $label is not the foreground activity"; return 1; }
  adb exec-out screencap -p > "qa-evidence/$label-screen.png"
  # UI dump is evidence only; animated tickers can prevent UIAutomator idle.
  timeout 15 adb shell uiautomator dump /sdcard/dsafar-qa.xml > /dev/null 2>&1 && adb pull /sdcard/dsafar-qa.xml "qa-evidence/$label-ui.xml" > /dev/null 2>&1 || true
  echo "PASS: $label is foreground with a live process"
}
launch cold-launch
adb shell input keyevent KEYCODE_HOME
sleep 3
launch return-from-background
adb shell am force-stop "$package"
launch restart-after-force-stop
adb logcat -d -b crash -v threadtime > qa-evidence/crash-log.txt
if grep -Fq "Process: $package," qa-evidence/crash-log.txt; then
  echo 'FAIL: application crash recorded by Android'
  exit 1
fi
echo 'PASS: three lifecycle checks; no application crash recorded. Not full E2E or physical-phone approval.'
