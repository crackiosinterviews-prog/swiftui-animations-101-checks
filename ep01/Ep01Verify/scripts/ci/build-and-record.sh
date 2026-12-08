#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

echo "== Install XcodeGen if needed =="
if ! command -v xcodegen >/dev/null; then
  brew install xcodegen
fi

DEPLOYMENT_TARGET="${IPHONEOS_DEPLOYMENT_TARGET:-17.0}"
echo "== Generate Xcode project (iOS ${DEPLOYMENT_TARGET}) =="
python3 - "$DEPLOYMENT_TARGET" <<'PY'
import sys
from pathlib import Path
dt = sys.argv[1]
text = Path("project.yml").read_text()
import re
text = re.sub(r'iOS: "[0-9.]+"', f'iOS: "{dt}"', text, count=1)
Path("project.generated.yml").write_text(text)
PY
rm -rf Ep01Verify.xcodeproj
xcodegen generate --spec project.generated.yml --project .

echo "== Select simulator =="
DESTINATION=$(python3 <<'PY'
import json, subprocess, re
out = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"], text=True)
data = json.loads(out)
# Prefer iPhone 16 / 17 Pro on latest iOS runtime
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime or "SimRuntime" not in runtime:
        continue
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    ver = (int(m.group(1)), int(m.group(2))) if m else (0, 0)
    for d in devices:
        if not d.get("isAvailable"):
            continue
        name = d.get("name", "")
        if "iPhone" in name:
            candidates.append((ver, name, d["udid"]))
if not candidates:
    raise SystemExit("No iPhone simulators found")
candidates.sort(reverse=True)
_, name, udid = candidates[0]
print(f"platform=iOS Simulator,id={udid}")
open("/tmp/simulator_name.txt", "w").write(name)
open("/tmp/simulator_udid.txt", "w").write(udid)
PY
)
UDID=$(cat /tmp/simulator_udid.txt)
echo "Simulator: $(cat /tmp/simulator_name.txt) ($UDID)"

echo "== Boot simulator =="
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b

DERIVED="$ROOT/DerivedData"
rm -rf "$DERIVED"
echo "== xcodebuild =="
xcodebuild \
  -project Ep01Verify.xcodeproj \
  -scheme Ep01Verify \
  -destination "$DESTINATION" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  build

APP=$(find "$DERIVED" -name 'Ep01Verify.app' -type d | head -1)
test -n "$APP"
xcrun simctl install "$UDID" "$APP"
BUNDLE_ID=com.swiftuianimations101.Ep01Verify
ARTIFACTS="${ARTIFACTS_DIR:-$ROOT/artifacts}"
mkdir -p "$ARTIFACTS"

record_clip() {
  local mode="$1"
  local basename="$2"
  local video="$ARTIFACTS/${basename}.mov"
  local shot="$ARTIFACTS/${basename}.png"
  echo "== Recording $mode -> $video =="
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  sleep 1
  xcrun simctl launch "$UDID" "$BUNDLE_ID" -- -AutoDemo "$mode" &
  sleep 1
  xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$video" &
  local rec_pid=$!
  sleep 12
  kill -INT "$rec_pid" 2>/dev/null || true
  wait "$rec_pid" 2>/dev/null || true
  xcrun simctl io "$UDID" screenshot "$shot" || true
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  sleep 1
}

record_clip two_lane ep01_two_lane
record_clip gotcha ep01_gotcha
record_clip uikit ep01_uikit

echo "== UI test smoke =="
xcodebuild test \
  -project Ep01Verify.xcodeproj \
  -scheme Ep01Verify \
  -destination "$DESTINATION" \
  -derivedDataPath "$DERIVED" \
  -only-testing:Ep01VerifyUITests/Ep01VerifyUITests/testTwoLaneTap \
  CODE_SIGNING_ALLOWED=NO \
  2>&1 | tee "$ARTIFACTS/ui-test.log" || true

echo "== Done; artifacts in $ARTIFACTS =="
ls -la "$ARTIFACTS"