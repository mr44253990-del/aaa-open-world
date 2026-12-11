#!/usr/bin/env python3
"""v1.0.0 Update 3 Worker 1 — regenerate the med/low terrain texture
variants from the new 512 px base PNGs.

The terrain regen writes native 512 px base PNGs (was: 256 px, later
upscaled to 512 by hand). The med/ (256) and low/ (128) Lanczos
downsamples on disk were made from the OLD bases, so they still carry
the rock strata bands and the snow blue-tint patches — and Med (the
default quality) reads the med/ variants, so the striped wall would
survive at Med if these were not regenerated.
Regenerates med/ + low/ for all 8 terrain textures (albedo + normal)
from terrain/textures/*.png. Normals are unchanged by the albedo
fix, but they are regenerated too so every variant matches its base.
Usage: python3 tests/regen_tex_variants.py (from ~/workspace/aaa-open-world)
"""
from pathlib import Path
from PIL import Image

ROOT = Path.home() / "workspace" / "aaa-open-world" / "terrain" / "textures"
NAMES = ["asphalt", "dirt", "drygrass", "grass", "jungle", "rock", "sand", "snow"]

for name in NAMES:
    for suffix in ["", "_n"]:
        src = ROOT / f"{name}{suffix}.png"
        if not src.exists():
            print("MISSING", src)
            continue
        im = Image.open(src).convert("RGBA")
        assert im.size == (512, 512), f"{src} is {im.size}, expected 512x512"
        for sub, edge in (("med", 256), ("low", 128)):
            dst = ROOT / sub / f"{name}{suffix}.png"
            im.resize((edge, edge), Image.LANCZOS).save(dst)
            print("wrote", dst, im.size, "->", (edge, edge))
print("done")
