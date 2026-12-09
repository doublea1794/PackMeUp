#!/bin/bash
# Captures App Store screenshots on the required device sizes.
#
#   scripts/screenshots.sh            # 6.9" iPhone + 13" iPad
#   scripts/screenshots.sh "iPhone 18 Pro Max"
#
# Each device gets a fresh install with demo data and a 9:41 status bar.
# Output: docs/app-store/screenshots/<device> - <n-screen>.png
set -euo pipefail
cd "$(dirname "$0")/.."

DEVICES=("$@")
[ ${#DEVICES[@]} -eq 0 ] && DEVICES=("iPhone 18 Pro Max" "iPad Pro 13-inch (M5)")
OUT="$PWD/docs/app-store/screenshots"
BUNDLE_ID="com.mrcw3m4auz.packmeup"
mkdir -p "$OUT"

xcodegen generate >/dev/null

for NAME in "${DEVICES[@]}"; do
  UDID=$(xcrun simctl list devices available | grep -F "    $NAME (" | head -1 | grep -oE '[0-9A-F-]{36}' || true)
  if [ -z "$UDID" ]; then echo "No simulator named '$NAME'. Create it in Xcode > Window > Devices and Simulators." >&2; exit 1; fi
  echo "==> $NAME ($UDID)"
  xcrun simctl boot "$UDID" 2>/dev/null || true
  xcrun simctl bootstatus "$UDID" >/dev/null
  xcrun simctl status_bar "$UDID" override --time "9:41" --dataNetwork wifi --wifiBars 3 \
    --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100
  xcrun simctl uninstall "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  rm -f "$OUT/$NAME - "*.png

  TEST_RUNNER_SCREENSHOT_DIR="$OUT" xcodebuild test \
    -project ForgetNothing.xcodeproj -scheme ForgetNothing \
    -destination "id=$UDID" -derivedDataPath build/DerivedData \
    -only-testing:ForgetNothingUITests/AppStoreScreenshots \
    | grep -E "error:|Test Case.*(passed|failed)|TEST (SUCCEEDED|FAILED)" || true

  xcrun simctl status_bar "$UDID" clear
done

echo
ls -1 "$OUT"
