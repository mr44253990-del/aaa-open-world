#!/usr/bin/env python3
"""v1.0.0 Update 2 Part A — recompute loose duplicate textures vs GLB-embedded.
Writes tests/u2a_dup_list.txt (paths to delete, one per line) and prints a summary.
Read-only except for the output list file."""
import hashlib, json, struct, os, sys
from pathlib import Path

ROOT = Path.home() / "workspace" / "aaa-open-world"
OUT = ROOT / "tests" / "u2a_dup_list.txt"

def parse_glb(p):
    data = p.read_bytes()
    if data[:4] != b'glTF':
        return None
    jlen = struct.unpack('<I', data[12:16])[0]
    js = json.loads(data[20:20+jlen])
    # BIN chunk starts after JSON chunk (aligned)
    off = 20 + jlen
    if off % 4: off += 4 - off % 4
    bin_off = None
    if len(data) > off + 8 and data[off+4:off+8] == b'BIN\x00':
        blen = struct.unpack('<I', data[off:off+4])[0]
        bin_off = off + 8
        bin_data = data[bin_off:bin_off+blen]
    else:
        bin_data = b''
    imgs = []  # (index, sha256, bytes_len, mime)
    for i, im in enumerate(js.get('images', [])):
        if 'bufferView' in im:
            bv = js['bufferViews'][im['bufferView']]
            b = bin_data[bv.get('byteOffset', 0): bv.get('byteOffset', 0) + bv['byteLength']]
            imgs.append((i, hashlib.sha256(b).hexdigest(), len(b), im.get('mimeType', '?')))
    return imgs

# 1. embedded hashes
emb = {}  # sha -> (glb, img_idx, size)
glb_files = sorted(ROOT.rglob('*.glb'))
total_emb_bytes = 0
for g in glb_files:
    try:
        imgs = parse_glb(g)
    except Exception as e:
        print("PARSE_FAIL", g, e)
        continue
    if not imgs:
        continue
    for idx, h, n, mime in imgs:
        total_emb_bytes += n
        emb.setdefault(h, (str(g.relative_to(ROOT)), idx, n))
print(f"GLBs parsed: {len(glb_files)}  embedded images: {sum(1 for _ in emb)} distinct hashes, {total_emb_bytes} bytes total embedded")

# 2. loose images under assets/ excluding assets/ui/
loose = []
for pat in ('*.png', '*.jpg', '*.jpeg', '*.webp'):
    loose += sorted((ROOT / 'assets').rglob(pat))
loose = [p for p in loose if 'assets/ui/' not in str(p.relative_to(ROOT))]
print(f"loose images under assets/ (excl ui): {len(loose)}")

# 3. match by sha256
dups, unique = [], []
for p in loose:
    h = hashlib.sha256(p.read_bytes()).hexdigest()
    if h in emb:
        dups.append((p, h, p.stat().st_size, emb[h]))
    else:
        unique.append((p, p.stat().st_size))
dup_bytes = sum(d[2] for d in dups)
print(f"DUPLICATES: {len(dups)} files, {dup_bytes} bytes ({dup_bytes/1048576:.2f} MiB)")
print(f"UNIQUE loose (not in any GLB): {len(unique)} files, {sum(u[1] for u in unique)} bytes")
for p, n in unique:
    print("  UNIQUE:", p.relative_to(ROOT), n)

# 4. reference check: any .gd/.tscn/.tres/.godot reference a dup basename?
refs = {}
code_files = [p for p in ROOT.rglob('*') if p.suffix in ('.gd', '.tscn', '.tres')
              and '.godot' not in str(p) and 'screenshots' not in str(p)]
texts = {}
for cf in code_files:
    try:
        texts[str(cf.relative_to(ROOT))] = cf.read_text(errors='ignore')
    except Exception:
        pass
ref_hits = 0
for p, h, n, src in dups:
    stem = p.stem
    hits = [k for k, t in texts.items() if stem in t or p.name in t]
    if hits:
        ref_hits += 1
        print("  REF_HIT:", p.relative_to(ROOT), "->", hits[:3])
print(f"dup files with any code reference: {ref_hits}")

# 5. write deletion list (relative paths)
with open(OUT, 'w') as f:
    for p, h, n, src in dups:
        f.write(str(p.relative_to(ROOT)) + "\n")
print("wrote", OUT, len(dups), "entries")
# also save embedded-hash map for the re-encode step
print("DONE")
