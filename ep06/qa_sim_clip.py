#!/usr/bin/env python3
"""Motion / tap QA gate for one normalized simulator clip (run before a clip goes into any edit).

Fails (exit 1) when:
  - the normalized file does not fully decode, or is not 60 fps CFR,
  - there is no real motion on the raw simctl capture (dead tap), or
  - a frozen run longer than 2.5 s appears between dense motion on the normalized clip.
Prints motion profiles to match against SIM_SHOTLIST.md, and writes a contact sheet.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

# 540p gray frame-diff scale; 0.01 catches slow drags without lowering the 20-frame floor.
MOTION_THRESH = 0.01
MIN_MOVING = 20
MIN_DENSE_SECS = 2
DENSE_PER_SEC = 4  # on 60 fps CFR normalized freeze window
RAW_DENSE_PER_SEC = 2  # on sparse simctl VFR timestamps


def run(cmd: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, capture_output=True, text=True)


def frame_times(path: Path) -> list[float]:
    text = run(
        [
            "ffprobe",
            "-v",
            "error",
            "-select_streams",
            "v:0",
            "-show_entries",
            "frame=best_effort_timestamp_time",
            "-of",
            "csv=p=0",
            str(path),
        ]
    ).stdout
    out: list[float] = []
    for line in text.splitlines():
        line = line.strip().rstrip(",")
        if line:
            out.append(float(line))
    return out


def motion_scores(path: Path, *, vsync_passthrough: bool) -> list[float]:
    cmd = ["ffmpeg", "-v", "error"]
    if vsync_passthrough:
        cmd += ["-vsync", "0"]
    cmd += [
        "-i",
        str(path),
        "-vf",
        "format=gray,scale=540:-2,tblend=all_mode=difference,signalstats,metadata=print:key=lavfi.signalstats.YAVG:file=-",
        "-f",
        "null",
        "-",
    ]
    sig = run(cmd).stdout
    return [float(line.split("=")[1]) for line in sig.splitlines() if "YAVG" in line]


def raw_segment_motion(
    raw: Path, t_start: float, t_end: float
) -> tuple[int, int, dict[int, int]]:
    times = frame_times(raw)
    scores = motion_scores(raw, vsync_passthrough=True)
    per_sec: dict[int, int] = {}
    moving = 0
    for i, score in enumerate(scores):
        ts = times[i + 1] if i + 1 < len(times) else times[-1]
        if ts < t_start or ts > t_end:
            continue
        if score > MOTION_THRESH:
            moving += 1
            sec = int(ts)
            per_sec[sec] = per_sec.get(sec, 0) + 1
    dense = sum(1 for c in per_sec.values() if c >= RAW_DENSE_PER_SEC)
    return moving, dense, per_sec


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("clip", type=Path, help="normalized 60 fps CFR .mov")
    parser.add_argument("--raw", type=Path, help="raw simctl recordVideo .mov")
    parser.add_argument("--trim-start", type=float, default=None, help="seconds into raw")
    parser.add_argument("--trim-duration", type=float, default=None, help="exported action length")
    args = parser.parse_args()
    clip = args.clip
    ok = True

    probe = json.loads(
        run(
            [
                "ffprobe",
                "-v",
                "error",
                "-select_streams",
                "v:0",
                "-show_entries",
                "stream=avg_frame_rate,width,height:format=duration",
                "-of",
                "json",
                str(clip),
            ]
        ).stdout
    )
    fps = probe["streams"][0]["avg_frame_rate"]
    if fps != "60/1":
        print("FAIL fps", fps)
        ok = False
    dec = run(["ffmpeg", "-v", "error", "-i", str(clip), "-f", "null", "-"])
    if dec.stderr.strip():
        print("FAIL decode:", dec.stderr.strip()[:400])
        ok = False

    if args.raw and args.trim_start is not None and args.trim_duration is not None:
        t0 = args.trim_start
        t1 = t0 + args.trim_duration
        moving, dense_n, per_sec = raw_segment_motion(args.raw, t0, t1)
        print(
            f"raw motion ({t0:.2f}s..{t1:.2f}s) thresh={MOTION_THRESH}: "
            f"moving {moving}, dense_secs {dense_n}"
        )
        print("raw moving frames per second:", dict(sorted(per_sec.items())))
        if moving < MIN_MOVING or dense_n < MIN_DENSE_SECS:
            print("FAIL no motion on raw capture (dead tap?)")
            ok = False
    else:
        scores = motion_scores(clip, vsync_passthrough=False)
        moving_flags = [s > MOTION_THRESH for s in scores]
        per_sec = {}
        for i, m in enumerate(moving_flags):
            per_sec[i // 60] = per_sec.get(i // 60, 0) + int(m)
        dense_secs = [s for s, c in per_sec.items() if c >= DENSE_PER_SEC]
        print(f"norm motion: frames {len(scores)}, moving {sum(moving_flags)}, dense_secs {len(dense_secs)}")
        if sum(moving_flags) < MIN_MOVING or len(dense_secs) < MIN_DENSE_SECS:
            print("FAIL no motion (dead tap?) — pass --raw and trim window for VFR simctl captures")
            ok = False

    scores = motion_scores(clip, vsync_passthrough=False)
    moving = [s > MOTION_THRESH for s in scores]
    per_sec = {}
    for i, m in enumerate(moving):
        per_sec[i // 60] = per_sec.get(i // 60, 0) + int(m)
    dense_secs = [s for s, c in per_sec.items() if c >= DENSE_PER_SEC]
    if dense_secs:
        a_sec, b_sec = min(dense_secs), max(dense_secs)
        b_sec = min(max(per_sec), b_sec + 3)
        a = a_sec * 60
        b = min(len(moving) - 1, (b_sec + 1) * 60 - 1)
        cur = best = 0
        for m in moving[a : b + 1]:
            cur = 0 if m else cur + 1
            best = max(best, cur)
        print(
            f"norm freeze check {a/60:.2f}s..{b/60:.2f}s, "
            f"longest still inside {best/60:.2f}s"
        )
        if best > 150:
            print("FAIL long frozen run inside the action")
            ok = False
    print("norm moving frames per second:", per_sec)

    sheet = clip.parent / (clip.stem + ".contact.png")
    run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-i",
            str(clip),
            "-vf",
            "fps=2,scale=270:-2,tile=6x4",
            "-frames:v",
            "1",
            str(sheet),
        ]
    )
    print("contact sheet:", sheet)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()