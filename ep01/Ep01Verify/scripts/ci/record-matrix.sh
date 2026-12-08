#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
REPO_ROOT="$(git rev-parse --show-toplevel)"
MATRIX_DIR="$REPO_ROOT/ep01/recordings/matrix"
mkdir -p "$MATRIX_DIR"

if ! command -v xcodegen >/dev/null; then
  brew install xcodegen
fi

DEPLOYMENT_TARGET="${IPHONEOS_DEPLOYMENT_TARGET:-17.0}"
python3 - "$DEPLOYMENT_TARGET" <<'PY'
import sys, re
from pathlib import Path
dt = sys.argv[1]
text = Path("project.yml").read_text()
text = re.sub(r'iOS: "[0-9.]+"', f'iOS: "{dt}"', text, count=1)
Path("project.generated.yml").write_text(text)
PY
rm -rf Ep01Verify.xcodeproj
xcodegen generate --spec project.generated.yml --project .

{
  echo "Xcode: $(xcodebuild -version | tr '\n' ' ')"
  echo "SDK: $(xcrun --sdk iphonesimulator --show-sdk-path)"
} | tee "$MATRIX_DIR/toolchain.txt"

echo "== Select newest Pro iPhone simulator =="
DESTINATION=$(python3 <<'PY'
import json, subprocess, re
data = json.loads(subprocess.check_output(
    ["xcrun", "simctl", "list", "devices", "available", "-j"], text=True))
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime or "SimRuntime" not in runtime:
        continue
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    ver = (int(m.group(1)), int(m.group(2))) if m else (0, 0)
    for d in devices:
        name = d.get("name", "")
        if not d.get("isAvailable") or "iPhone" not in name:
            continue
        score = ver[0] * 100 + ver[1]
        if "Pro" in name:
            score += 5
        if "Pro Max" in name:
            score += 10
        candidates.append((score, name, d["udid"], runtime))
if not candidates:
    raise SystemExit("No iPhone simulators found")
candidates.sort(reverse=True)
_, name, udid, runtime = candidates[0]
print(f"platform=iOS Simulator,id={udid}")
open("/tmp/matrix_sim.txt", "w").write(f"{name} ({runtime})")
open("/tmp/matrix_udid.txt", "w").write(udid)
PY
)
UDID=$(cat /tmp/matrix_udid.txt)
echo "Simulator: $(cat /tmp/matrix_sim.txt)" | tee -a "$MATRIX_DIR/toolchain.txt"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b

DERIVED="$ROOT/DerivedData-matrix"
rm -rf "$DERIVED"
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

CELLS=(T0 T1 T2 T3 T4 T5 T6 T7a T7b T7c T7d T8a T8b T9a T9b T10 T11 T11b T11c T12a T12b T12c SDK5 SDK6 SDK9)
MANIFEST="$MATRIX_DIR/manifest.json"
echo "[" > "$MANIFEST"
first=1

HOLD="${MATRIX_HOLD:-1.5}"
REPS="${MATRIX_REPS:-4}"
CYCLE="${MATRIX_CYCLE:-3.5}"
TAIL="${MATRIX_TAIL:-1.5}"
RECORD_READY_SEC="${MATRIX_RECORD_READY_SEC:-2}"
DEFAULT_DURATION=$(python3 -c "h=float('$HOLD'); c=float('$CYCLE'); r=int('$REPS'); t=float('$TAIL'); print(h + r*c + t)")

freeze_status_bar() {
  xcrun simctl status_bar "$UDID" override \
    --time 9:41 \
    --batteryState charged \
    --batteryLevel 100 \
    --cellularBars 4 \
    --wifiBars 3 2>/dev/null || true
}

record_then_launch() {
  local duration_sec="$1"
  local video="$2"
  shift 2
  local -a launch_args=("$@")
  local record_args=(recordVideo --codec=h264 --force)
  if xcrun simctl io help recordVideo 2>&1 | grep -q -- '--rate'; then
    record_args+=(--rate=60)
  fi
  freeze_status_bar
  xcrun simctl io "$UDID" "${record_args[@]}" "$video" &
  local rec_pid=$!
  sleep "$RECORD_READY_SEC"
  xcrun simctl launch "$UDID" "$BUNDLE_ID" -- "${launch_args[@]}" >/dev/null 2>&1 &
  sleep "$duration_sec"
  kill -INT "$rec_pid" 2>/dev/null || true
  wait "$rec_pid" 2>/dev/null || true
  sleep 0.5
}

record_matrix_cell() {
  local cell="$1"
  local base
  base=$(echo "$cell" | tr '[:upper:]' '[:lower:]')
  local video="$MATRIX_DIR/matrix_${base}.mov"
  local duration="${MATRIX_RECORD_SEC:-$DEFAULT_DURATION}"
  if [[ "$cell" == "SDK6" ]]; then
    duration=14
  fi
  echo "== Matrix $cell (${duration}s) -> $video =="
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  sleep 1
  local launch_args=(-MatrixCell "$cell" -MatrixAuto)
  if [[ "$cell" == "T12c" ]]; then
    launch_args+=(-MatrixAppearDelay "${MATRIX_APPEAR_DELAY:-4}")
    duration="${MATRIX_T12C_RECORD_SEC:-16}"
  fi
  record_then_launch "$duration" "$video" "${launch_args[@]}"
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  sleep 1

  local dur="null" res="null"
  if command -v ffprobe >/dev/null && test -s "$video"; then
    dur=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$video" 2>/dev/null || echo "null")
    res=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=s=x:p=0 "$video" 2>/dev/null || echo "null")
  fi
  if [[ "$first" -eq 1 ]]; then first=0; else echo "," >> "$MANIFEST"; fi
  printf '  {"cell":"%s","file":"%s","duration_sec":%s,"resolution":"%s","record_sec":%s}' \
    "$cell" "matrix_${base}.mov" "$dur" "$res" "$duration" >> "$MANIFEST"
}

for c in "${CELLS[@]}"; do
  record_matrix_cell "$c"
done
echo "" >> "$MANIFEST"
echo "]" >> "$MANIFEST"

echo "Matrix recordings in $MATRIX_DIR"
ls -la "$MATRIX_DIR"