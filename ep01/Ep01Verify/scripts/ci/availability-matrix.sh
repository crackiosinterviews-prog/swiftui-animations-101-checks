#!/usr/bin/env bash
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
OUT="${ARTIFACTS_DIR:-$ROOT/availability-artifacts}"
mkdir -p "$OUT"

if ! command -v xcodegen >/dev/null; then
  brew install xcodegen
fi

SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
echo "SDK: $SDK" | tee "$OUT/environment.txt"
xcodebuild -version | tee -a "$OUT/environment.txt"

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
print(f"platform=iOS Simulator,id={candidates[0][1]}")
PY
)

grep_animation_symbols() {
  local report="$OUT/swiftui-animation-apis.txt"
  echo "--- SDK-4: animation(value:), animation(body:), animation(_:) @available ---" | tee "$report"
  local iface
  iface=$(find "$(xcode-select -p)" /Applications/Xcode*.app -path '*SwiftUI*.swiftinterface' 2>/dev/null | head -1)
  if [[ -z "$iface" ]]; then
    echo "No SwiftUI.swiftinterface found" | tee -a "$report"
    return
  fi
  echo "FILE: $iface" | tee -a "$report"
  grep -n 'func animation' "$iface" | tee -a "$report" || true
  python3 - "$iface" <<'PY' | tee -a "$report"
import sys, re
lines = open(sys.argv[1]).read().splitlines()
patterns = [
    r'animation.*\bvalue\b',
    r'animation.*\bbody\b',
    r'func animation\(',
]
for pat in patterns:
    print(f"\n### pattern: {pat}\n")
    for i, ln in enumerate(lines):
        if re.search(pat, ln):
            block = lines[max(0, i - 10): min(len(lines), i + 6)]
            for j, row in enumerate(block, start=max(1, i - 9)):
                mark = ">" if j == i + 1 else " "
                print(f"{mark} {j}:{row}")
            print("---")
            break
PY
}

grep_swiftinterface() {
  local report="$OUT/swiftui-animation-value-availability.txt"
  echo "--- find SwiftUI swiftinterface / private ---" | tee "$report"
  find /Applications/Xcode*.app/Contents/Developer/Platforms/iPhoneSimulator.platform/Developer/SDKs -name '*.swiftinterface' 2>/dev/null \
    | grep -i swiftui | head -20 | tee -a "$report" || true
  while IFS= read -r f; do
    if grep -q 'animation.*value' "$f" 2>/dev/null; then
      echo "FILE: $f" | tee -a "$report"
      grep -n 'func animation' "$f" | grep -i value | head -15 | tee -a "$report" || true
      python3 - "$f" <<'PY' | tee -a "$report"
import sys, re
lines = open(sys.argv[1]).read().splitlines()
for i, ln in enumerate(lines):
    if re.search(r'func animation.*\bvalue\b', ln):
        for j in range(max(0,i-8), min(len(lines), i+5)):
            print(f"{j+1}:{lines[j]}")
        break
PY
      break
    fi
  done < <(find /Applications/Xcode*.app -path '*SwiftUI*.swiftinterface' 2>/dev/null)
}

symbolgraph_probe() {
  local report="$OUT/symbolgraph-animation-value.txt"
  echo "--- swift-symbolgraph-extract (minimal probe module) ---" | tee "$report"
  local PROBE="$OUT/AnimationValueProbe"
  rm -rf "$PROBE"
  mkdir -p "$PROBE"
  cat > "$PROBE/Probe.swift" <<'SWIFT'
import SwiftUI
@available(iOS 13.0, *)
public struct AnimationValueProbe: View {
    @State private var flag = false
    public init() {}
    public var body: some View {
        Circle().animation(.default, value: flag)
    }
}
SWIFT
  set +e
  xcrun swift-symbolgraph-extract \
    -sdk "$SDK" \
    -target arm64-apple-ios13.0-simulator \
    -module-name AnimationValueProbe \
    -emit-extension-block-symbols \
    "$PROBE/Probe.swift" \
    -output-dir "$PROBE/symbols" 2>&1 | tee -a "$report"
  find "$PROBE/symbols" -name '*.json' -exec grep -l 'animation' {} \; 2>/dev/null | head -3 | while read -r j; do
    echo "JSON: $j" | tee -a "$report"
    grep -E 'animation|availability|introduced' "$j" | head -40 | tee -a "$report"
  done
  set -e
}

swiftc_probe() {
  local dt="$1"
  local log="$OUT/swiftc-probe-ios-${dt}.log"
  local PROBE="$OUT/probe-${dt}"
  mkdir -p "$PROBE"
  cat > "$PROBE/Probe.swift" <<'SWIFT'
import SwiftUI
struct AnimationValueProbe: View {
    @State private var isOn = false
    var body: some View {
        Circle()
            .offset(x: isOn ? 20 : 0)
            .animation(.default, value: isOn)
    }
}
SWIFT
  echo "swiftc -typecheck iOS ${dt}" | tee "$log"
  set +e
  xcrun swiftc -typecheck \
    -sdk "$SDK" \
    -target "arm64-apple-ios${dt}.0-simulator" \
    "$PROBE/Probe.swift" 2>&1 | tee -a "$log"
  echo "EXIT: ${PIPESTATUS[0]}" | tee -a "$log"
  set -e
}

ios13_uikit_shell_build() {
  local log="$OUT/build-ios-13-uikit-shell.log"
  local GEN="$OUT/ios13-shell"
  rm -rf "$GEN"
  mkdir -p "$GEN/Sources"
  cat > "$GEN/Sources/main.swift" <<'SWIFT'
import UIKit
import SwiftUI

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        struct Probe: View {
            @State var isOn = false
            var body: some View {
                Circle().animation(.default, value: isOn)
            }
        }
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UIHostingController(rootView: Probe())
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
SWIFT
  echo "UIKit shell + animation(value:) @ iOS 13 deploy" | tee "$log"
  set +e
  xcrun swiftc -typecheck \
    -sdk "$SDK" \
    -target arm64-apple-ios13.0-simulator \
    "$GEN/Sources/main.swift" 2>&1 | tee -a "$log"
  echo "EXIT: ${PIPESTATUS[0]}" | tee -a "$log"
  set -e
}

try_app_build() {
  local dt="$1"
  local log="$OUT/build-ios-${dt}.log"
  echo "======== iOS ${dt} deployment target (full app) ========" | tee "$log"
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
  local gen_ec=${PIPESTATUS[0]}
  echo "XCODEGEN_EXIT: $gen_ec" | tee -a "$log"
  set +e
  xcodebuild \
    -project Ep01Verify.xcodeproj \
    -scheme Ep01Verify \
    -destination "$DESTINATION" \
    -derivedDataPath "$ROOT/DerivedData-ios${dt}" \
    CODE_SIGNING_ALLOWED=NO \
    IPHONEOS_DEPLOYMENT_TARGET="${dt}.0" \
    build 2>&1 | tee -a "$log"
  echo "EXIT_CODE: ${PIPESTATUS[0]}" | tee -a "$log"
  set -e
}

grep_animation_symbols
grep_swiftinterface
symbolgraph_probe
swiftc_probe 13
swiftc_probe 14
swiftc_probe 15
ios13_uikit_shell_build
try_app_build 14
try_app_build 13

python3 <<'PY' | tee "$OUT/availability-summary.md"
from pathlib import Path
out = Path(".")
def errors_for(log_name, apis):
    log = out / "availability-artifacts" / log_name
    if not log.exists():
        return
    text = log.read_text(errors="replace")
    print(f"\n## {log_name}\n")
    if "EXIT" in text or "EXIT_CODE" in text:
        for line in text.splitlines():
            if "EXIT" in line:
                print(f"- {line.strip()}")
    for api in apis:
        hits = [ln.strip() for ln in text.splitlines() if "error:" in ln and api in ln]
        if hits:
            print(f"\n### `{api}`\n")
            for h in hits[:8]:
                print(f"- `{h}`")
for name in ("swiftc-probe-ios-13.log", "swiftc-probe-ios-14.log", "swiftc-probe-ios-15.log",
             "build-ios-13-uikit-shell.log", "build-ios-14.log", "build-ios-13.log"):
    errors_for(name, ["animation", "value:", "main()", "Scene", "NavigationStack"])
PY

echo "Availability artifacts in $OUT"
ls -la "$OUT"