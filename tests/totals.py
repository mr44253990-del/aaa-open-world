#!/usr/bin/env python3
"""v0.6.0 Phase 2: sum placed-instance counts x template tris from a
runner log, to report the High-quality tri budget per placement.
Usage: totals.py <e2e log> — prints per-file instances, tris, and totals.
Template tris are read from the log's own 'PROPS: <file> -> ... tris=N'
merge lines (first template only, which is what _place_multimesh and
_place_cluster instance). Multi-template files (house_pack_8,
houses_free, city_buildings, palm_trees, stone_pack) use the v0.4
probe values for template[0], noted in the output.
"""
import re
import sys

# template[0] tris for multi-template files (v0.4 probe_templates)
T0 = {
    "house_pack_8.glb": 5533,
    "houses_free.glb": 3356,
    "city_buildings.glb": 7150,
    "palm_trees.glb": 700,
    "simple_low_poly_village_buildings.glb": 12000,  # 3 groups, ~36k total
}

log = open(sys.argv[1]).read()
tris = {}
for m in re.finditer(r"PROPS: (\S+\.glb) -> (\d+) template\(s\), tris=(\d+)", log):
    f, n, t = m.group(1), int(m.group(2)), int(m.group(3))
    if n == 1:
        tris[f] = t
    else:
        tris[f] = T0.get(f, t // n)
# cluster lines: "PROPS: cluster <file> instances=N"
counts = {}
for m in re.finditer(r"PROPS: cluster (\S+\.glb) instances=(\d+)", log):
    counts[m.group(1)] = counts.get(m.group(1), 0) + int(m.group(2))
for m in re.finditer(r"PROPS: (\S+\.glb) instances=(\d+)", log):
    counts[m.group(1)] = counts.get(m.group(1), 0) + int(m.group(2))
for m in re.finditer(r"PROPS: mixed (\S+\.glb) instances=(\d+)", log):
    counts[m.group(1)] = counts.get(m.group(1), 0) + int(m.group(2))
for m in re.finditer(r"PROPS: street_lights instances=(\d+)", log):
    counts["street_lights.glb"] = counts.get("street_lights.glb", 0) + int(m.group(1))
total = 0
print(f"{'file':42s} {'inst':>6s} {'tris/inst':>9s} {'total':>10s}")
for f in sorted(counts):
    t = tris.get(f, 0)
    sub = counts[f] * t
    total += sub
    print(f"{f:42s} {counts[f]:6d} {t:9d} {sub:10d}")
print(f"{'TOTAL (multimesh placements only)':42s} {'':6s} {'':9s} {total:10d}")
# fixed prints
for m in re.finditer(r"PROPS: city blocks houses=(\d+) glb_houses=(\d+) street_trees=(\d+)", log):
    print(f"city blocks: procedural houses={m.group(1)} glb_houses={m.group(2)} "
          f"procedural street_trees={m.group(3)}")
for m in re.finditer(r"PROPS: city street GLB trees oak=(\d+) cypress=(\d+)", log):
    print(f"city street GLB trees: oak={m.group(1)} cypress={m.group(2)}")
for m in re.finditer(r"RUN: density check chunk\(4,5\) High verts=(\d+)  Low verts=(\d+)", log):
    print(f"density check chunk(4,5): High verts={m.group(1)} Low verts={m.group(2)}")
