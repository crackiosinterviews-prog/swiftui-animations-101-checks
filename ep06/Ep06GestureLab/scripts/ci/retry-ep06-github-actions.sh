#!/usr/bin/env bash
# Rotate macOS runner labels when GitHub reports capacity failures (15m acquire timeout).
set -euo pipefail
REPO="crackiosinterviews-prog/swiftui-animations-101-checks"
BRANCH="cursor/ep06-gesture-springs-sim"
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
WF="$ROOT/.github/workflows/ep06-ios-record.yml"
RUNNERS=(macos-latest macos-15-intel macos-15 macos-14 macos-26)
MAX_ATTEMPTS=5
ACQUIRE_TIMEOUT_SEC=1200

is_capacity_failure() {
  local run_id="$1"
  gh run view "$run_id" --repo "$REPO" 2>/dev/null | grep -q "not acquired by Runner"
}

set_runner() {
  local label="$1"
  python3 - "$label" "$WF" <<'PY'
import re, sys
from pathlib import Path
label, path = sys.argv[1], Path(sys.argv[2])
text = path.read_text()
text = re.sub(r"runs-on:\s*macos-\S+", f"runs-on: {label}", text, count=1)
text = re.sub(r"workflow_matrix_runs_on=macos-\S+", f"workflow_matrix_runs_on={label}", text, count=1)
path.write_text(text)
print("runs-on:", label)
PY
}

attempt=1
runner_idx=0
while [[ "$attempt" -le "$MAX_ATTEMPTS" ]]; do
  label="${RUNNERS[$runner_idx]}"
  echo "=== Attempt $attempt/$MAX_ATTEMPTS runner=$label ==="
  cd "$ROOT"
  set_runner "$label"
  git add "$WF"
  if git diff --quiet "$WF"; then
    git commit --allow-empty -m "ci: ep06 record attempt $attempt on $label (no-op)"
  else
    git commit -m "ci: ep06 record attempt $attempt on $label"
  fi
  git push -u origin "$BRANCH"
  sleep 25
  run_id=$(gh run list --repo "$REPO" --branch "$BRANCH" --workflow ep06-ios-record.yml --limit 1 --json databaseId -q '.[0].databaseId')
  echo "Watching run $run_id"
  deadline=$((SECONDS + ACQUIRE_TIMEOUT_SEC))
  while true; do
    status=$(gh run view "$run_id" --repo "$REPO" --json status,conclusion -q '.status+" "+(.conclusion//"")')
    echo "$(date -u +%H:%M:%S) $status"
    case "$status" in
      in_progress*)
        gh run watch "$run_id" --repo "$REPO" --exit-status && exit 0
        exit 1
        ;;
      completed\ success)
        exit 0
        ;;
      completed\ failure|completed\ cancelled)
        if is_capacity_failure "$run_id"; then
          runner_idx=$((runner_idx + 1))
          [[ "$runner_idx" -ge "${#RUNNERS[@]}" ]] && runner_idx=0
          attempt=$((attempt + 1))
          break
        fi
        gh run view "$run_id" --repo "$REPO" --log-failed | tail -120
        exit 1
        ;;
    esac
    if [[ "$SECONDS" -gt "$deadline" ]]; then
      gh run cancel "$run_id" --repo "$REPO" 2>/dev/null || true
      runner_idx=$((runner_idx + 1))
      attempt=$((attempt + 1))
      break
    fi
    sleep 30
  done
done
echo "Exhausted runner rotation"
exit 1