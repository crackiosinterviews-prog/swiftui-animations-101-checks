# Shared simulator recording helpers (source from record-*.sh).

freeze_status_bar() {
  local udid="$1"
  xcrun simctl status_bar "$udid" override \
    --time 9:41 \
    --batteryState charged \
    --batteryLevel 100 \
    --cellularBars 4 \
    --wifiBars 3 2>/dev/null || true
}

build_record_args() {
  RECORD_ARGS=(recordVideo --codec=h264 --force)
  if xcrun simctl io help recordVideo 2>&1 | grep -q -- '--rate'; then
    RECORD_ARGS+=(--rate=60)
  fi
}

# Launch app on scene, wait for UI, record, touch go-file, hold for content duration, SIGINT.
warm_record_with_go_file() {
  local udid="$1"
  local bundle_id="$2"
  local duration_sec="$3"
  local video="$4"
  local go_file="$5"
  local warmup_sec="${6:-3}"
  local ready_sec="${7:-1}"
  shift 7
  local -a launch_args=("$@")

  build_record_args

  rm -f "$go_file"
  freeze_status_bar "$udid"
  xcrun simctl terminate "$udid" "$bundle_id" 2>/dev/null || true
  sleep 1
  xcrun simctl launch "$udid" "$bundle_id" -- "${launch_args[@]}" >/dev/null 2>&1 &
  sleep "$warmup_sec"

  local raw_path="$video.raw.mov"
  if [[ -n "${RECORD_RAW_DIR:-}" ]]; then
    mkdir -p "$RECORD_RAW_DIR"
    raw_path="${RECORD_RAW_DIR}/$(basename "${video%.mov}").raw.mov"
    rm -f "$raw_path"
  fi

  xcrun simctl io "$udid" "${RECORD_ARGS[@]}" "$raw_path" &
  local rec_pid=$!
  local i=0
  while [[ ! -s "$raw_path" ]] && [[ "$i" -lt 40 ]]; do
    sleep 0.25
    i=$((i + 1))
  done
  sleep "$ready_sec"
  touch "$go_file"
  local extra_after_go="${RECORD_SLEEP_EXTRA_SEC:-0}"
  sleep "$(python3 -c "print(float('$duration_sec') + float('$extra_after_go'))")"
  sleep 0.35
  kill -INT "$rec_pid" 2>/dev/null || true
  wait "$rec_pid" 2>/dev/null || true
  sleep 0.75

  normalize_recording_cfr "$raw_path" "$video" "${RECORD_MAX_OUT_SEC:-}"
}

normalize_recording_cfr() {
  local input="$1"
  local output="$2"
  local max_duration="${3:-}"
  if ! command -v ffmpeg >/dev/null; then
    brew install ffmpeg
  fi
  local trim_args=()
  if [[ -n "$max_duration" ]]; then
    trim_args=(-t "$max_duration")
  fi
  # ffmpeg 7+ on GHA: use -fps_mode cfr (legacy -vsync is rejected).
  ffmpeg -y -hide_banner -loglevel error -i "$input" \
    "${trim_args[@]}" \
    -vf "fps=60" -fps_mode cfr -r 60 \
    -c:v libx264 -pix_fmt yuv420p -movflags +faststart \
    "$output"
}