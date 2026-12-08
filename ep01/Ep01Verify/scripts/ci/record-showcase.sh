#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
REPO_ROOT="$(git rev-parse --show-toplevel)"
OUT="$REPO_ROOT/ep01/showcase"
mkdir -p "$OUT"

if ! command -v xcodegen >/dev/null; then
  brew install xcodegen
fi

echo "== Generate project =="
rm -rf Ep01Verify.xcodeproj
xcodegen generate --spec project.yml --project .

echo "== Toolchain =="
xcodebuild -version | tee "$OUT/toolchain.txt"
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
echo "SDK: $SDK" >> "$OUT/toolchain.txt"

echo "== Pro iPhone simulator (Dynamic Island) =="
DESTINATION=$(python3 <<'PY'
import json, subprocess, re
data = json.loads(subprocess.check_output(
    ["xcrun", "simctl", "list", "devices", "available", "-j"], text=True))
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime:
        continue
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    ver = (int(m.group(1)), int(m.group(2))) if m else (0, 0)
    for d in devices:
        name = d.get("name", "")
        if not d.get("isAvailable"):
            continue
        if "iPhone" in name and "Pro" in name:
            score = ver[0] * 100 + ver[1]
            if "Pro Max" in name:
                score += 10
            candidates.append((score, name, d["udid"], runtime))
if not candidates:
    raise SystemExit("No Pro iPhone simulators found")
candidates.sort(reverse=True)
_, name, udid, runtime = candidates[0]
print(f"platform=iOS Simulator,id={udid}")
open("/tmp/showcase_sim.txt", "w").write(f"{name} ({runtime})")
open("/tmp/showcase_udid.txt", "w").write(udid)
PY
)
UDID=$(cat /tmp/showcase_udid.txt)
echo "Simulator: $(cat /tmp/showcase_sim.txt)"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b

DERIVED="$ROOT/DerivedData-showcase"
rm -rf "$DERIVED"
xcodebuild \
  -project Ep01Verify.xcodeproj \
  -scheme Ep01Showcase \
  -destination "$DESTINATION" \
  -derivedDataPath "$DERIVED" \
  CODE_SIGNING_ALLOWED=NO \
  build

APP=$(find "$DERIVED" -name 'Ep01Showcase.app' -type d | head -1)
BUNDLE_ID=com.swiftuianimations101.Ep01Showcase
xcrun simctl install "$UDID" "$APP"

HOLD="${SHOWCASE_HOLD:-1.5}"
REPS="${SHOWCASE_REPS:-4}"
CYCLE="${SHOWCASE_CYCLE:-2.5}"
TAIL="${SHOWCASE_TAIL:-1.5}"
RECORD_READY_SEC="${SHOWCASE_RECORD_READY_SEC:-2}"
DURATION=$(python3 -c "h=float('$HOLD'); c=float('$CYCLE'); r=int('$REPS'); t=float('$TAIL'); print(h + r*c + t)")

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

record_scene() {
  local scene="$1"
  local base="$2"
  local mov="$OUT/${base}.mov"
  local png="$OUT/${base}.png"
  echo "== Showcase $scene (${DURATION}s @ 60fps, record-before-launch) =="
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  sleep 1
  record_then_launch "$DURATION" "$mov" \
    -Showcase "$scene" -ShowcaseAuto \
    -ShowcaseHold "$HOLD" -ShowcaseReps "$REPS" -ShowcaseCycle "$CYCLE"
  xcrun simctl io "$UDID" screenshot "$png" || true
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  sleep 1
}

SCENES=(two_lane gotcha uikit explicit_vs_implicit)
for s in "${SCENES[@]}"; do
  record_scene "$s" "showcase_${s}"
done

python3 - "$OUT" "${SCENES[@]}" <<'PY'
import json, subprocess, sys
from pathlib import Path
out = Path(sys.argv[1])
scenes = sys.argv[2:]
manifest = {"scenes": [], "simulator": Path("/tmp/showcase_sim.txt").read_text().strip() if Path("/tmp/showcase_sim.txt").exists() else ""}
for s in scenes:
    mov = out / f"showcase_{s}.mov"
    png = out / f"showcase_{s}.png"
    entry = {"id": s, "mov": mov.name, "png": png.name, "mov_bytes": mov.stat().st_size if mov.exists() else 0}
    if mov.exists():
        try:
            probe = subprocess.check_output([
                "ffprobe", "-v", "error", "-select_streams", "v:0",
                "-show_entries", "stream=width,height,duration,r_frame_rate",
                "-of", "json", str(mov)], text=True)
            data = json.loads(probe)["streams"][0]
            entry["width"] = int(data.get("width", 0))
            entry["height"] = int(data.get("height", 0))
            entry["duration_sec"] = float(data.get("duration", 0))
            entry["r_frame_rate"] = data.get("r_frame_rate")
        except Exception as e:
            entry["probe_error"] = str(e)
    manifest["scenes"].append(entry)
(out / "manifest.json").write_text(json.dumps(manifest, indent=2))
print(json.dumps(manifest, indent=2))
PY

ls -la "$OUT"