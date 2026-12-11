#!/usr/bin/env python3
"""v0.8.0/v0.9.0 Update 1 side-by-sides: reference (left) vs game (right).
Builds 8 compares: 4 BEAUTY (no HUD) + 4 NORMAL (HUD live).
Usage: python3 make_compares_v080.py
Game sources are the v080 shots; CHOICE picks the winning candidate
per scene (a/b) after the runner's shots are viewed."""
from PIL import Image, ImageDraw

REF = {
    "town": "references/media-generation-realistic-aerial-town-0-72ecaadc-3da9-4b95-b988-59e79f5e2d0b.webp",
    "meadow": "references/media-generation-realistic-meadow-flowers-0-bffa59e8-711e-4d4f-a766-9f1f6ad78538.webp",
    "peak": "references/media-generation-realistic-mountain-peak-0-c287fcf1-72b6-49e9-ac45-50f0236f6461.webp",
    "jungle": "references/media-generation-realistic-jungle-village-0-da6c1a3e-e1af-4427-99fb-066a3f4e282c.webp",
}
# Filled in after viewing the v080 candidate shots.
CHOICE = {
    "town": "v080_town_b_beauty.png",   # set after viewing a/b
    "meadow": "v080_meadow_b_beauty.png",   # viewed: b beats a (orange tree only a corner accent, more flowers)
    "peak": "v080_peak_e_beauty.png",   # viewed: e is the first real vista (valley + grounded cluster + snowy peaks); a/b/c/d all blocked/inside rocks
    "jungle": "v080_jungle_d_beauty.png",   # viewed: d beats c (path leads into village, huts+stalls+river); a inside trunk, b inside hut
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


# PASS 2 (2026-12-10): all 4 scenes — winners picked after viewing
# every candidate (town_b, meadow_b, peak_e, jungle_d).
for key in ["town", "meadow", "peak", "jungle"]:
    beauty = "screenshots/" + CHOICE[key]
    normal = beauty.replace("_beauty.png", ".png")
    build(key, beauty, "GAME: %s (v0.9.0 U1 beauty)" % key, "screenshots/compare_%s_v080.png" % key)
    import os
    if os.path.exists(normal):
        build(key, normal, "GAME: %s (v0.9.0 U1 HUD)" % key, "screenshots/compare_%s_v080_hud.png" % key)
    else:
        print("SKIP (no normal shot yet):", normal)
print("DONE")
