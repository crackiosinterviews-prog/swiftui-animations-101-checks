#!/usr/bin/env python3
"""Extract per-frame motion timestamps + sample PNGs for human/agent frame review."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path


def run(cmd: list[str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, capture_output=True, text=True, check=True)


def main() -> None:
    clip = Path(sys.argv[1])
    out_dir = Path(sys.argv[2]) if len(sys.argv) > 2 else clip.parent / f"{clip.stem}_frames"
    out_dir.mkdir(parents=True, exist_ok=True)
    probe = json.loads(
        run(
            [
                "ffprobe",
                "-v",
                "error",
                "-select_streams",
                "v:0",
                "-show_entries",
                "stream=avg_frame_rate,nb_frames:format=duration",
                "-of",
                "json",
                str(clip),
            ]
        ).stdout
    )
    duration = float(probe["format"]["duration"])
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
    moving = [i for i, s in enumerate(scores) if s > 0.02]
    report = {
        "clip": str(clip),
        "duration_sec": duration,
        "frame_count": len(scores),
        "moving_frames": len(moving),
        "first_motion_sec": moving[0] / 60.0 if moving else None,
        "last_motion_sec": moving[-1] / 60.0 if moving else None,
    }
    # Save ~1 fps samples across the clip for visual review.
    run(
        [
            "ffmpeg",
            "-v",
            "error",
            "-y",
            "-i",
            str(clip),
            "-vf",
            "fps=1,scale=540:-2",
            str(out_dir / "sec_%03d.png"),
        ]
    )
    # Burst around first motion (±1s) at 10 fps for touch/card checks.
    if moving:
        t0 = max(0, moving[0] / 60.0 - 0.5)
        run(
            [
                "ffmpeg",
                "-v",
                "error",
                "-y",
                "-ss",
                f"{t0}",
                "-i",
                str(clip),
                "-t",
                "3",
                "-vf",
                "fps=10,scale=540:-2",
                str(out_dir / "motion_%03d.png"),
            ]
        )
    (out_dir / "report.json").write_text(json.dumps(report, indent=2))
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()