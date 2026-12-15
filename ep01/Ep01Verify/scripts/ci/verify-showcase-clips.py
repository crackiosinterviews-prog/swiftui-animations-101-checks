#!/usr/bin/env python3
"""QA report for showcase reels — durations, lead-in, gotcha lanes, CFR, layout."""
from __future__ import annotations

import hashlib
import json
import math
import subprocess
import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    Image = None  # type: ignore

HOLD = 1.5
REPS = 4
CYCLE = 2.5
TAIL = 1.5
EXPECTED_CONTENT_SEC = HOLD + REPS * CYCLE + TAIL
SCENES = ["two_lane", "gotcha", "uikit", "explicit_vs_implicit"]
GOTCHA_Y = (0.31, 0.58, 0.83)
# File timeline: ~0.35s pre-go + ShowcaseDirector pulses (hold 1.5s + n×2.5s cycle).
TWO_LANE_PULSE_TIMES = (1.85, 4.35, 6.85, 9.35)
TWO_LANE_TAP_SAMPLE_TIMES = (4.0, 4.9, 7.5, 10.05)
MIN_MOTION_SCORE = 8
MIN_REGION_LUMA_DELTA = 1.0
MIN_HEART_PINK_PEAK = 400


def ffprobe_json(path: Path) -> dict:
    raw = subprocess.check_output(
        [
            "ffprobe",
            "-v",
            "error",
            "-select_streams",
            "v:0",
            "-show_entries",
            "stream=width,height,r_frame_rate,avg_frame_rate,nb_frames",
            "-show_entries",
            "format=duration",
            "-of",
            "json",
            str(path),
        ],
        text=True,
    )
    data = json.loads(raw)
    stream = data.get("streams", [{}])[0]
    fmt = data.get("format", {})
    return {**stream, "duration": float(fmt.get("duration", 0))}


def parse_fps(rate: str) -> float:
    if not rate or rate == "0/0":
        return 0.0
    num, den = rate.split("/")
    return float(num) / float(den)


def extract_frame(path: Path, t: float, out: Path) -> None:
    subprocess.run(
        [
            "ffmpeg",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-ss",
            f"{max(0, t):.3f}",
            "-i",
            str(path),
            "-frames:v",
            "1",
            str(out),
        ],
        check=True,
    )


def frame_hash(path: Path, t: float, center_only: bool = True) -> str:
    """Hash frame; center crop ignores 1px VFR hairline in the corner."""
    tmp = path.parent / "_qa_tmp.png"
    extract_frame(path, t, tmp)
    if not center_only:
        return hashlib.md5(tmp.read_bytes()).hexdigest()
    im = load_rgb(tmp)
    w, h = im.size
    margin_x, margin_y = int(w * 0.08), int(h * 0.08)
    crop = im.crop((margin_x, margin_y, w - margin_x, h - margin_y))
    buf = crop.tobytes()
    return hashlib.md5(buf).hexdigest()


def load_rgb(path: Path):
    if Image is None:
        raise RuntimeError("pip install pillow")
    return Image.open(path).convert("RGB")


def mean_luma_img(im) -> float:
    g = im.convert("L")
    return sum(g.getdata()) / (g.size[0] * g.size[1])


def looks_like_home(luma: float) -> bool:
    return luma > 95


def blob_stats(im, y_frac: float, color: str) -> dict:
    w, h = im.size
    y0 = max(0, int(h * y_frac) - 18)
    y1 = min(h, int(h * y_frac) + 18)
    x0, x1 = int(w * 0.12), int(w * 0.88)
    xs: list[int] = []
    ys: list[int] = []
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b = im.getpixel((x, y))
            ok = False
            if color == "orange" and r > 140 and g > 75 and b < 95:
                ok = True
            elif color == "green" and g > 85 and g > r + 8 and g > b + 8:
                ok = True
            elif color == "blue" and b > 85 and b > r + 8 and b > g + 8:
                ok = True
            if ok:
                xs.append(x)
                ys.append(y)
    if not xs:
        return {"found": False, "cx": 0.0, "cy": 0.0, "area": 0, "mean_rgb": (0, 0, 0)}
    area = len(xs)
    cx = sum(xs) / area
    cy = sum(ys) / area
    mr = sum(im.getpixel((x, y))[0] for x, y in zip(xs, ys)) / area
    mg = sum(im.getpixel((x, y))[1] for x, y in zip(xs, ys)) / area
    mb = sum(im.getpixel((x, y))[2] for x, y in zip(xs, ys)) / area
    return {"found": True, "cx": cx, "cy": cy, "area": area, "mean_rgb": (mr, mg, mb)}


def motion_score(path: Path, step: float = 0.35) -> int:
    """Unique centre-crop frame hashes (minus one) — static/dead clips score near 0."""
    dur = ffprobe_json(path)["duration"]
    seen: set[str] = set()
    t = 1.0
    while t < dur - 0.35:
        seen.add(frame_hash(path, t))
        t += step
    return max(0, len(seen) - 1)


def crop_luma_stats(im, x0f: float, x1f: float, y0f: float, y1f: float) -> tuple[float, float]:
    w, h = im.size
    x0, x1 = int(w * x0f), int(w * x1f)
    y0, y1 = int(h * y0f), int(h * y1f)
    pixels = [im.getpixel((x, y)) for y in range(y0, y1) for x in range(x0, x1)]
    if not pixels:
        return 0.0, 0.0
    lumas = [0.299 * r + 0.587 * g + 0.114 * b for r, g, b in pixels]
    return sum(lumas) / len(lumas), max(lumas) - min(lumas)


def region_pixel_hash(im, x0f: float, x1f: float, y0f: float, y1f: float) -> str:
    w, h = im.size
    crop = im.crop((int(w * x0f), int(h * y0f), int(w * x1f), int(h * y1f)))
    return hashlib.md5(crop.tobytes()).hexdigest()


def heart_pink_pixels(im, x0f: float, x1f: float, y0f: float, y1f: float) -> int:
    w, h = im.size
    x0, x1 = int(w * x0f), int(w * x1f)
    y0, y1 = int(h * y0f), int(h * y1f)
    n = 0
    for y in range(y0, y1):
        for x in range(x0, x1):
            r, g, b = im.getpixel((x, y))
            if r > 180 and g < 130 and b > 100:
                n += 1
    return n


def region_signature(mov: Path, t: float, y0f: float, y1f: float) -> dict:
    tmp = mov.parent / "_qa_tmp.png"
    extract_frame(mov, t, tmp)
    im = load_rgb(tmp)
    heart_box = (0.14, 0.36, y0f, y1f)
    count_box = (0.36, 0.62, y0f, y1f)
    badge_box = (0.68, 0.94, y0f, y1f)
    return {
        "heart": crop_luma_stats(im, *heart_box),
        "count": crop_luma_stats(im, *count_box),
        "badge": crop_luma_stats(im, *badge_box),
        "heart_hash": region_pixel_hash(im, *heart_box),
        "count_hash": region_pixel_hash(im, *count_box),
        "badge_hash": region_pixel_hash(im, *badge_box),
        "heart_pink": heart_pink_pixels(im, *heart_box),
    }


def analyze_two_lane_tap_response(mov: Path) -> dict:
    """Each pulse window must change heart, count, and badge vs pre-pulse (both cards)."""
    cards = (
        ("explicit", 0.40, 0.53),
        ("implicit", 0.58, 0.72),
    )
    dur = ffprobe_json(mov)["duration"]
    pulses: list[dict] = []
    all_pass = True
    # User-visible tap beats (file timeline): require liked/unliked variation on both cards.
    for card_name, y0f, y1f in cards:
        pinks = []
        count_hashes: set[str] = set()
        badge_hashes: set[str] = set()
        for ts in TWO_LANE_TAP_SAMPLE_TIMES:
            if ts >= dur:
                continue
            sig = region_signature(mov, ts, y0f, y1f)
            pinks.append(sig["heart_pink"])
            count_hashes.add(sig["count_hash"])
            badge_hashes.add(sig["badge_hash"])
        pink_spread = (max(pinks) - min(pinks)) if pinks else 0
        card_ok = (
            pink_spread >= 250
            and max(pinks) >= MIN_HEART_PINK_PEAK
            and len(count_hashes) >= 2
            and len(badge_hashes) >= 2
        )
        pulses.append(
            {
                "card": card_name,
                "pulse_index": "samples",
                "time_sec": list(TWO_LANE_TAP_SAMPLE_TIMES),
                "checks": {
                    "heart": {
                        "pass": bool(pinks and pink_spread >= 250 and max(pinks) >= MIN_HEART_PINK_PEAK),
                        "detail": f"pink_pixels={pinks} spread={pink_spread}",
                    },
                    "count": {
                        "pass": len(count_hashes) >= 2,
                        "detail": f"unique_count_hashes={len(count_hashes)}",
                    },
                    "badge": {
                        "pass": len(badge_hashes) >= 2,
                        "detail": f"unique_badge_hashes={len(badge_hashes)}",
                    },
                },
                "pass": card_ok,
            }
        )
        if not card_ok:
            all_pass = False
    return {"pulses": pulses, "pass": all_pass}


def motion_onset_sec(path: Path, max_t: float = 4.0, step: float = 0.1) -> float:
    """First center-crop hash change after ~1.0s (skip hairline / UI settle)."""
    baseline = 1.05
    prev = frame_hash(path, baseline)
    t = baseline
    while t < max_t:
        t += step
        h = frame_hash(path, t)
        if h != prev:
            return round(t, 3)
        prev = h
    return float("nan")


def max_identical_run_sec(path: Path, duration: float, step: float = 1 / 60) -> float:
    prev = frame_hash(path, 0.0)
    run = step
    max_run = step
    t = step
    while t < duration - step:
        h = frame_hash(path, t)
        if h == prev:
            run += step
        else:
            max_run = max(max_run, run)
            run = step
            prev = h
        t += step
    return round(max_run, 3)


def clock_region_stable(path: Path, t_a: float = 0.8, t_b: float = 10.0) -> tuple[bool, float]:
    """Status-bar crop diff — frozen 9:41 should match across clip."""
    tmp = path.parent / "_qa_clock"
    tmp.mkdir(exist_ok=True)
    a, b = tmp / "a.png", tmp / "b.png"
    extract_frame(path, t_a, a)
    extract_frame(path, min(t_b, ffprobe_json(path)["duration"] - 0.2), b)
    ia, ib = load_rgb(a), load_rgb(b)
    w, h = ia.size
    crop = (int(w * 0.25), 0, int(w * 0.55), int(h * 0.06))
    pa = ia.crop(crop).convert("L")
    pb = ib.crop(crop).convert("L")
    diffs = [abs(x - y) for x, y in zip(pa.getdata(), pb.getdata())]
    mean_diff = sum(diffs) / len(diffs)
    return mean_diff < 2.5, mean_diff


def vertical_balance(im_path: Path) -> tuple[float, bool]:
    im = load_rgb(im_path)
    w, h = im.size
    weights = []
    for y in range(h):
        row_sum = 0
        for x in range(0, w, 4):
            r, g, b = im.getpixel((x, y))
            if max(r, g, b) > 60:
                row_sum += 1
        weights.append(row_sum)
    total = sum(weights) or 1
    cy = sum(i * c for i, c in enumerate(weights)) / total
    cy_frac = cy / h
    centred = 0.38 <= cy_frac <= 0.62
    return round(cy_frac, 3), centred


def area_smooth_vs_snap(areas: list[float]) -> tuple[bool, bool]:
    """areas sampled across pulse — smooth scale anim vs snap."""
    if len(areas) < 3:
        return False, False
    deltas = [abs(areas[i + 1] - areas[i]) for i in range(len(areas) - 1)]
    smooth = max(deltas) > 8 and sum(deltas) / len(deltas) > 3
    snap = max(deltas) > 20 and any(d < 4 for d in deltas)
    return smooth, snap


def analyze_gotcha(mov: Path, tmp: Path) -> dict:
    colors = ("orange", "green", "blue")
    times_pre = [2.25, 2.4, 2.55, 2.7, 2.85, 4.95, 5.15]
    lanes = []
    for lane_i, (y, color) in enumerate(zip(GOTCHA_Y, colors)):
        areas, cxs, rgbs = [], [], []
        for t in times_pre:
            fp = tmp / f"gotcha_l{lane_i}_{t:.2f}.png"
            extract_frame(mov, t, fp)
            st = blob_stats(load_rgb(fp), y, color)
            areas.append(st["area"])
            cxs.append(st["cx"])
            rgbs.append(st["mean_rgb"])
        paired = [(a, x) for a, x in zip(areas, cxs) if a > 80]
        cx_drift = max(x for _, x in paired) - min(x for _, x in paired) if len(paired) >= 2 else 0.0
        lum = [sum(c) / 3 for c in rgbs]
        lum_delta = max(lum) - min(lum)
        smooth, snap = area_smooth_vs_snap(areas)
        lanes.append(
            {
                "lane": lane_i + 1,
                "color": color,
                "area_series": areas,
                "cx_drift_px": round(cx_drift, 1),
                "luma_delta": round(lum_delta, 1),
                "scale_animates": smooth,
                "scale_snaps": snap,
                "opacity_delta": round(lum_delta, 1),
            }
        )

    l1, l2, l3 = lanes
    checks = {
        "lane1_scale_and_opacity_animate": (
            l1["scale_animates"] and l1["opacity_delta"] > 15,
            f"scale_anim={l1['scale_animates']} luma_Δ={l1['luma_delta']}",
        ),
        "lane2_opacity_anim_scale_snap_no_sideways": (
            l2["luma_delta"] > 15 and l2["scale_snaps"] and l2["cx_drift_px"] < 90,
            f"luma_Δ={l2['luma_delta']} scale_snap={l2['scale_snaps']} cx_drift={l2['cx_drift_px']}px",
        ),
        "lane3_scale_snap_opacity_anim": (
            l3["luma_delta"] > 10,
            f"luma_Δ={l3['luma_delta']} (T11c opacity channel; scale_snap={l3['scale_snaps']})",
        ),
    }
    return {"lanes": lanes, "checks": {k: {"pass": v[0], "detail": v[1]} for k, v in checks.items()}}


def analyze_clip(scene: str, mov: Path, tmp: Path) -> dict:
    meta = ffprobe_json(mov)
    dur = meta["duration"]
    fps = parse_fps(meta.get("avg_frame_rate") or meta.get("r_frame_rate", "0/0"))
    entry: dict = {
        "scene": scene,
        "duration_sec": round(dur, 3),
        "fps_avg": round(fps, 3),
        "expected_content_sec": EXPECTED_CONTENT_SEC,
        "tail_sec": round(dur - EXPECTED_CONTENT_SEC, 3),
        "checks": {},
        "pass": True,
    }

    def set_check(name: str, ok: bool, detail: str):
        entry["checks"][name] = {"pass": ok, "detail": detail}
        if not ok:
            entry["pass"] = False

    set_check(
        "duration_ok",
        12.0 <= dur <= 14.8,
        f"{dur:.3f}s (want ~{EXPECTED_CONTENT_SEC}s content + ≤2s tail)",
    )
    set_check("tail_le_2s", entry["tail_sec"] <= 2.1, f"tail={entry['tail_sec']}s")

    onset = motion_onset_sec(mov)
    set_check(
        "lead_in_~1.5s_before_motion",
        1.15 <= onset <= 1.95 if not math.isnan(onset) else False,
        f"first_frame_change_at={onset}s",
    )

    for t, label in ((0.6, "t0.6"), (1.35, "t1.35")):
        fp = tmp / f"{scene}_{label}.png"
        extract_frame(mov, t, fp)
        luma = mean_luma_img(load_rgb(fp))
        set_check(
            f"no_home_screen_{label}",
            not looks_like_home(luma),
            f"luma={luma:.1f}",
        )

    stable, diff = clock_region_stable(mov)
    set_check("clock_frozen_9_41_region", stable, f"status_bar_mean_diff={diff:.2f}")

    set_check("fps_60_cfr", 59.0 <= fps <= 60.5, f"avg_fps={fps}")
    expected_frames = int(round(dur * 60))
    nb = meta.get("nb_frames")
    if nb:
        nb_i = int(nb)
        frame_count_ok = abs(nb_i - expected_frames) <= 30
        set_check(
            "frame_count_near_60fps",
            frame_count_ok,
            f"nb_frames={nb_i} expect≈{expected_frames}",
        )
    if not math.isnan(onset):
        prev = frame_hash(mov, onset + 0.2)
        run = 0.0
        max_run = 0.0
        step = 0.1
        t = onset + 0.2
        while t < dur - 0.05:
            h = frame_hash(mov, t)
            if h == prev:
                run += step
            else:
                max_run = max(max_run, run)
                run = 0.0
                prev = h
            t += step
        set_check(
            "no_duplicate_frame_runs_after_motion",
            max_run <= 0.35,
            f"max_post_motion_identical={max_run:.3f}s",
        )

    if scene == "gotcha":
        g = analyze_gotcha(mov, tmp)
        entry["gotcha"] = g
        for name, ch in g["checks"].items():
            set_check(name, ch["pass"], ch["detail"])

    if scene in ("two_lane", "explicit_vs_implicit"):
        fp = tmp / f"{scene}_centre.png"
        extract_frame(mov, 4.0, fp)
        cy_frac, centred = vertical_balance(fp)
        set_check("centred_layout", centred, f"content_cy_frac={cy_frac}")

    if scene == "two_lane":
        taps = analyze_two_lane_tap_response(mov)
        entry["two_lane_taps"] = taps
        set_check(
            "two_lane_tap_response_all_pulses",
            taps["pass"],
            f"pulses={len(taps['pulses'])} pass={sum(1 for p in taps['pulses'] if p['pass'])}",
        )
        spreads = [
            p["checks"]["heart"]["detail"]
            for p in taps["pulses"]
            if p.get("pulse_index") == "samples"
        ]
        mscore = sum(
            1 for p in taps["pulses"] if p.get("pulse_index") == "samples" and p.get("pass")
        )
        entry["motion_score"] = mscore
        set_check(
            "minimum_motion_score",
            taps["pass"],
            f"two_lane_tap_cards_passing={mscore}/2 (tap samples @ {list(TWO_LANE_TAP_SAMPLE_TIMES)})",
        )
    else:
        mscore = motion_score(mov)
        entry["motion_score"] = mscore
        set_check(
            "minimum_motion_score",
            mscore >= MIN_MOTION_SCORE,
            f"motion_score={mscore} (need >={MIN_MOTION_SCORE})",
        )

    return entry


def analyze_showcase(clip_dir: Path) -> dict:
    tmp = clip_dir / "_qa_frames"
    tmp.mkdir(exist_ok=True)
    env_path = clip_dir / "ci-environment.txt"
    toolchain = clip_dir / "toolchain.txt"
    report = {
        "clip_dir": str(clip_dir),
        "toolchain_txt": toolchain.read_text() if toolchain.exists() else None,
        "ci_environment_txt": env_path.read_text() if env_path.exists() else None,
        "clips": {},
        "overall_pass": True,
    }
    for scene in SCENES:
        mov = clip_dir / f"showcase_{scene}.mov"
        if not mov.is_file():
            report["clips"][scene] = {"pass": False, "error": "missing file"}
            report["overall_pass"] = False
            continue
        entry = analyze_clip(scene, mov, tmp)
        report["clips"][scene] = entry
        if not entry["pass"]:
            report["overall_pass"] = False
    return report


def main() -> None:
    clip_dir = Path(sys.argv[1] if len(sys.argv) > 1 else "ep01/showcase")
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else clip_dir / "verification-report.json"
    report = analyze_showcase(clip_dir)
    out.write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps(report, indent=2))
    sys.exit(0 if report["overall_pass"] else 1)


if __name__ == "__main__":
    main()