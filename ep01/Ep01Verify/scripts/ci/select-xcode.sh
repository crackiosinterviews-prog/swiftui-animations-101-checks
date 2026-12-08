#!/usr/bin/env bash
# Pick the newest Xcode.app bundle under /Applications.
set -euo pipefail
BEST=""
BEST_KEY=0
while IFS= read -r -d '' app; do
  name=$(basename "$app" .app)
  key=$(echo "$name" | sed -E 's/Xcode_?([0-9]+)\.?([0-9]*)?.*/\1 \2/' | awk '{printf "%d%03d", $1, ($2==""?0:$2)}')
  if [[ "$key" -gt "$BEST_KEY" ]]; then
    BEST_KEY=$key
    BEST="$app"
  fi
done < <(find /Applications -maxdepth 1 -name 'Xcode*.app' -print0 2>/dev/null)

if [[ -z "$BEST" ]]; then
  BEST="/Applications/Xcode.app"
fi

sudo xcode-select -s "$BEST/Contents/Developer"
echo "Selected: $BEST"
xcodebuild -version
xcrun --sdk iphonesimulator --show-sdk-path
swift --version