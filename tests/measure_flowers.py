#!/usr/bin/env python3
"""v0.6.0 Phase 2: flower-pixel measurement for meadow screenshots.
Same method as the v0.5.0 finish pass: HUD-free central 3D crop, count
flower-coloured pixels (pink / purple / yellow / bright white) as a
share of the crop. Usage: measure_flowers.py <png> [png ...]
The crop excludes the HUD: top 120 px, right 340 px (minimap + quality
panel), bottom 100 px, left 60 px — then the central 960x540 region.
"""
import sys
from PIL import Image


def flower_pixels(path):
    img = Image.open(path).convert("RGB")
    w, h = img.size
    # central 3D area, HUD-free
    x0, y0 = 60, 120
    x1, y1 = w - 340, h - 100
    crop = img.crop((x0, y0, x1, y1))
    px = crop.load()
    cw, ch = crop.size
    counts = {"pink": 0, "purple": 0, "yellow": 0, "white": 0}
    total = cw * ch
    for y in range(0, ch, 2):
        for x in range(0, cw, 2):
            r, g, b = px[x, y]
            if r > 150 and g < 150 and b > 110 and r > g + 40 and b > g + 20:
                counts["pink"] += 1
            elif 90 <= r <= 190 and g < 120 and b > 130 and b > r + 10:
                counts["purple"] += 1
            elif r > 180 and g > 140 and b < 130 and r > b + 60 and g > b + 40:
                counts["yellow"] += 1
            elif r > 205 and g > 200 and b > 185 and abs(r - g) < 25 and abs(g - b) < 30:
                counts["white"] += 1
    # sampled every 2nd pixel in both axes -> x4
    for k in counts:
        counts[k] *= 4
    flower = sum(counts.values())
    return total, counts, 100.0 * flower / total


if __name__ == "__main__":
    for path in sys.argv[1:]:
        total, counts, pct = flower_pixels(path)
        print(f"{path}: crop={total}px pink={counts['pink']} purple={counts['purple']} "
              f"yellow={counts['yellow']} white={counts['white']} FLOWER={pct:.2f}%")
