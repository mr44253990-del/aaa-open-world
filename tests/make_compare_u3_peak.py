#!/usr/bin/env python3
"""v1.0.0 Update 3 Worker 1 — peak compare: reference (left) vs the
fog-off U3 peak shot (right), same framing/camera as the v100_u1
peak compare (500,-2800, eye 25 m, yaw 0).
Usage: python3 tests/make_compare_u3_peak.py
"""
from PIL import Image, ImageDraw

REF = "references/media-generation-realistic-mountain-peak-0-c287fcf1-72b6-49e9-ac45-50f0236f6461.webp"
GAME = "screenshots/v100_u3_peak_fogoff.png"
OUT = "screenshots/compare_v100_u3_peak.png"
W, H = 1920, 600
BAR = 40


def fit(im, w, h):
    iw, ih = im.size
    s = max(w / iw, h / ih)
    im2 = im.resize((int(iw * s), int(ih * s)), Image.LANCZOS)
    x = (im2.width - w) // 2
    y = (im2.height - h) // 2
    return im2.crop((x, y, x + w, y + h))


ref = Image.open(REF).convert("RGB")
game = Image.open(GAME).convert("RGB")
half = W // 2
out = Image.new("RGB", (W, H), (10, 10, 10))
out.paste(fit(ref, half, H - BAR), (0, BAR))
out.paste(fit(game, half, H - BAR), (half, BAR))
d = ImageDraw.Draw(out)
d.text((8, 12), "REFERENCE: MOUNTAIN PEAK VISTA", fill=(255, 220, 0))
d.text((half + 8, 12), "GAME: PEAK (v1.0.0 U3, FOG OFF, MEDIUM)", fill=(255, 220, 0))
out.save(OUT)
print("wrote", OUT)
