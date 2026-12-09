#!/bin/bash
# Builds the next build number, archives it, and uploads it to App Store Connect (TestFlight).
#
#   scripts/release.sh            # bump build number, test, archive, upload
#   scripts/release.sh --no-upload  # same, but stop after the archive (for checking)
#
# Needs: Xcode signed in to the Apple ID for team MRCW3M4AUZ (Xcode > Settings > Accounts),
# xcodegen, and a clean git working tree (so the build matches a commit).
set -euo pipefail
cd "$(dirname "$0")/.."

UPLOAD=1
[ "${1:-}" = "--no-upload" ] && UPLOAD=0

if [ -n "$(git status --porcelain)" ]; then
  echo "Commit or stash your changes first, so the uploaded build matches a commit." >&2
  git status --short >&2
  exit 1
fi

CURRENT=$(sed -nE 's/^ *CURRENT_PROJECT_VERSION: "?([0-9]+)"?.*/\1/p' project.yml)
VERSION=$(sed -nE 's/^ *MARKETING_VERSION: "?([0-9.]+)"?.*/\1/p' project.yml)
NEXT=$((CURRENT + 1))
echo "==> Forget Nothing $VERSION, build $CURRENT -> $NEXT"
sed -i '' -E "s/^( *CURRENT_PROJECT_VERSION: )\"?[0-9]+\"?/\1\"$NEXT\"/" project.yml
xcodegen generate >/dev/null

echo "==> Unit tests"
SIM=$(xcrun simctl list devices available | grep -E "    iPhone [0-9]+ Pro \(" | head -1 | grep -oE '[0-9A-F-]{36}')
xcodebuild test -project ForgetNothing.xcodeproj -scheme ForgetNothing -destination "id=$SIM" \
  -derivedDataPath build/DerivedData -only-testing:ForgetNothingTests -quiet

ARCHIVE="build/ForgetNothing-$NEXT.xcarchive"
echo "==> Archive $ARCHIVE"
xcodebuild archive -project ForgetNothing.xcodeproj -scheme ForgetNothing \
  -destination "generic/platform=iOS" -archivePath "$ARCHIVE" \
  -derivedDataPath build/DerivedData -allowProvisioningUpdates -quiet

git commit -q -m "Bump build number to $NEXT" -- project.yml

if [ "$UPLOAD" = 0 ]; then
  echo "Archived build $NEXT (not uploaded). Upload later with:"
  echo "  xcodebuild -exportArchive -archivePath \"$ARCHIVE\" -exportOptionsPlist ExportOptions.plist -exportPath build/export -allowProvisioningUpdates"
  exit 0
fi

echo "==> Upload to App Store Connect"
xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist ExportOptions.plist \
  -exportPath build/export -allowProvisioningUpdates

echo
echo "Uploaded $VERSION ($NEXT). It shows in App Store Connect > TestFlight after processing (5-30 min)."
echo "The build-number commit is local: push it with 'git push'."
