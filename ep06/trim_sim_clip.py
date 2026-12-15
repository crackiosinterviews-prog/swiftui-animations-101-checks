#!/usr/bin/env python3
"""Trim a normalized simulator recording to the gesture action window (before QA).

XCUITest + simctl recordVideo includes xcodebuild launch and teardown; the useful
motion is a short burst in the middle. This finds the busiest few seconds of motion,
backs up by pad_before for lead-in, and rewrites the clip in place."""
import subprocess
import sys
from pathlib import Path


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True, check=True)


def motion_profile(clip: Path):
    sig = run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-i",
            str(clip),
            "-vf",
            "format=gray,scale=540:-2,tblend=all_mode=difference,signalstats,metadata=print:key=lavfi.signalstats.YAVG:file=-",
            "-f",
            "null",
            "-",
        ]
    ).stdout
    scores = [float(line.split("=")[1]) for line in sig.splitlines() if "YAVG" in line]
    moving = [s > 0.01 for s in scores]
    per_sec: dict[int, int] = {}
    for i, m in enumerate(moving):
        per_sec[i // 60] = per_sec.get(i // 60, 0) + int(m)
    return per_sec


def find_action_start(per_sec: dict[int, int]) -> int:
    if not per_sec:
        return 0
    # Ignore xcodebuild / simulator tail noise when locating the gesture burst.
    max_sec = max(0, max(per_sec) - 15)
    best_start, best_sum = 0, 0
    for s in range(max_sec + 1):
        window = sum(per_sec.get(s + k, 0) for k in range(3))
        if window > best_sum:
            best_sum = window
            best_start = s
    threshold = max(6, int(best_sum * 0.75))
    for s in range(max_sec + 1):
        if sum(per_sec.get(s + k, 0) for k in range(3)) >= threshold:
            for inner in range(s, min(s + 5, max_sec + 1)):
                if per_sec.get(inner, 0) >= 2:
                    return inner
            return s
    for s in range(max_sec + 1):
        if per_sec.get(s, 0) >= 3:
            return s
    return best_start


def main():
    clip = Path(sys.argv[1])
    target = float(sys.argv[2])
    pad_before = float(sys.argv[3]) if len(sys.argv) > 3 else 1.0

    per_sec = motion_profile(clip)
    action_start = find_action_start(per_sec)
    start = max(0.0, action_start - pad_before)
    tmp = clip.with_suffix(".trim.mov")
    end = start + target
    run(
        [
            "ffmpeg",
            "-y",
            "-v",
            "error",
            "-i",
            str(clip),
            "-ss",
            f"{start:.3f}",
            "-to",
            f"{end:.3f}",
            "-vf",
            "fps=60,scale=1080:-2:flags=lanczos,format=yuv420p",
            "-c:v",
            "libx264",
            "-crf",
            "14",
            "-preset",
            "slow",
            "-r",
            "60",
            "-fps_mode",
            "cfr",
            "-an",
            str(tmp),
        ]
    )
    dur = float(
        run(
            [
                "ffprobe",
                "-v",
                "error",
                "-show_entries",
                "format=duration",
                "-of",
                "default=nw=1:nk=1",
                str(tmp),
            ]
        ).stdout.strip()
    )
    if dur > target + 1.5:
        raise SystemExit(f"trim failed: output duration {dur:.2f}s > {target + 1.5}s")
    tmp.replace(clip)
    print(f"trim: action@~{action_start}s pad={pad_before}s -> start={start:.2f}s len={target}s (out {dur:.2f}s)")


if __name__ == "__main__":
    main()