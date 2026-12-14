#!/usr/bin/env bash
# Records every Ep 06 shot on macOS (Xcode 16+). For each UI test: simctl recordVideo,
# keep RAW .mov, normalized 60 fps CFR .mov (no audio), and qa_sim_clip.py + contact sheet.
set -eo pipefail
cd "$(dirname "$0")"
REPO_ROOT="$(git rev-parse --show-toplevel)"
RUN_ID="${GITHUB_RUN_ID:-local}"
OUT="${EP06_CLIP_OUT:-$REPO_ROOT/ep06/clips/run-$RUN_ID}"
export EP06_SIMULATOR_DEVICE="${EP06_SIMULATOR_DEVICE:-iPhone 17 Pro Max}"
QA="$REPO_ROOT/ep06/qa_sim_clip.py"

SHOTS="${EP06_SHOTS:-testShot01_HookFlickLands testShot02_SnapBack testShot03_TeleportBug testShot04_CompareLanes testShot05_SlowDragThenFlick testShot06_ProjectionReveal}"

mkdir -p "$OUT/raw"

chmod +x scripts/ci/select-iphone-sim.py 2>/dev/null || true
DESTINATION=$(EP01_SIMULATOR_DEVICE="$EP06_SIMULATOR_DEVICE" python3 scripts/ci/select-iphone-sim.py --meta)
UDID=$(cat /tmp/ep01_sim_udid.txt)
echo "Simulator: $(cat /tmp/ep01_sim_meta.txt)" | tee "$OUT/simulator.txt"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl ui "$UDID" appearance dark

{
  echo "xcode: $(xcodebuild -version | tr '\n' ' ')"
  echo "sdk: $(xcrun --sdk iphonesimulator --show-sdk-version)"
  echo "simulator: $(cat /tmp/ep01_sim_meta.txt)"
  echo "udid: $UDID"
} | tee "$OUT/toolchain.txt"

xcodebuild -project Ep06GestureLab.xcodeproj -scheme Ep06GestureLab \
  -destination "id=$UDID" -derivedDataPath .dd \
  CODE_SIGNING_ALLOWED=NO \
  build-for-testing 2>&1 | tee "$OUT/build-for-testing.log" | tail -20

for SHOT in $SHOTS; do
  RAW="$OUT/raw/$SHOT.mov"
  NORM="$OUT/$SHOT.mov"
  echo "== Recording $SHOT =="
  xcrun simctl io "$UDID" recordVideo --codec h264 --force "$RAW" &
  REC=$!
  sleep 1.0
  if xcodebuild -project Ep06GestureLab.xcodeproj -scheme Ep06GestureLab \
      -destination "id=$UDID" -derivedDataPath .dd \
      CODE_SIGNING_ALLOWED=NO \
      -only-testing:"Ep06GestureLabUITests/Ep06GestureLabUITests/$SHOT" \
      test-without-building > "$OUT/raw/$SHOT.log" 2>&1; then
    STATUS=0
  else
    STATUS=1
    tail -40 "$OUT/raw/$SHOT.log" || true
  fi
  sleep 0.5
  kill -INT "$REC" 2>/dev/null || true
  wait "$REC" 2>/dev/null || true
  if [ "$STATUS" -ne 0 ]; then
    echo "FAIL $SHOT (test failed — see $OUT/raw/$SHOT.log)"
    exit 1
  fi
  ffmpeg -v error -y -i "$RAW" \
    -vf "fps=60,scale=1080:-2:flags=lanczos,format=yuv420p" \
    -c:v libx264 -crf 14 -preset slow -r 60 -fps_mode cfr -an "$NORM"
  python3 "$QA" "$NORM" | tee "$OUT/$SHOT.qa.txt"
done

echo "All shots recorded: normalized in $OUT, raw in $OUT/raw"