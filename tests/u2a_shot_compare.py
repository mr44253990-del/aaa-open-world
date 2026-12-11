#!/usr/bin/env python3
"""v1.0.0 Update 2 Part A — screenshot compare: v100_u2a vs v100_u1 shots.
For each scene (town/meadow/peak/jungle) + home:
  - mean absolute per-pixel difference (0-255 scale) vs the v100_u1 shot
  - magenta-ish pixel count (missing-texture magenta) in the u2a shot
  - % of pixels that are pure black (possible render failure)
Writes tests/u2a_shot_compare.txt. The u2a shots are taken by the e2e run
(screenshots/compare_v100_u2a_*.png + v100_u2a_home.png)."""
import sys
from pathlib import Path
from PIL import Image
import math

ROOT = Path.home() / "workspace" / "aaa-open-world"
SHOTS = ROOT / "screenshots"
OUT = ROOT / "tests" / "u2a_shot_compare.txt"

pairs = [
    ("town", "compare_v100_u1_town.png", "compare_v100_u2a_town.png"),
    ("meadow", "compare_v100_u1_meadow.png", "compare_v100_u2a_meadow.png"),
    ("peak", "compare_v100_u1_peak.png", "compare_v100_u2a_peak.png"),
    ("jungle", "compare_v100_u1_jungle.png", "compare_v100_u2a_jungle.png"),
    ("home", "v100_u1_home.png", "v100_u2a_home.png"),
]

def magenta_count(im):
    px = im.load()
    w, h = im.size
    n = 0
    step = 2
    for y in range(0, h, step):
        for x in range(0, w, step):
            r, g, b = px[x, y][:3]
            if r > 200 and g < 80 and b > 200:
                n += 1
    total = (w // step) * (h // step)
    return n, total

def black_frac(im):
    px = im.load()
    w, h = im.size
    n = 0
    step = 4
    for y in range(0, h, step):
        for x in range(0, w, step):
            r, g, b = px[x, y][:3]
            if r < 8 and g < 8 and b < 8:
                n += 1
    return n / ((w // step) * (h // step))

lines = []
for name, old, new in pairs:
    po, pn = SHOTS / old, SHOTS / new
    if not po.exists():
        lines.append(f"{name}: MISSING baseline {old}")
        continue
    if not pn.exists():
        lines.append(f"{name}: MISSING new shot {new}")
        continue
    io = Image.open(po).convert("RGB")
    inn = Image.open(pn).convert("RGB")
    lines.append(f"{name}: baseline {io.size} new {inn.size}")
    if io.size != inn.size:
        lines.append(f"{name}: SIZE MISMATCH, no diff computed")
        continue
    # mean abs diff on downscaled 480x270 for speed
    a = io.resize((480, 270))
    b = inn.resize((480, 270))
    pa, pb = list(a.getdata()), list(b.getdata())
    mad = sum(abs(x[0]-y[0]) + abs(x[1]-y[1]) + abs(x[2]-y[2]) for x, y in zip(pa, pb)) / (len(pa) * 3)
    # fraction of pixels changed by >30
    changed = sum(1 for x, y in zip(pa, pb) if abs(x[0]-y[0]) + abs(x[1]-y[1]) + abs(x[2]-y[2]) > 90) / len(pa)
    mag, tot = magenta_count(inn)
    bf = black_frac(inn)
    lines.append(f"{name}: mean_abs_diff={mad:.2f} (0-255) changed_frac={changed:.3f} magenta_px={mag}/{tot} ({mag/tot*100:.3f}%) black_frac={bf:.4f}")

open(OUT, "w").write("\n".join(lines) + "\n")
print("\n".join(lines))
print("wrote", OUT)
