#!/usr/bin/env python3
"""v0.9.0 Update 4 FINAL side-by-sides: reference (left) vs game (right).
Builds 4 beauty + 4 normal compares from the final E2E shots
(v090_final_*, Medium, 1920x1080).
Usage: python3 tests/make_compares_v090_final.py  (run from ~/workspace/aaa-open-world)
"""
from PIL import Image, ImageDraw
import os

REF = {
    "town": "references/media-generation-realistic-aerial-town-0-72ecaadc-3da9-4b95-b988-59e79f5e2d0b.webp",
    "meadow": "references/media-generation-realistic-meadow-flowers-0-bffa59e8-711e-4d4f-a766-9f1f6ad78538.webp",
    "peak": "references/media-generation-realistic-mountain-peak-0-c287fcf1-72b6-49e9-ac45-50f0236f6461.webp",
    "jungle": "references/media-generation-realistic-jungle-village-0-da6c1a3e-e1af-4427-99fb-066a3f4e282c.webp",
}
TITLES = {
    "town": "REFERENCE: aerial town",
    "meadow": "REFERENCE: wildflower meadow",
    "peak": "REFERENCE: mountain peak vista",
    "jungle": "REFERENCE: jungle village",
}

W, H = 1920, 600
BAR = 40


def fit(im, w, h):
    iw, ih = im.size
    s = max(w / iw, h / ih)
    im2 = im.resize((int(iw * s), int(ih * s)), Image.LANCZOS)
    x = (im2.width - w) // 2
    y = (im2.height - h) // 2
    return im2.crop((x, y, x + w, y + h))


def build(key, game_path, game_label, out_path):
    ref = Image.open(REF[key]).convert("RGB")
    game = Image.open(game_path).convert("RGB")
    half = W // 2
    out = Image.new("RGB", (W, H), (10, 10, 10))
    out.paste(fit(ref, half, H - BAR), (0, BAR))
    out.paste(fit(game, half, H - BAR), (half, BAR))
    d = ImageDraw.Draw(out)
    d.text((8, 12), TITLES[key].upper(), fill=(255, 220, 0))
    d.text((half + 8, 12), game_label.upper(), fill=(255, 220, 0))
    out.save(out_path)
    print("wrote", out_path)


for key in ["town", "meadow", "peak", "jungle"]:
    beauty = "screenshots/v090_final_%s_beauty.png" % key
    normal = "screenshots/v090_final_%s.png" % key
    if os.path.exists(beauty):
        build(key, beauty, "GAME: %s (v0.9.0 FINAL beauty, Medium)" % key,
              "screenshots/compare_v090_final_%s.png" % key)
    if os.path.exists(normal):
        build(key, normal, "GAME: %s (v0.9.0 FINAL normal, Medium)" % key,
              "screenshots/compare_v090_final_%s_normal.png" % key)
