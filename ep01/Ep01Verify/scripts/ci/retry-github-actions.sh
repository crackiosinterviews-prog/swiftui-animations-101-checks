#!/usr/bin/env bash
# Up to 4 CI attempts with runner label rotation on capacity failure.
set -euo pipefail
REPO="crackiosinterviews-prog/swiftui-animations-101-checks"
BRANCH="cursor/ep01-sdk-verify-3116"
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
WORKDIR="$ROOT"
RUNNERS=(macos-15 macos-14 macos-latest macos-26)
MAX_ATTEMPTS=4
ACQUIRE_TIMEOUT_SEC=1200

is_capacity_failure() {
  local run_id="$1"
  gh run view "$run_id" --repo "$REPO" 2>/dev/null | grep -q "not acquired by Runner"
}

set_runner() {
  local label="$1"
  python3 - "$label" <<'PY'
import sys, re
from pathlib import Path
label = sys.argv[1]
p = Path(".github/workflows/ep01-ios-verify.yml")
text = p.read_text()
text = re.sub(r"runs-on:\s*macos-\S+", f"runs-on: {label}", text, count=1)
p.write_text(text)
print(f"set runs-on: {label}")
PY
}

attempt=1
runner_idx=0
while [[ "$attempt" -le "$MAX_ATTEMPTS" ]]; do
  label="${RUNNERS[$runner_idx]}"
  echo "=== Attempt $attempt/$MAX_ATTEMPTS runner=$label ==="
  cd "$WORKDIR"
  set_runner "$label"
  git add .github/workflows/ep01-ios-verify.yml
  git commit -m "ci: attempt $attempt on $label" 2>/dev/null || git commit --allow-empty -m "ci: attempt $attempt retry on $label"
  git push -u origin "$BRANCH"
  sleep 25
  run_id=$(gh run list --repo "$REPO" --branch "$BRANCH" --limit 1 --json databaseId -q '.[0].databaseId')
  echo "Watching run $run_id"
  deadline=$((SECONDS + ACQUIRE_TIMEOUT_SEC))
  while true; do
    status=$(gh run view "$run_id" --repo "$REPO" --json status,conclusion -q '.status+" "+(.conclusion//"")')
    echo "$(date -u +%H:%M:%S) $status"
    case "$status" in
      in_progress*|completed\ success)
        gh run watch "$run_id" --repo "$REPO" --exit-status && exit 0
        exit 1
        ;;
      completed\ failure|completed\ cancelled)
        if is_capacity_failure "$run_id"; then
          echo "Capacity failure on $label"
          runner_idx=$((runner_idx + 1))
          if [[ "$runner_idx" -ge "${#RUNNERS[@]}" ]]; then
            runner_idx=0
          fi
          attempt=$((attempt + 1))
          break
        else
          echo "Non-capacity failure — stopping"
          gh run view "$run_id" --repo "$REPO" --log-failed | tail -100
          exit 1
        fi
        ;;
    esac
    if [[ "$SECONDS" -gt "$deadline" ]]; then
      echo "Acquire timeout on $label"
      gh run cancel "$run_id" --repo "$REPO" 2>/dev/null || true
      runner_idx=$((runner_idx + 1))
      attempt=$((attempt + 1))
      break
    fi
    sleep 30
  done
done
echo "Exhausted attempts"
exit 1