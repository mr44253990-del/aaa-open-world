#!/usr/bin/env python3
"""v1.0.0 Update 2 Part A — restore Update 1's VRAM texture import (mode=2)
on the RE-EXTRACTED loose textures.
After the fresh-cache reimport, Godot re-extracted the 517 GLB textures as
loose files with fresh .import files at compress/mode=0 (lossless). Update 1
had set mode=2 (VRAM Compressed: ETC2/ASTC on Android, S3TC/BPTC desktop)
on the same set; without this step the Android export would pack bigger
.ctex files and use more VRAM. This re-applies mode=2 to exactly the
re-extracted set (loose images next to GLBs under assets/sketchfab|npcs|cars).
Deliberately NOT touched: terrain/textures/* (+med/low), assets/ui/*,
map_topdown.png, foam_mask.png, canopy_leaf.png, references/, demo/.
Logs to tests/u2a_vram_restore.log."""
import re
from pathlib import Path

ROOT = Path.home() / "workspace" / "aaa-open-world"
LOG = ROOT / "tests" / "u2a_vram_restore.log"
DIRS = [ROOT / "assets" / "sketchfab", ROOT / "assets" / "npcs", ROOT / "assets" / "cars"]

changed, already, skipped = [], [], []
for d in DIRS:
    for imp in sorted(d.glob("*.import")):
        src = imp.with_suffix("").name  # strip .import -> image filename
        # only texture imports (skip .glb.import scene files)
        txt = imp.read_text(errors="ignore")
        if 'importer="texture"' not in txt:
            skipped.append(str(imp.relative_to(ROOT)))
            continue
        if "compress/mode=2" in txt:
            already.append(str(imp.relative_to(ROOT)))
            continue
        if "compress/mode=0" not in txt:
            skipped.append(str(imp.relative_to(ROOT)) + " (mode!=0)")
            continue
        new = txt.replace("compress/mode=0", "compress/mode=2", 1)
        imp.write_text(new)
        changed.append(str(imp.relative_to(ROOT)))
out = [f"VRAM restore: changed={len(changed)} already_mode2={len(already)} skipped={len(skipped)}"]
out += [f"MODE2 {c}" for c in changed]
out += [f"SKIP {s}" for s in skipped]
open(LOG, "w").write("\n".join(out) + "\n")
print(out[0])
print("log:", LOG)
