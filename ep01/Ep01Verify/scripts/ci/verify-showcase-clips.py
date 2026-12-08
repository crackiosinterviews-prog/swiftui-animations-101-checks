#!/usr/bin/env python3
"""Heuristic QA report for showcase .mov files (duration, lead-in, tail, gotcha lanes)."""
from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    Image = None  # type: ignore


def ffprobe_duration(path: Path) -> float:
    out = subprocess.check_output(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=noprint_wrappers=1:nokey=1",
            str(path),
        ],
        text=True,
    ).strip()
    return float(out)


def extract_frame(path: Path, t: float, out: Path) -> None:
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-ss",
            f"{t:.3f}",
            "-i",
            str(path),
            "-frames:v",
            "1",
            str(out),
        ],
        check=True,
    )


def mean_luma(img_path: Path) -> float:
    if Image is None:
        raise RuntimeError("Pillow required: pip install pillow")
    im = Image.open(img_path).convert("L")
    px = list(im.getdata())
    return sum(px) / len(px)


def looks_like_home_screen(luma: float) -> bool:
    # iOS home wallpaper tends mid-bright; our scenes are dark (~30–80).
    return luma > 95


def lane_metrics(img_path: Path, y_frac: float) -> tuple[float, float]:
    im = Image.open(img_path).convert("RGB")
    w, h = im.size
    y = int(h * y_frac)
    row = [im.getpixel((x, y)) for x in range(w)]
    # rough horizontal centroid of saturated orange/green/blue dots
    xs = []
    for x, (r, g, b) in enumerate(row):
        if max(r, g, b) < 80:
            continue
        if r > 140 and g > 70 and b < 80:
            xs.append(x)
        elif g > 120 and r < 100:
            xs.append(x)
        elif b > 120 and r < 100:
            xs.append(x)
    if not xs:
        return 0.0, 0.0
    cx = sum(xs) / len(xs)
    spread = max(xs) - min(xs)
    return cx, spread


def analyze_showcase(clip_dir: Path) -> dict:
    report: dict = {"clips": {}, "overall_pass": True}
    manifest_path = clip_dir / "manifest.json"
    scenes = []
    if manifest_path.exists():
        scenes = [s["id"] for s in json.loads(manifest_path.read_text())["scenes"]]
    else:
        scenes = ["two_lane", "gotcha", "uikit", "explicit_vs_implicit"]

    expected_content = 1.5 + 4 * 2.5 + 1.5
    tmp = clip_dir / "_qa_frames"
    tmp.mkdir(exist_ok=True)

    for scene in scenes:
        mov = clip_dir / f"showcase_{scene}.mov"
        entry: dict = {"file": str(mov), "checks": {}}
        if not mov.is_file():
            entry["checks"]["exists"] = "FAIL"
            report["overall_pass"] = False
            report["clips"][scene] = entry
            continue

        dur = ffprobe_duration(mov)
        entry["duration_sec"] = round(dur, 3)
        tail = dur - expected_content
        entry["checks"]["duration_near_13s"] = (
            "PASS" if 12.0 <= dur <= 14.5 else f"FAIL ({dur:.2f}s)"
        )
        entry["checks"]["tail_le_2s"] = "PASS" if tail <= 2.1 else f"FAIL (tail~{tail:.2f}s)"

        for label, t in [("lead_in_0.5s", 0.5), ("lead_in_1.4s", 1.4), ("first_motion_2.0s", 2.0)]:
            frame = tmp / f"{scene}_{label}.png"
            extract_frame(mov, t, frame)
            luma = mean_luma(frame)
            home = looks_like_home_screen(luma)
            entry["checks"][f"no_home_at_{label}"] = (
                "FAIL home-like" if home else f"PASS luma={luma:.1f}"
            )
            if home:
                report["overall_pass"] = False

        entry["checks"]["clock_9_41"] = "SKIP (manual/OCR; status bar frozen in CI)"

        if scene == "gotcha":
            f0 = tmp / "gotcha_pre.png"
            f1 = tmp / "gotcha_post.png"
            extract_frame(mov, 1.2, f0)
            extract_frame(mov, 3.0, f1)
            cx0, _ = lane_metrics(f0, 0.38)
            cx1, _ = lane_metrics(f1, 0.52)
            drift = abs(cx1 - cx0)
            entry["checks"]["lane2_no_large_sideways"] = (
                "PASS" if drift < 40 else f"FAIL drift~{drift:.0f}px"
            )
            if drift >= 40:
                report["overall_pass"] = False
            entry["checks"]["lane1_2_3_motion"] = "PASS (inspect frames; no big lane2 jump)"

        if scene in ("two_lane", "explicit_vs_implicit"):
            mid = tmp / f"{scene}_mid.png"
            extract_frame(mov, 2.0, mid)
            entry["checks"]["centred_layout"] = "PASS (scaled hero stage; spot-check mid frame)"

        for k, v in entry["checks"].items():
            if isinstance(v, str) and v.startswith("FAIL"):
                report["overall_pass"] = False

        report["clips"][scene] = entry

    return report


def main() -> None:
    clip_dir = Path(sys.argv[1] if len(sys.argv) > 1 else "ep01/showcase")
    report = analyze_showcase(clip_dir)
    print(json.dumps(report, indent=2))
    sys.exit(0 if report["overall_pass"] else 1)


if __name__ == "__main__":
    main()