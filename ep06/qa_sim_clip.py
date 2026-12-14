#!/usr/bin/env python3
"""Motion / tap QA gate for one normalized simulator clip (run before a clip goes into any edit).

Fails (exit 1) when:
  - the file does not fully decode, or is not 60 fps CFR,
  - there is no real motion (the card never moved: a dead tap),
  - a frozen run longer than 2.5 s appears between the first and last motion.
Prints the per-second motion profile to match against SIM_SHOTLIST.md, and writes a contact
sheet (every 0.5 s) to look at frame by frame. Passing this gate does not replace looking.
"""
import json, subprocess, sys
from pathlib import Path

clip = Path(sys.argv[1])
def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)

probe = json.loads(run(["ffprobe", "-v", "error", "-select_streams", "v:0",
    "-show_entries", "stream=avg_frame_rate,width,height:format=duration", "-of", "json", str(clip)]).stdout)
fps = probe["streams"][0]["avg_frame_rate"]
ok = True
if fps != "60/1":
    print("FAIL fps", fps); ok = False
dec = run(["ffmpeg", "-v", "error", "-i", str(clip), "-f", "null", "-"])
if dec.stderr.strip():
    print("FAIL decode:", dec.stderr.strip()[:400]); ok = False

# Per-frame mean absolute luma difference vs the previous frame (0-255 scale).
sig = run(["ffmpeg", "-v", "error", "-i", str(clip), "-vf",
           "format=gray,scale=540:-2,tblend=all_mode=difference,signalstats,metadata=print:key=lavfi.signalstats.YAVG:file=-",
           "-f", "null", "-"]).stdout
scores = [float(l.split("=")[1]) for l in sig.splitlines() if "YAVG" in l]
moving = [s > 0.02 for s in scores]
print(f"frames {len(scores)}, moving {sum(moving)}")
if sum(moving) < 20:
    print("FAIL no motion (dead tap?)"); ok = False
if any(moving):
    a = moving.index(True); b = len(moving) - 1 - moving[::-1].index(True)
    cur = best = 0
    for m in moving[a:b + 1]:
        cur = 0 if m else cur + 1
        best = max(best, cur)
    print(f"motion span {a/60:.2f}s..{b/60:.2f}s, longest still run inside it {best/60:.2f}s")
    if best > 150:
        print("FAIL long frozen run inside the action"); ok = False
per_sec = {}
for i, m in enumerate(moving):
    per_sec[i // 60] = per_sec.get(i // 60, 0) + int(m)
print("moving frames per second:", per_sec)
sheet = clip.parent / (clip.stem + ".contact.png")
run(["ffmpeg", "-v", "error", "-y", "-i", str(clip), "-vf", "fps=2,scale=270:-2,tile=6x4", "-frames:v", "1", str(sheet)])
print("contact sheet:", sheet)
sys.exit(0 if ok else 1)
