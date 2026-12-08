#!/usr/bin/env bash
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
OUT="${ARTIFACTS_DIR:-$ROOT/availability-artifacts}"
mkdir -p "$OUT"

if ! command -v xcodegen >/dev/null; then
  brew install xcodegen
fi

DESTINATION=$(python3 <<'PY'
import json, subprocess, re
out = subprocess.check_output(["xcrun", "simctl", "list", "devices", "available", "-j"], text=True)
data = json.loads(out)
candidates = []
for runtime, devices in data.get("devices", {}).items():
    if "iOS" not in runtime:
        continue
    m = re.search(r"iOS-(\d+)-(\d+)", runtime)
    ver = (int(m.group(1)), int(m.group(2))) if m else (0, 0)
    for d in devices:
        if d.get("isAvailable") and "iPhone" in d.get("name", ""):
            candidates.append((ver, d["udid"]))
candidates.sort(reverse=True)
if not candidates:
    raise SystemExit("no simulator")
print(f"platform=iOS Simulator,id={candidates[0][1]}")
PY
)

grep_swiftinterface() {
  local report="$OUT/swiftui-animation-value-availability.txt"
  SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
  echo "SDK: $SDK" | tee "$report"
  echo "--- SwiftUI animation(_:value:) from .swiftinterface ---" | tee -a "$report"
  local candidates=(
    "$SDK/usr/lib/swift/SwiftUI.swiftmodule/arm64-apple-ios-simulator.swiftinterface"
    "$SDK/usr/lib/swift/SwiftUI.swiftmodule/x86_64-apple-ios-simulator.swiftinterface"
  )
  local found=""
  for f in "${candidates[@]}"; do
    if [[ -f "$f" ]]; then
      found="$f"
      echo "FILE: $f" | tee -a "$report"
      grep -n 'animation' "$f" | grep -i 'value' | head -30 | tee -a "$report" || true
      echo "--- @available context (value overload) ---" | tee -a "$report"
      grep -n '@available' "$f" | grep -B0 -A0 'animation' | head -20 | tee -a "$report" || true
      awk '/func animation.*value/{for(i=NR-8;i<=NR+3;i++)if(i>0)print i":"; exit}' "$f" 2>/dev/null | while read -r line; do :; done
      grep -n 'func animation<V>' "$f" | head -10 | tee -a "$report" || true
      # Print declaration block around animation(_:value:)
      python3 - "$f" <<'PY' | tee -a "$report"
import sys, re
path = sys.argv[1]
lines = open(path).read().splitlines()
for i, ln in enumerate(lines):
    if re.search(r'func animation.*\bvalue\b', ln):
        start = max(0, i - 6)
        end = min(len(lines), i + 4)
        for j in range(start, end):
            print(f"{j+1}:{lines[j]}")
        print('---')
PY
    fi
  done
  if [[ -z "$found" ]]; then
    find "$SDK/usr/lib/swift" -name '*.swiftinterface' 2>/dev/null | while read -r f; do
      if grep -q 'animation.*value' "$f" 2>/dev/null; then
        echo "FILE: $f" | tee -a "$report"
        grep -n 'animation.*value' "$f" | head -20 | tee -a "$report" || true
        break
      fi
    done
  fi
}

try_build() {
  local dt="$1"
  local log="$OUT/build-ios-${dt}.log"
  echo "======== iOS ${dt} deployment target ========" | tee "$log"
  python3 - "$dt" <<'PY'
import sys, re
from pathlib import Path
dt = sys.argv[1]
text = Path("project.yml").read_text()
text = re.sub(r'iOS: "[0-9.]+"', f'iOS: "{dt}.0"', text, count=1)
Path("project.generated.yml").write_text(text)
PY
  rm -rf Ep01Verify.xcodeproj
  xcodegen generate --spec project.generated.yml --project . 2>&1 | tee -a "$log"
  set +e
  xcodebuild \
    -project Ep01Verify.xcodeproj \
    -scheme Ep01Verify \
    -destination "$DESTINATION" \
    -derivedDataPath "$ROOT/DerivedData-ios${dt}" \
    CODE_SIGNING_ALLOWED=NO \
    IPHONEOS_DEPLOYMENT_TARGET="${dt}.0" \
    build 2>&1 | tee -a "$log"
  local status=$?
  set -e
  echo "EXIT_CODE: $status" | tee -a "$log"
}

grep_swiftinterface
try_build 13
try_build 15

# Summarize availability errors
python3 <<'PY' | tee "$OUT/availability-summary.md"
import re
from pathlib import Path
out = Path(".")
apis = [
    "animation(_:value:)",
    "animation(_:body:)",
    "spring(duration:bounce:)",
    "withAnimation",
    "completion:",
    "springDuration",
    "UIView.animate",
    ".bouncy",
    ".smooth",
]
for dt in ("13", "15"):
    log = Path("availability-artifacts") / f"build-ios-{dt}.log"
    if not log.exists():
        continue
    text = log.read_text(errors="replace")
    print(f"\n## iOS {dt}.0 deployment target\n")
    print(f"- Build exit noted in log: `EXIT_CODE:` line")
    for api in apis:
        lines = [ln for ln in text.splitlines() if api.replace(":", "") in ln.replace(":", "") or api in ln]
        if not lines:
            # try simpler
            key = api.split("(")[0]
            lines = [ln for ln in text.splitlines() if key in ln and ("error:" in ln or "unavailable" in ln or "@available" in ln)]
        if lines:
            print(f"\n### `{api}`\n")
            for ln in lines[:15]:
                print(f"    {ln.strip()[:200]}")
PY

echo "Availability artifacts in $OUT"
ls -la "$OUT"