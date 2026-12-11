#!/usr/bin/env python3
"""Fix terrain/assets.tres: replace embedded ASCII images with PNG refs.

APPLIED 2026-12-11 ~03:59 Dhaka, on the coordinator's go-ahead
(cinematic worker finished; its terrain regen done; backup
~/workspace/aaa-open-world-backup-terrain-v100u3 exists).
Before: 106,664,457 bytes, sha256 51c9cd6dcbd019c2... After: 3,994
bytes, sha256 7ee6ff335bd2fffcb7fbf76e2bc3dda6e6ef00906f522b1d5a728ef6ad7f19a4.
Backup: tests/assets.tres.bak-20261211-035902. Reimport proof PASSED
(godot --headless --import, 36 steps, exit 0 — file stayed 3,994
bytes). Probe B run 4: build 79,171 ms -> 33,236 ms; terrain stage
50,862 ms -> 2,734 ms; assets.tres load 24,168 ms -> 424 ms.
Do NOT run --apply again unless a regen re-embeds the images; the
generator patch below is still NOT applied — apply it before the
next regen or the 102 MB file comes back.

PROBLEM (measured 2026-12-11, Worker 4, phone evidence)
-------------------------------------------------------
terrain/assets.tres is 106,664,457 bytes (~102 MB) of TEXT. It holds
16 embedded `[sub_resource type="Image"]` blocks — one per terrain
texture (8 albedo + 8 normal, 512x512 RGBA8 WITH mipmaps). Each block
is a PackedByteArray written as ~1.4 MILLION ASCII decimal numbers
(349,525 px x 4 channels incl. mipmaps). Godot must parse ~22 million
decimal numbers before the terrain exists, on every load. Update 1
had shrunk this file to 3.9 KB by referencing terrain/textures/*.png;
the fresh terrain regen in Update 2 re-embedded the images, because
tests/generate_terrain.gd builds ImageTexture.create_from_image()
inline and ResourceSaver.save() serialises inline ImageTextures as
embedded ASCII. The regen path is the root cause — this script fixes
both the file AND documents the generator patch (see below).

WHY THE REWRITE IS SAFE
-----------------------
* The 16 PNGs in terrain/textures/ ARE the source images: the
  generator saved each Image with save_png() and then wrapped the
  SAME Image object in an ImageTexture. Pixel-identity is verified
  by this script (base level, first 512*512*4 values vs the PNG).
* At runtime World._build_terrain() calls
  TextureQuality.apply_to_assets() BEFORE the assets are assigned
  to the Terrain3D node. That function loads the same PNGs via the
  importer, converts them to RGBA8 + generates mipmaps, and sets
  them as ImageTextures — exactly the shape Terrain3D needs (the
  imported CompressedTexture2D alone would checkerboard, see
  texture_quality.gd). So a .tres that references the PNGs still
  reaches Terrain3D as ImageTextures. Nothing else reads the
  embedded Images: _fixup_textures() only fills in NULL albedos.
* The new file keeps every Terrain3DTextureAsset (name, id, uv
  scale, roughness, normal depth) byte-identical except that
  albedo_texture / normal_texture become ExtResource refs.

WHAT THIS SCRIPT DOES
---------------------
Default (no flags): DRY RUN. Reads terrain/assets.tres, verifies
pixel-identity of all 16 embedded images against their PNGs,
writes the rewritten file to terrain/assets.fixed.tres (NOT the
live file), and prints the size + structural checks. Nothing in
the live project is modified.

--apply: only with the extra flag --i-have-coordinator-go-ahead.
Backs the live file up to tests/assets.tres.bak-<timestamp>
(tests/ is excluded from the Android export, so the 102 MB backup
never ships in the APK), then replaces terrain/assets.tres with
the rewritten file.

--check-fixed: structural check of a rewritten file (all Image /
ImageTexture sub-resources gone, 16 ExtResource refs, all 8
assets complete, all PNGs exist).

REIMPORT-STABILITY PROOF (run AFTER --apply, with the Godot lock)
-----------------------------------------------------------------
The last regen re-embedded the images, so the fix must survive a
fresh reimport. After applying, run (one Godot instance, lock!):
    mkdir tests/godot.lock
    xvfb-run -a ~/.local/bin/godot471 --headless --import --quit
    ls -l terrain/assets.tres   # must stay ~4 KB, not 102 MB
    rmdir tests/godot.lock
If it re-bloats, the editor/plugin resaved it — the durable fix is
then the GENERATOR PATCH below, not another rewrite.

GENERATOR PATCH (tests/generate_terrain.gd, NOT applied by this
script — apply by hand when the coordinator says so):
  Around line 755, replace
      var img_tex := ImageTexture.create_from_image(tex_img)
      var nrm_tex := ImageTexture.create_from_image(nrm_img)
      ...
      ta.set_albedo_texture(img_tex)
      ta.set_normal_texture(nrm_tex)
  with references to the PNGs just saved:
      var img_tex: Texture2D = load(path)              # res://terrain/textures/<name>.png
      var nrm_tex: Texture2D = load("res://terrain/textures/%s_n.png" % d[0])
      ta.set_albedo_texture(img_tex)
      ta.set_normal_texture(nrm_tex)
  (load() in the editor imports the just-saved PNG on demand, so
  ResourceSaver.save() then writes ext_resource refs, not embedded
  Images. Runtime conversion in TextureQuality.apply_to_assets is
  unchanged — it already converts refs to ImageTextures.)
"""
import argparse
import hashlib
import os
import re
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SRC = os.path.join(ROOT, "terrain", "assets.tres")
FIXED = os.path.join(HERE, "assets.fixed.tres")  # tests/ is export-excluded

IMG_RE = re.compile(
    r'\[sub_resource type="Image" id="(?P<id>[^"]+)"\]\n'
    r'data = \{\n"data": PackedByteArray\((?P<data>.*?)\)'
    r',\n"format": "(?P<fmt>[^"]+)",\n"height": (?P<h>\d+),'
    r'\n"mipmaps": (?P<mip>\w+),\n"width": (?P<w>\d+)\n\}\n?',
    re.S)
IMGTEX_RE = re.compile(
    r'\[sub_resource type="ImageTexture" id="(?P<id>[^"]+)"\]\n'
    r'image = SubResource\("(?P<img>[^"]+)"\)\n?')
ASSET_BLOCK_RE = re.compile(
    r'\[sub_resource type="Terrain3DTextureAsset" id="(?P<id>[^"]+)"\]\n'
    r'(?P<body>(?:[^\[]*\n)*?)(?=\n\[sub_resource|\n\[resource|\Z)', re.S)
ASSET_NAME_RE = re.compile(r'^name = "([^"]+)"$', re.M)
ASSET_TEX_RE = re.compile(r'^(albedo_texture|normal_texture) = SubResource\("([^"]+)"\)$', re.M)


def parse_uid(import_path):
    """Read uid://... from a .import file, or '' if absent."""
    try:
        with open(import_path, "r", errors="replace") as f:
            m = re.search(r'uid="(uid://[^"]+)"', f.read())
            return m.group(1) if m else ""
    except OSError:
        return ""


def decode_base(data_str, w=512, h=512):
    """First w*h*4 values of the PackedByteArray text -> bytes."""
    n = w * h * 4
    vals = data_str.split(",", n)
    if len(vals) < n:
        raise ValueError("embedded image shorter than base level: %d values" % len(vals))
    return bytes(int(v) for v in vals[:n])


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--apply", action="store_true",
                    help="Replace the live terrain/assets.tres (needs the go-ahead flag).")
    ap.add_argument("--i-have-coordinator-go-ahead", action="store_true")
    ap.add_argument("--check-fixed", metavar="PATH",
                    help="Structural check of a rewritten .tres file.")
    args = ap.parse_args()

    if args.check_fixed:
        ok = check_fixed(args.check_fixed)
        sys.exit(0 if ok else 1)

    if args.apply and not args.i_have_coordinator_go_ahead:
        print("REFUSED: --apply needs --i-have-coordinator-go-ahead.")
        print("The coordinator has not sent the go-ahead yet. Dry run only.")
        sys.exit(2)

    from PIL import Image

    raw = open(SRC, "rb").read()
    print("source: %s  bytes=%d  sha256=%.16s" % (SRC, len(raw), hashlib.sha256(raw).hexdigest()))
    text = raw.decode("utf-8")

    images = {m.group("id"): m for m in IMG_RE.finditer(text)}
    imgtex = {m.group("id"): m.group("img") for m in IMGTEX_RE.finditer(text)}
    # Asset blocks vary (some omit `id =`, `normal_depth`, `uv_scale`
    # when the value is the default), so parse each block generically
    # and preserve every line verbatim except the two texture refs.
    assets = []
    for m in ASSET_BLOCK_RE.finditer(text):
        body = m.group("body")
        nm = ASSET_NAME_RE.search(body)
        texs = dict((k, v) for k, v in ASSET_TEX_RE.findall(body))
        assert nm and "albedo_texture" in texs and "normal_texture" in texs, \
            "unparsable asset block %s" % m.group("id")
        assets.append({"id": m.group("id"), "name": nm.group(1),
                       "alb": texs["albedo_texture"], "nrm": texs["normal_texture"],
                       "span": m.span(), "body": body})
    print("embedded Images: %d, ImageTextures: %d, TextureAssets: %d"
          % (len(images), len(imgtex), len(assets)))
    assert len(images) == 16, "expected 16 embedded images"
    assert len(imgtex) == 16, "expected 16 ImageTextures"
    assert len(assets) == 8, "expected 8 texture assets"

    # Map: image id -> (asset name, kind) + pixel-identity check.
    img_to_png = {}
    for a in assets:
        name = a["name"]
        for kind, tex_id in (("albedo", a["alb"]), ("normal", a["nrm"])):
            img_id = imgtex[tex_id]
            png_rel = "terrain/textures/%s%s.png" % (name, "" if kind == "albedo" else "_n")
            img_to_png[img_id] = (name, kind, png_rel)
            m = images[img_id]
            assert (m.group("w"), m.group("h"), m.group("fmt")) == ("512", "512", "RGBA8"), \
                "unexpected image shape for %s" % img_id
            embedded = decode_base(m.group("data"))
            png_path = os.path.join(ROOT, png_rel)
            with Image.open(png_path) as im:
                assert im.size == (512, 512) and im.mode == "RGBA", png_rel
                png_bytes = im.tobytes()
            same = embedded == png_bytes
            print("  %-10s %-6s %-32s pixel-identical=%s" % (name, kind, png_rel, same))
            assert same, "PIXEL MISMATCH: %s vs %s — aborting" % (img_id, png_rel)
    assert len(img_to_png) == 16

    # Build the rewritten file.
    ext_lines = []
    ext_id = {}
    n = 0
    for img_id in sorted(img_to_png):
        name, kind, png_rel = img_to_png[img_id]
        n += 1
        eid = "1_%s" % img_id.lower().replace("_", "")
        # ext_resource ids must be unique; use a short stable id.
        eid = "1_png%02d" % n
        ext_id[img_id] = eid
        uid = parse_uid(os.path.join(ROOT, png_rel + ".import"))
        uid_part = ' uid="%s"' % uid if uid else ""
        ext_lines.append('[ext_resource type="Texture2D"%s path="res://%s" id="%s"]'
                         % (uid_part, png_rel, eid))
    out = text
    # 1. Drop the embedded Image blocks.
    out = IMG_RE.sub("", out)
    # 2. Drop the ImageTexture wrapper blocks.
    out = IMGTEX_RE.sub("", out)
    # 3. Point each asset's albedo/normal at the PNG ext_resource,
    # preserving every other line of the block verbatim.
    def asset_repl(m):
        body = m.group("body")
        def tex_repl(tm):
            kind, tex_id = tm.group(1), tm.group(2)
            return '%s = ExtResource("%s")' % (kind, ext_id[imgtex[tex_id]])
        return ('[sub_resource type="Terrain3DTextureAsset" id="%s"]\n'
                % m.group("id")) + ASSET_TEX_RE.sub(tex_repl, body)
    out = ASSET_BLOCK_RE.sub(asset_repl, out)
    # 4. Insert ext_resource lines after the gd_resource header.
    header_end = out.index("\n", out.index("[gd_resource")) + 1
    out = out[:header_end] + "\n" + "\n".join(ext_lines) + "\n" + out[header_end:]
    # 5. Collapse 3+ blank lines left by removed blocks.
    out = re.sub(r"\n{3,}", "\n\n", out)
    assert 'SubResource("Image' not in out, "embedded Image refs remain!"
    assert 'type="Image"' not in out, "embedded Image blocks remain!"
    assert 'type="ImageTexture"' not in out, "ImageTexture wrappers remain!"

    with open(FIXED, "w", encoding="utf-8") as f:
        f.write(out)
    print("rewritten: %s  bytes=%d (was %d, %.1f%% smaller)"
          % (FIXED, len(out), len(raw), 100.0 * (1 - len(out) / len(raw))))
    ok = check_fixed(FIXED)
    if not ok:
        sys.exit(1)

    if args.apply:
        stamp = time.strftime("%Y%m%d-%H%M%S")
        bak = os.path.join(HERE, "assets.tres.bak-" + stamp)
        with open(SRC, "rb") as f:
            data = f.read()
        with open(bak, "wb") as f:
            f.write(data)
        print("backup: %s bytes=%d" % (bak, len(data)))
        with open(SRC, "w", encoding="utf-8") as f:
            f.write(out)
        print("APPLIED: live terrain/assets.tres replaced (%d bytes)." % len(out))
        print("NEXT (with the Godot lock): xvfb-run godot --headless --import,")
        print("then confirm terrain/assets.tres is still ~%d bytes." % len(out))
    else:
        print("DRY RUN ONLY — live file untouched. Rerun with --apply")
        print("--i-have-coordinator-go-ahead once the coordinator says so.")


def check_fixed(path):
    text = open(path, encoding="utf-8").read()
    problems = []
    if 'type="Image"' in text:
        problems.append("embedded Image blocks present")
    if 'type="ImageTexture"' in text:
        problems.append("ImageTexture wrappers present")
    ext = re.findall(r'\[ext_resource type="Texture2D"[^]]*path="res://([^"]+)"', text)
    if len(ext) != 16:
        problems.append("expected 16 Texture2D ext_resources, found %d" % len(ext))
    for p in ext:
        if not os.path.exists(os.path.join(ROOT, p)):
            problems.append("missing PNG: " + p)
    assets = list(ASSET_BLOCK_RE.finditer(text))
    if len(assets) != 8:
        problems.append("expected 8 TextureAssets, found %d" % len(assets))
    # Assets must now reference ExtResource, not SubResource.
    for a in assets:
        if "ExtResource" not in a.group("body"):
            problems.append("asset %s not using ExtResource" % a.group("id"))
    if problems:
        print("CHECK FAILED %s:" % path)
        for p in problems:
            print("  - " + p)
        return False
    print("CHECK OK %s: 0 embedded images, 16 PNG refs, 8 assets, %d bytes"
          % (path, len(text)))
    return True


if __name__ == "__main__":
    main()
