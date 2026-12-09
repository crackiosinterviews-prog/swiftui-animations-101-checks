#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
REPO_ROOT="$(git rev-parse --show-toplevel)"
OUT="$REPO_ROOT/ep01/showcase"
RAW_OUT="$OUT/raw"
mkdir -p "$OUT" "$RAW_OUT"
export RECORD_RAW_DIR="$RAW_OUT"
# shellcheck source=recording-common.sh
source "$(dirname "$0")/recording-common.sh"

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
WARMUP="${SHOWCASE_WARMUP_SEC:-3}"
RECORD_READY_SEC="${SHOWCASE_RECORD_READY_SEC:-0.35}"
GO_FILE="${SHOWCASE_RECORD_GO:-/tmp/showcase_record_go}"
DURATION=$(python3 -c "h=float('$HOLD'); c=float('$CYCLE'); r=int('$REPS'); t=float('$TAIL'); print(h + r*c + t)")
MIN_MOV_SEC="${SHOWCASE_MIN_SEC:-12.0}"
# Wall-clock cap for CFR output (~1s pre-go + 13s content + ≤0.5s encoder slack); verifier wants ≤14.8s total.
MAX_OUT_SEC=$(python3 -c "r=float('$RECORD_READY_SEC'); d=float('$DURATION'); print(round(r + d + 0.45, 2))")

record_scene() {
  local scene="$1"
  local base="$2"
  local mov="$OUT/${base}.mov"
  local png="$OUT/${base}.png"
  echo "== Showcase $scene (${DURATION}s content after go @ 60fps CFR, warmup ${WARMUP}s, max_out ${MAX_OUT_SEC}s) =="
  RECORD_MAX_OUT_SEC="$MAX_OUT_SEC"
  RECORD_SLEEP_EXTRA_SEC="${3:-0}"
  warm_record_with_go_file \
    "$UDID" "$BUNDLE_ID" "$DURATION" "$mov" "$GO_FILE" \
    "$WARMUP" "$RECORD_READY_SEC" \
    -Showcase "$scene" -ShowcaseAuto \
    -ShowcaseHold "$HOLD" -ShowcaseReps "$REPS" -ShowcaseCycle "$CYCLE" \
    -ShowcaseWaitForRecord -ShowcaseRecordGo "$GO_FILE"
  xcrun simctl io "$UDID" screenshot "$png" || true
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
  sleep 1
}

SCENES=(gotcha uikit explicit_vs_implicit two_lane)
for s in "${SCENES[@]}"; do
  attempt=1
  while [[ "$attempt" -le 3 ]]; do
    extra=0
    if [[ "$attempt" -gt 1 ]]; then extra=1.25; fi
    record_scene "$s" "showcase_${s}" "$extra"
    mov="$OUT/showcase_${s}.mov"
    if [[ -s "$mov" ]]; then
      actual=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$mov" 2>/dev/null || echo 0)
      if python3 -c "import sys; sys.exit(0 if float(sys.argv[1])>=float(sys.argv[2]) else 1)" "$actual" "$MIN_MOV_SEC"; then
        break
      fi
      echo "WARN: $s duration ${actual}s < ${MIN_MOV_SEC}s — retry $attempt"
    fi
    attempt=$((attempt + 1))
  done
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
                "-show_entries", "stream=width,height,duration,r_frame_rate,avg_frame_rate",
                "-of", "json", str(mov)], text=True)
            data = json.loads(probe)["streams"][0]
            entry["width"] = int(data.get("width", 0))
            entry["height"] = int(data.get("height", 0))
            entry["duration_sec"] = float(data.get("duration", 0))
            entry["r_frame_rate"] = data.get("r_frame_rate")
            entry["avg_frame_rate"] = data.get("avg_frame_rate")
        except Exception as e:
            entry["probe_error"] = str(e)
    manifest["scenes"].append(entry)
(out / "manifest.json").write_text(json.dumps(manifest, indent=2))
print(json.dumps(manifest, indent=2))
PY

ls -la "$OUT"