#!/bin/bash
# v1.0.0 FINAL — final distribution zip (Worker 6).
# Extends tests/u2a_measure_zip.sh (Zip B): Zip B exclusions
# (regenerable loose GLB textures) + ALSO exclude demo/ + tests/ +
# references/ from the distribution zip. terrain/pbr/*.jpg are
# excluded ONLY because Worker 6 proved zero runtime references
# (grep over all .gd/.tscn/.tres found them only in the old
# tests/regen_textures_v070.gd build-time script, which is itself
# excluded here) AND the fresh-unzip run proved the game builds and
# plays without them (see TEST_REPORT.md, Worker 6 final section).
# Builds ~/workspace/aaa-open-world-project.zip (replacing the old
# 655 MB zip), then verifies with zipfile.testzip().
# Usage: bash tests/measure_final_zip.sh
#   (run AFTER the final E2E + probes, from ~/workspace/aaa-open-world)
set -e
cd ~/workspace
rm -f aaa-open-world-project.zip
echo "=== FINAL zip (Zip B exclusions + demo/ + tests/ + references/ + terrain/pbr/*.jpg) ==="
zip -9 -q -r aaa-open-world-project.zip aaa-open-world \
  -x "aaa-open-world/.godot/*" "aaa-open-world/exports/*" \
     "aaa-open-world/screenshots/*" "aaa-open-world/video/*" \
     "aaa-open-world/demo/*" "aaa-open-world/tests/*" \
     "aaa-open-world/references/*" \
     "aaa-open-world/assets/sketchfab/*.png" "aaa-open-world/assets/sketchfab/*.jpg" \
     "aaa-open-world/assets/npcs/*.png" "aaa-open-world/assets/npcs/*.jpg" \
     "aaa-open-world/assets/cars/*.png" "aaa-open-world/assets/cars/*.jpg" \
     "aaa-open-world/assets/sketchfab/*.png.import" "aaa-open-world/assets/sketchfab/*.jpg.import" \
     "aaa-open-world/assets/npcs/*.png.import" "aaa-open-world/assets/npcs/*.jpg.import" \
     "aaa-open-world/assets/cars/*.png.import" "aaa-open-world/assets/cars/*.jpg.import" \
     "aaa-open-world/terrain/pbr/*.jpg" "aaa-open-world/terrain/pbr/*.jpg.import"
stat -c "FINAL bytes=%s" aaa-open-world-project.zip
python3 - <<'EOF'
import zipfile
z = "aaa-open-world-project.zip"
with zipfile.ZipFile(z) as f:
    bad = f.testzip()
    names = f.namelist()
    print(z, "entries=", len(names), "testzip=", bad)
    # Distribution-completeness spot checks: nothing the game needs
    # at runtime may be missing from the zip.
    must = ["aaa-open-world/project.godot", "aaa-open-world/scenes/main.tscn",
            "aaa-open-world/scripts/world.gd", "aaa-open-world/terrain/assets.tres",
            "aaa-open-world/terrain/material.tres", "aaa-open-world/assets/cars/porsche.glb",
            "aaa-open-world/export_presets.cfg"]
    for m in must:
        print("  has", m, ":", m in names)
    banned = [n for n in names if n.startswith("aaa-open-world/tests/")
              or n.startswith("aaa-open-world/demo/")
              or n.startswith("aaa-open-world/references/")
              or n.startswith("aaa-open-world/screenshots/")
              or n.startswith("aaa-open-world/.godot/")
              or "/pbr/" in n]
    print("  banned entries present:", len(banned), banned[:5])
EOF
