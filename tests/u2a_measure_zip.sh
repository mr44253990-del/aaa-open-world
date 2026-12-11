#!/bin/bash
# v1.0.0 Update 2 Part A — measurement zips (built in ~/workspace, deleted after measuring).
# Zip A: SAME exclusions as the delivered zip (.godot/, exports/, screenshots/, video/).
# Zip B: same + exclude the regenerable loose extracted GLB textures
#        (assets/sketchfab|npcs|cars loose *_N.png/*.jpg + their .import files).
#        Those files are byte-regenerable by a fresh Godot import from the GLBs
#        (proven this round: the fresh reimport re-extracted all 517 of them
#        from the GLBs alone), so a distribution zip need not ship them.
# Usage: bash tests/u2a_measure_zip.sh
set -e
cd ~/workspace
rm -f u2a_measure_A.zip u2a_measure_B.zip
echo "=== Zip A (same exclusions as before) ==="
zip -9 -q -r u2a_measure_A.zip aaa-open-world \
  -x "aaa-open-world/.godot/*" "aaa-open-world/exports/*" \
     "aaa-open-world/screenshots/*" "aaa-open-world/video/*"
stat -c "A bytes=%s" u2a_measure_A.zip
echo "=== Zip B (also exclude regenerable loose GLB textures) ==="
zip -9 -q -r u2a_measure_B.zip aaa-open-world \
  -x "aaa-open-world/.godot/*" "aaa-open-world/exports/*" \
     "aaa-open-world/screenshots/*" "aaa-open-world/video/*" \
     "aaa-open-world/assets/sketchfab/*.png" "aaa-open-world/assets/sketchfab/*.jpg" \
     "aaa-open-world/assets/npcs/*.png" "aaa-open-world/assets/npcs/*.jpg" \
     "aaa-open-world/assets/cars/*.png" "aaa-open-world/assets/cars/*.jpg" \
     "aaa-open-world/assets/sketchfab/*.png.import" "aaa-open-world/assets/sketchfab/*.jpg.import" \
     "aaa-open-world/assets/npcs/*.png.import" "aaa-open-world/assets/npcs/*.jpg.import" \
     "aaa-open-world/assets/cars/*.png.import" "aaa-open-world/assets/cars/*.jpg.import"
stat -c "B bytes=%s" u2a_measure_B.zip
python3 - <<'EOF'
import zipfile
for z in ("u2a_measure_A.zip", "u2a_measure_B.zip"):
    with zipfile.ZipFile(z) as f:
        bad = f.testzip()
        names = f.namelist()
        print(z, "entries=", len(names), "testzip=", bad)
EOF
