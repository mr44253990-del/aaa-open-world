#!/usr/bin/env python3
"""v1.0.0 Update 2 Part A — GLB embedded-texture profiler + re-encoder.
Usage:
  python3 tests/u2a_glb_reencode.py --profile            # report only
  python3 tests/u2a_glb_reencode.py --test <glb>         # re-encode ONE glb to <glb>.u2a_test
  python3 tests/u2a_glb_reencode.py --apply              # re-encode all GLBs in place
Rules:
  - Only images used SOLELY as baseColor/emissive (color data) are re-encoded.
  - normal / metallicRoughness / occlusion textures: NEVER touched (data maps).
  - Opaque color texture -> JPEG q85 (only if smaller than original).
  - Color texture with real alpha -> kept as PNG (Godot glTF WebP support
    inside GLB is not something we will gamble the visual gate on).
  - Images with uri (external file refs): reported, NEVER touched.
  - Images sharing a bufferView with another image: skipped.
  - GLB rebuild: new BIN with recomputed bufferView offsets, 4-byte aligned,
    buffer.byteLength updated, JSON re-dumped (key order preserved).
"""
import argparse, hashlib, io, json, struct, sys
from pathlib import Path
from PIL import Image

ROOT = Path.home() / "workspace" / "aaa-open-world"
JPEG_Q = 85
WEBP_ALPHA = False  # set by --webp-alpha: alpha color textures -> WebP lossy q80

def split_glb(data):
    assert data[:4] == b'glTF', 'not a GLB'
    jlen = struct.unpack('<I', data[12:16])[0]
    js = json.loads(data[20:20+jlen])
    off = 20 + jlen
    if off % 4: off += 4 - off % 4
    bin_data = b''
    if len(data) > off + 8 and data[off+4:off+8] == b'BIN\x00':
        blen = struct.unpack('<I', data[off:off+4])[0]
        bin_data = data[off+8:off+8+blen]
    return js, bin_data

def image_roles(js):
    """image index -> set of roles ('baseColor','normal','metallicRoughness','emissive','occlusion','other')"""
    tex_to_img = {}
    for ti, t in enumerate(js.get('textures', [])):
        if 'source' in t:
            tex_to_img[ti] = t['source']
    roles = {}
    for m in js.get('materials', []):
        for slot, role in (('baseColorTexture', 'baseColor'),
                           ('normalTexture', 'normal'),
                           ('metallicRoughnessTexture', 'metallicRoughness'),
                           ('emissiveTexture', 'emissive'),
                           ('occlusionTexture', 'occlusion')):
            tex = m.get('pbrMetallicRoughness', {}).get(slot) if slot in ('baseColorTexture', 'metallicRoughnessTexture') else m.get(slot)
            if isinstance(tex, dict) and 'index' in tex:
                img = tex_to_img.get(tex['index'])
                if img is not None:
                    roles.setdefault(img, set()).add(role)
        # extensions: KHR_materials_* may carry extra textures
        for ext_name, ext in m.get('extensions', {}).items():
            if isinstance(ext, dict):
                for slot, v in ext.items():
                    if isinstance(v, dict) and 'index' in v:
                        img = tex_to_img.get(v['index'])
                        if img is not None:
                            if ext_name == 'KHR_materials_pbrSpecularGlossiness' and slot == 'diffuseTexture':
                                roles.setdefault(img, set()).add('diffuse')
                            elif ext_name == 'KHR_materials_pbrSpecularGlossiness':
                                roles.setdefault(img, set()).add('specularGlossiness')
                            else:
                                roles.setdefault(img, set()).add('other-ext')
    return roles

def analyze_image(raw):
    """returns (fmt, w, h, has_alpha, nbytes)"""
    with Image.open(io.BytesIO(raw)) as im:
        fmt, w, h = im.format, im.width, im.height
        has_alpha = False
        if im.mode in ('RGBA', 'LA', 'PA'):
            a = im.getchannel('A')
            mn, mx = a.getextrema()
            has_alpha = mn < 255
        elif im.mode == 'P':
            has_alpha = 'transparency' in im.info
            if has_alpha:
                rgba = im.convert('RGBA')
                mn, mx = rgba.getchannel('A').getextrema()
                has_alpha = mn < 255
        return fmt, w, h, has_alpha, len(raw)

def reencode_webp(raw):
    """Color image with real alpha -> WebP lossy q80 (keeps alpha), or None if not smaller."""
    with Image.open(io.BytesIO(raw)) as im:
        rgba = im.convert('RGBA')
        buf = io.BytesIO()
        rgba.save(buf, 'WEBP', quality=80, method=6)
        out = buf.getvalue()
        return out if len(out) < len(raw) else None

def reencode(raw):
    """Opaque color image -> JPEG q85 bytes, or None if not smaller / not opaque."""
    with Image.open(io.BytesIO(raw)) as im:
        rgb = im.convert('RGB')
        buf = io.BytesIO()
        rgb.save(buf, 'JPEG', quality=JPEG_Q, optimize=True)
        out = buf.getvalue()
        return out if len(out) < len(raw) else None

def rebuild_glb(js, bin_data, replacements):
    """replacements: {image_index: new_bytes}. Returns new GLB bytes."""
    bvs = js.get('bufferViews', [])
    # map bufferView index -> replacement bytes (only image bufferViews)
    bv_new = {}
    img_to_bv = {}
    for i, im in enumerate(js.get('images', [])):
        if 'bufferView' in im:
            img_to_bv[i] = im['bufferView']
            if i in replacements:
                bv_new[im['bufferView']] = replacements[i][0]
    # rebuild BIN in byteOffset order
    order = sorted(range(len(bvs)), key=lambda k: bvs[k].get('byteOffset', 0))
    new_bin = bytearray()
    new_offsets = {}
    for k in order:
        bv = bvs[k]
        off = bv.get('byteOffset', 0)
        ln = bv['byteLength']
        chunk = bv_new.get(k, bin_data[off:off+ln])
        if len(new_bin) % 4:
            new_bin += b'\x00' * (4 - len(new_bin) % 4)
        new_offsets[k] = len(new_bin)
        new_bin += chunk
        if len(new_bin) % 4:
            new_bin += b'\x00' * (4 - len(new_bin) % 4)
    for k, bv in enumerate(bvs):
        bv['byteOffset'] = new_offsets[k]
        if k in bv_new:
            bv['byteLength'] = len(bv_new[k])
    js['buffers'][0]['byteLength'] = len(new_bin)
    for i, nb in replacements.items():
        js['images'][i]['mimeType'] = nb[1]
    j = json.dumps(js, separators=(',', ':')).encode('utf-8')
    if len(j) % 4:
        j += b' ' * (4 - len(j) % 4)
    total = 12 + 8 + len(j) + 8 + len(new_bin)
    out = bytearray()
    out += b'glTF' + struct.pack('<II', 2, total)
    out += struct.pack('<I', len(j)) + b'JSON' + j
    out += struct.pack('<I', len(new_bin)) + b'BIN\x00' + bytes(new_bin)
    return bytes(out)

def process_glb(path, apply):
    data = path.read_bytes()
    js, bin_data = split_glb(data)
    roles = image_roles(js)
    imgs = js.get('images', [])
    # uri-based images?
    uri_imgs = [i for i, im in enumerate(imgs) if 'uri' in im]
    # shared bufferViews?
    bv_count = {}
    for im in imgs:
        if 'bufferView' in im:
            bv_count[im['bufferView']] = bv_count.get(im['bufferView'], 0) + 1
    stats = dict(total=len(imgs), uri=len(uri_imgs), skipped_normal=0, skipped_data=0,
                 skipped_alpha=0, skipped_shared=0, skipped_nosave=0, reenc=0, reenc_webp=0,
                 orig_tex_bytes=0, new_tex_bytes=0)
    replacements = {}
    for i, im in enumerate(imgs):
        if 'bufferView' not in im:
            continue
        bv = js['bufferViews'][im['bufferView']]
        raw = bin_data[bv.get('byteOffset', 0): bv.get('byteOffset', 0) + bv['byteLength']]
        stats['orig_tex_bytes'] += len(raw)
        if bv_count.get(im['bufferView'], 0) > 1:
            stats['skipped_shared'] += 1
            stats['new_tex_bytes'] += len(raw)
            continue
        r = roles.get(i, set())
        if 'normal' in r:
            stats['skipped_normal'] += 1
            stats['new_tex_bytes'] += len(raw)
            continue
        if r & {'metallicRoughness', 'occlusion', 'specularGlossiness', 'other-ext'}:
            stats['skipped_data'] += 1
            stats['new_tex_bytes'] += len(raw)
            continue
        try:
            fmt, w, h, has_alpha, n = analyze_image(raw)
        except Exception as e:
            print(f"  IMG_FAIL {path.name} img{i}: {e}")
            stats['new_tex_bytes'] += len(raw)
            continue
        if has_alpha:
            if WEBP_ALPHA:
                out = reencode_webp(raw)
                if out is not None:
                    replacements[i] = (out, 'image/webp')
                    stats['reenc_webp'] += 1
                    stats['new_tex_bytes'] += len(out)
                    continue
            stats['skipped_alpha'] += 1
            stats['new_tex_bytes'] += len(raw)
            continue
        if fmt == 'JPEG':
            stats['new_tex_bytes'] += len(raw)
            continue
        out = reencode(raw)
        if out is None:
            stats['skipped_nosave'] += 1
            stats['new_tex_bytes'] += len(raw)
            continue
        replacements[i] = (out, 'image/jpeg')
        stats['reenc'] += 1
        stats['new_tex_bytes'] += len(out)
    if uri_imgs:
        print(f"  URI_IMAGES {path.name}: {uri_imgs} {[imgs[i].get('uri') for i in uri_imgs]}")
    if replacements and apply:
        new_data = rebuild_glb(js, bin_data, replacements)
        # self-check: re-parse
        js2, bin2 = split_glb(new_data)
        assert len(js2.get('images', [])) == len(imgs)
        path.write_bytes(new_data)
    return stats, len(data), replacements

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--profile', action='store_true')
    ap.add_argument('--test', type=str, default=None)
    ap.add_argument('--apply', action='store_true')
    ap.add_argument('--webp-alpha', action='store_true')
    args = ap.parse_args()
    global WEBP_ALPHA
    WEBP_ALPHA = args.webp_alpha
    if args.test:
        p = Path(args.test)
        st, orig_size, repl = process_glb(p, apply=False)
        print(f"TEST {p.name}: orig={orig_size} stats={st} repl_images={len(repl)}")
        if repl:
            data = p.read_bytes()
            js, bin_data = split_glb(data)
            new_data = rebuild_glb(js, bin_data, repl)
            outp = p.with_suffix('.glb.u2a_test')
            outp.write_bytes(new_data)
            print(f"  wrote test file {outp} ({len(new_data)} bytes, saved {orig_size - len(new_data)})")
            js2, bin2 = split_glb(new_data)
            print(f"  re-parse OK: {len(js2.get('images', []))} images, buffer byteLength={js2['buffers'][0]['byteLength']}")
        return
    glbs = sorted(ROOT.rglob('*.glb'))
    tot = dict(total=0, uri=0, skipped_normal=0, skipped_data=0, skipped_alpha=0,
               skipped_shared=0, skipped_nosave=0, reenc=0, reenc_webp=0, orig_tex_bytes=0, new_tex_bytes=0)
    orig_total = new_total = 0
    changed = []
    for g in glbs:
        st, osz, repl = process_glb(g, apply=args.apply)
        for k in tot:
            tot[k] += st[k]
        orig_total += osz
        new_total += osz - (st['orig_tex_bytes'] - st['new_tex_bytes'])
        if repl:
            changed.append((str(g.relative_to(ROOT)), osz, osz - (st['orig_tex_bytes'] - st['new_tex_bytes']), len(repl)))
    print("TOTALS:", tot)
    print(f"GLB bytes before={orig_total} after={new_total} saved={orig_total - new_total} ({(orig_total-new_total)/1048576:.2f} MiB)")
    print(f"GLBs changed: {len(changed)}")
    for c in sorted(changed, key=lambda x: x[1]-x[2], reverse=True)[:25]:
        print(f"  {c[0]}: {c[1]} -> {c[2]} (saved {c[1]-c[2]}, {c[3]} imgs)")

if __name__ == '__main__':
    main()
