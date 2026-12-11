#!/usr/bin/env python3
"""Build the Rakib Open World Android launcher icon from the game's
own generated art (assets/ui/backdrop_town.png, the town vista).

Outputs (assets/ui/icons/):
  icon_192.png  icon_144.png  icon_96.png  icon_72.png  icon_48.png
  adaptive_fg_432.png  adaptive_bg_432.png
Plus icon_1024.png master (not referenced by the export preset).

Design: square-cropped town vista, slightly deepened colours,
vignette for legibility, thin gold ring, centred gold diamond
emblem with a bold "R". The adaptive foreground keeps all artwork
inside the centre 66% safe zone; the background is a dark blue
gradient with a soft gold glow behind the emblem.
"""
import os
from PIL import Image, ImageDraw, ImageFont, ImageEnhance, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "ui", "backdrop_town.png")
OUT = os.path.join(ROOT, "assets", "ui", "icons")
os.makedirs(OUT, exist_ok=True)

GOLD = (255, 210, 77, 255)
GOLD_DARK = (200, 150, 30, 255)
FONT_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"


def vista(size):
    """Town vista, square, colour-deepened, vignetted."""
    im = Image.open(SRC).convert("RGBA")
    w, h = im.size
    side = min(w, h)
    im = im.crop(((w - side) // 2, (h - side) // 2,
                  (w + side) // 2, (h + side) // 2))
    im = im.resize((size, size), Image.LANCZOS)
    im = ImageEnhance.Color(im).enhance(1.15)
    im = ImageEnhance.Contrast(im).enhance(1.08)
    im = ImageEnhance.Brightness(im).enhance(0.96)
    # Vignette: darken edges so the emblem + ring read at small sizes.
    vig = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(vig)
    d.ellipse([-size * 0.25, -size * 0.25, size * 1.25, size * 1.25], fill=255)
    vig = vig.filter(ImageFilter.GaussianBlur(size * 0.12))
    black = Image.new("RGBA", (size, size), (0, 0, 0, 110))
    im = Image.composite(im, Image.alpha_composite(im, black),
                         vig)
    return im


def gold_ring(draw, size, inset, width):
    draw.ellipse([inset, inset, size - inset, size - inset],
                 outline=GOLD, width=width)


def emblem(im, size):
    """Gold diamond + bold R, centred."""
    d = ImageDraw.Draw(im)
    c = size / 2.0
    r = size * 0.17
    d.polygon([(c, c - r), (c + r, c), (c, c + r), (c - r, c)],
              outline=GOLD, width=max(3, size // 90))
    # soft dark disc behind the letter for legibility
    d.ellipse([c - r * 0.62, c - r * 0.62, c + r * 0.62, c + r * 0.62],
              fill=(4, 6, 10, 200))
    font = ImageFont.truetype(FONT_PATH, int(size * 0.17))
    d.text((c, c), "R", font=font, fill=GOLD, anchor="mm")


def master(size):
    im = vista(size)
    d = ImageDraw.Draw(im)
    gold_ring(d, size, max(4, size // 128), max(4, size // 64))
    emblem(im, size)
    return im


# ---- main icon master + densities -------------------------------
m1024 = master(1024)
m1024.save(os.path.join(OUT, "icon_1024.png"))
for px in (192, 144, 96, 72, 48):
    m1024.resize((px, px), Image.LANCZOS).save(
        os.path.join(OUT, "icon_%d.png" % px))
    print("wrote icon_%d.png" % px)

# ---- adaptive background: dark blue gradient + gold glow --------
bg = Image.new("RGBA", (432, 432))
bd = ImageDraw.Draw(bg)
for y in range(432):
    t = y / 431.0
    bd.line([(0, y), (432, y)],
            fill=(int(6 + 14 * t), int(10 + 18 * t), int(18 + 26 * t), 255))
glow = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse([96, 96, 336, 336], fill=(255, 190, 60, 70))
glow = glow.filter(ImageFilter.GaussianBlur(40))
bg = Image.alpha_composite(bg, glow)
bg.save(os.path.join(OUT, "adaptive_bg_432.png"))
print("wrote adaptive_bg_432.png")

# ---- adaptive foreground: vista + ring + emblem, safe zone -------
# Full-bleed 432 canvas; artwork inside the centre ~66% (284 px)
# so launcher masks (circle/squircle) never crop the emblem.
fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
inner = vista(284)
fg.paste(inner, (74, 74), inner)
d = ImageDraw.Draw(fg)
gold_ring(d, 432, 78, 5)
emblem(fg, 432)
fg.save(os.path.join(OUT, "adaptive_fg_432.png"))
print("wrote adaptive_fg_432.png")
print("done:", sorted(os.listdir(OUT)))
