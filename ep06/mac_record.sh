#!/bin/bash
# Ep 06 recording (Xcode 16.x / iOS 18). Keeps every raw .mov under ~/ep06-record/out.
set -o pipefail
W=~/ep06-record
cd "$W/repo/ep06/Ep06GestureLab" || exit 1
OUT="$W/out"; mkdir -p "$OUT/raw"
DD="$W/dd"
APP_ID=com.crackiosinterviews.Ep06GestureLab
CARRY="${EP06_CARRY:-0}"
TAGS="${EP06_TAG:-}"
SHOTS="${EP06_SHOTS:-testShot01_HookFlickLands testShot02_SnapBack testShot03_TeleportBug testShot04_CompareLanes testShot05_SlowDragThenFlick testShot06_ProjectionReveal}"
if [ -n "${EP06_SIM_UDID:-}" ]; then
  UDID="$EP06_SIM_UDID"
else
UDID=$(xcrun simctl list devices available -j | python3 -c '
import json,sys,re
d=json.load(sys.stdin)["devices"];c=[]
for rt,ds in d.items():
  m=re.search(r"iOS-(\d+)-(\d+)",rt)
  if not m: continue
  for x in ds:
    if x["name"]=="iPhone 16 Pro" and x.get("isAvailable"): c.append(((int(m.group(1)),int(m.group(2))),x["udid"],rt))
if not c:
  sys.exit(1)
c.sort(reverse=True); print(c[0][1]); open("/tmp/ep06_rt.txt","w").write(c[0][2])')
fi
[ -n "$UDID" ] || { echo "no iPhone 16 Pro sim"; exit 1; }
echo "udid=$UDID runtime=$(cat /tmp/ep06_rt.txt) $(xcodebuild -version | tr '\n' ' ')" | tee "$OUT/toolchain.txt"
xcrun simctl boot "$UDID" 2>/dev/null; xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl ui "$UDID" appearance dark
if [ "${EP06_SKIP_BUILD:-0}" != 1 ]; then
  xcodebuild -project Ep06GestureLab.xcodeproj -scheme Ep06GestureLab -destination "id=$UDID" \
    -derivedDataPath "$DD" CODE_SIGNING_ALLOWED=NO build-for-testing > "$OUT/build.log" 2>&1
  if [ $? -ne 0 ]; then echo "BUILD FAILED"; grep -E "error:" "$OUT/build.log" | head -30; tail -15 "$OUT/build.log"; exit 2; fi
  echo "build ok"
fi
runt() { env TEST_RUNNER_EP06_CARRY="$CARRY" xcodebuild -project Ep06GestureLab.xcodeproj -scheme Ep06GestureLab -destination "id=$UDID" \
    -derivedDataPath "$DD" CODE_SIGNING_ALLOWED=NO -only-testing:"Ep06GestureLabUITests/Ep06GestureLabUITests/$1" \
    test-without-building > "$2" 2>&1; }
runt testWarmup_LaunchDirector "$OUT/warmup$TAGS.log"; echo "warmup exit=$?"
export TEST_RUNNER_EP06_CARRY="$CARRY"; echo "carry fallback=$CARRY"
T0=$(date "+%Y-%m-%d %H:%M:%S")
for S in $SHOTS; do
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null; sleep 1.5
  TAG="$S$TAGS"
  xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/raw/$TAG.mov" > "$OUT/raw/$TAG.rec.log" 2>&1 &
  REC=$!; sleep 2
  runt "$S" "$OUT/raw/$TAG.log"; ST=$?
  sleep 0.8; kill -INT $REC; wait $REC
  FAILMSG=$(grep -E "error: |XCTAssert" "$OUT/raw/$TAG.log" | head -3 | tr '\n' ' ')
  echo "$TAG exit=$ST size=$(stat -f%z "$OUT/raw/$TAG.mov" 2>/dev/null) $FAILMSG" | tee -a "$OUT/summary.txt"
done
xcrun simctl spawn "$UDID" log show --style compact --start "$T0" --predicate 'eventMessage CONTAINS "EP06REL"' > "$OUT/release_log$TAGS.txt" 2>&1
grep EP06REL "$OUT/release_log$TAGS.txt" | sed 's/.*EP06REL/EP06REL/' | tail -20
cd "$W" && tar czf "$W/out_run$TAGS.tgz" out && ls -la "$W/out_run$TAGS.tgz"