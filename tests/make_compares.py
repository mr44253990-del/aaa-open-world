#!/usr/bin/env python3
"""v0.5 side-by-sides: reference (left) vs game (right), 1920x600.
Usage: python3 make_compares.py [version-tag]"""
import sys
from PIL import Image, ImageDraw

VER = sys.argv[1] if len(sys.argv) > 1 else "v0.5.0"
REF = {
    "town": "references/media-generation-realistic-aerial-town-0-72ecaadc-3da9-4b95-b988-59e79f5e2d0b.webp",
    "meadow": "references/media-generation-realistic-meadow-flowers-0-bffa59e8-711e-4d4f-a766-9f1f6ad78538.webp",
    "peak": "references/media-generation-realistic-mountain-peak-0-c287fcf1-72b6-49e9-ac45-50f0236f6461.webp",
    "jungle": "references/media-generation-realistic-jungle-village-0-da6c1a3e-e1af-4427-99fb-066a3f4e282c.webp",
}
GAME = {
    "town": ("screenshots/topdown_city.png", "GAME: topdown city"),
    "meadow": ("screenshots/field_meadow.png", "GAME: field meadow"),
    "peak": ("screenshots/mission_peak.png", "GAME: mission peak"),
    "jungle": ("screenshots/jungle.png", "GAME: jungle village"),
}
TITLES = {
    "town": "REFERENCE: aerial town",
    "meadow": "REFERENCE: wildflower meadow",
    "peak": "REFERENCE: mountain peak vista",
    "jungle": "REFERENCE: jungle village",
}

W, H = 1920, 600
BAR = 40
for key in ["town", "meadow", "peak", "jungle"]:
    ref = Image.open(REF[key]).convert("RGB")
    game_path, game_label = GAME[key]
    game = Image.open(game_path).convert("RGB")
    half = W // 2
    # crop both to half x (H-BAR), centre-crop to aspect
    def fit(im, w, h):
        iw, ih = im.size
        s = max(w / iw, h / ih)
        im2 = im.resize((int(iw * s), int(ih * s)), Image.LANCZOS)
        x = (im2.width - w) // 2
        y = (im2.height - h) // 2
        return im2.crop((x, y, x + w, y + h))
    out = Image.new("RGB", (W, H), (10, 10, 10))
    out.paste(fit(ref, half, H - BAR), (0, BAR))
    out.paste(fit(game, half, H - BAR), (half, BAR))
    d = ImageDraw.Draw(out)
    d.text((8, 12), TITLES[key].upper(), fill=(255, 220, 0))
    d.text((half + 8, 12), f"{game_label.upper()} ({VER})", fill=(255, 220, 0))
    out.save(f"screenshots/compare_{key}.png")
    print("wrote screenshots/compare_%s.png" % key)
print("DONE")
