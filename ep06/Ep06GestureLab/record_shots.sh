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
TRIM="$REPO_ROOT/ep06/trim_sim_clip.py"
APP_ID="com.crackiosinterviews.Ep06GestureLab"
SHOT_RETRIES="${EP06_SHOT_RETRIES:-3}"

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

reset_sim_apps() {
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl terminate "$UDID" com.apple.test.Ep06GestureLabUITests.xctrunner 2>/dev/null || true
  sleep 2
}

is_ax_flake() {
  local log="$1"
  grep -qE "AX loaded notification|failed to initialize for UI testing" "$log" 2>/dev/null
}

# Xcode sometimes sits 20s+ on waitForExistence; simctl then trims the wrong window.
is_slow_launch() {
  local log="$1"
  grep -qE "Waiting ([2-9][0-9]|[1-9][0-9]{2,})\.[0-9]+s for" "$log" 2>/dev/null && return 0
  # waitForExistence timeout is 5s in logs, but t= may be 30s+ before the first Press.
  grep -E "Press \"(gesture\.card|lane\.(uikit|swiftui)\.card)\"" "$log" 2>/dev/null \
    | head -1 | grep -qE "t =[[:space:]]+[2-9][0-9]\." && return 0
  return 1
}

run_one_test() {
  local shot="$1"
  xcodebuild -project Ep06GestureLab.xcodeproj -scheme Ep06GestureLab \
    -destination "id=$UDID" -derivedDataPath .dd \
    CODE_SIGNING_ALLOWED=NO \
    -only-testing:"Ep06GestureLabUITests/Ep06GestureLabUITests/$shot" \
    test-without-building > "$OUT/raw/$shot.log" 2>&1
}

WARMUP_LOG="$OUT/warmup.log"
echo "== Warmup UI test runner (no recording) =="
if ! xcodebuild -project Ep06GestureLab.xcodeproj -scheme Ep06GestureLab \
    -destination "id=$UDID" -derivedDataPath .dd \
    CODE_SIGNING_ALLOWED=NO \
    -only-testing:"Ep06GestureLabUITests/Ep06GestureLabUITests/testWarmup_LaunchDirector" \
    test-without-building > "$WARMUP_LOG" 2>&1; then
  if is_ax_flake "$WARMUP_LOG"; then
    echo "Warmup hit AX flake — rebooting simulator"
    xcrun simctl shutdown "$UDID" 2>/dev/null || true
    sleep 2
    xcrun simctl boot "$UDID"
    xcrun simctl bootstatus "$UDID" -b
    reset_sim_apps
    xcodebuild -project Ep06GestureLab.xcodeproj -scheme Ep06GestureLab \
      -destination "id=$UDID" -derivedDataPath .dd \
      CODE_SIGNING_ALLOWED=NO \
      -only-testing:"Ep06GestureLabUITests/Ep06GestureLabUITests/testWarmup_LaunchDirector" \
      test-without-building > "$WARMUP_LOG" 2>&1 || true
  else
    tail -30 "$WARMUP_LOG" || true
    echo "Warmup failed (non-AX)"
    exit 1
  fi
fi
reset_sim_apps

for SHOT in $SHOTS; do
  RAW="$OUT/raw/$SHOT.mov"
  NORM="$OUT/$SHOT.mov"
  attempt=1
  STATUS=1
  while [ "$attempt" -le "$SHOT_RETRIES" ]; do
    echo "== Recording $SHOT (attempt $attempt/$SHOT_RETRIES) =="
    rm -f "$RAW" "$NORM"
    xcrun simctl io "$UDID" recordVideo --codec h264 --force "$RAW" &
    REC=$!
    sleep 2.0
    if run_one_test "$SHOT"; then
      STATUS=0
    else
      STATUS=1
      tail -40 "$OUT/raw/$SHOT.log" || true
    fi
    sleep 0.5
    kill -INT "$REC" 2>/dev/null || true
    wait "$REC" 2>/dev/null || true

  if [ "$STATUS" -eq 0 ]; then
    break
  fi
  if [ "$attempt" -lt "$SHOT_RETRIES" ] && { is_ax_flake "$OUT/raw/$SHOT.log" || is_slow_launch "$OUT/raw/$SHOT.log"; }; then
    echo "AX/slow-launch flake on $SHOT — retrying after simulator reset"
    reset_sim_apps
    attempt=$((attempt + 1))
    continue
  fi
  break
  done

  if [ "$STATUS" -ne 0 ]; then
    echo "FAIL $SHOT (test failed — see $OUT/raw/$SHOT.log)"
    exit 1
  fi

  qa_attempt=1
  while [ "$qa_attempt" -le "$SHOT_RETRIES" ]; do
    ffmpeg -v error -y -i "$RAW" \
      -vf "fps=60,scale=1080:-2:flags=lanczos,format=yuv420p" \
      -c:v libx264 -crf 14 -preset slow -r 60 -fps_mode cfr -an "$NORM"
    case "$SHOT" in
      testShot01_HookFlickLands) TRIM_SEC=10.5 ;;
      testShot02_SnapBack) TRIM_SEC=7 ;;
      testShot03_TeleportBug) TRIM_SEC=10 ;;
      testShot04_CompareLanes) TRIM_SEC=8 ;;
      testShot05_SlowDragThenFlick) TRIM_SEC=9.5 ;;
      testShot06_ProjectionReveal) TRIM_SEC=8 ;;
      *) TRIM_SEC=10 ;;
    esac
    python3 "$TRIM" "$NORM" "$TRIM_SEC" 1.0 | tee -a "$OUT/$SHOT.trim.txt"
    TRIM_START=$(sed -n 's/.*start=\([0-9.]*\)s.*/\1/p' "$OUT/$SHOT.trim.txt" | tail -1)
    if python3 "$QA" "$NORM" --raw "$RAW" --trim-start "$TRIM_START" --trim-duration "$TRIM_SEC" | tee "$OUT/$SHOT.qa.txt"; then
      break
    fi
    if [ "$qa_attempt" -ge "$SHOT_RETRIES" ]; then
      echo "FAIL $SHOT (QA gate — see $OUT/$SHOT.qa.txt)"
      exit 1
    fi
    echo "QA flake on $SHOT (attempt $qa_attempt/$SHOT_RETRIES) — re-recording"
    qa_attempt=$((qa_attempt + 1))
    attempt=1
    STATUS=1
    while [ "$attempt" -le "$SHOT_RETRIES" ]; do
      echo "== Recording $SHOT (QA retry $qa_attempt, attempt $attempt/$SHOT_RETRIES) =="
      rm -f "$RAW" "$NORM"
      xcrun simctl io "$UDID" recordVideo --codec h264 --force "$RAW" &
      REC=$!
      sleep 2.0
      if run_one_test "$SHOT"; then
        STATUS=0
      else
        STATUS=1
        tail -40 "$OUT/raw/$SHOT.log" || true
      fi
      sleep 0.5
      kill -INT "$REC" 2>/dev/null || true
      wait "$REC" 2>/dev/null || true
      if [ "$STATUS" -eq 0 ]; then
        break
      fi
      if [ "$attempt" -lt "$SHOT_RETRIES" ] && { is_ax_flake "$OUT/raw/$SHOT.log" || is_slow_launch "$OUT/raw/$SHOT.log"; }; then
        reset_sim_apps
        attempt=$((attempt + 1))
        continue
      fi
      break
    done
    if [ "$STATUS" -ne 0 ]; then
      echo "FAIL $SHOT (test failed on QA retry — see $OUT/raw/$SHOT.log)"
      exit 1
    fi
  done
  reset_sim_apps
done

echo "All shots recorded: normalized in $OUT, raw in $OUT/raw"