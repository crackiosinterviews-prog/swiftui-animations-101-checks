#!/usr/bin/env bash
# Pick Xcode.app under /Applications (newest, or EP01_PIN_XCODE=major.minor e.g. 26.3).
set -euo pipefail
PIN="${EP01_PIN_XCODE:-}"
BEST=""
BEST_KEY=0
while IFS= read -r -d '' app; do
  name=$(basename "$app" .app)
  key=$(echo "$name" | sed -E 's/Xcode_?([0-9]+)\.?([0-9]*)?.*/\1 \2/' | awk '{printf "%d%03d", $1, ($2==""?0:$2)}')
  if [[ -n "$PIN" ]]; then
    ver=$(echo "$name" | sed -E 's/Xcode_?([0-9]+)\.?([0-9]*)?.*/\1.\2/' | sed 's/\.$//')
    [[ "$ver" == "$PIN" ]] || continue
  fi
  if [[ "$key" -gt "$BEST_KEY" ]]; then
    BEST_KEY=$key
    BEST="$app"
  fi
done < <(find /Applications -maxdepth 1 -name 'Xcode*.app' -print0 2>/dev/null)

if [[ -z "$BEST" && -n "$PIN" ]]; then
  echo "ERROR: No Xcode matching EP01_PIN_XCODE=$PIN under /Applications" >&2
  ls -la /Applications/Xcode*.app 2>/dev/null || true
  exit 1
fi

if [[ -z "$BEST" ]]; then
  BEST="/Applications/Xcode.app"
fi

sudo xcode-select -s "$BEST/Contents/Developer"
echo "Selected: $BEST"
xcodebuild -version
xcrun --sdk iphonesimulator --show-sdk-path
swift --version