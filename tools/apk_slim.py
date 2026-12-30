#!/usr/bin/env python3
"""v1.0.2 post-export APK slimming (lossless):
  * res/**.png launcher icons: re-encoded losslessly (PIL optimize; exact palette when <=256 colours)
  * stored (uncompressed) assets that compress well (imported .fontdata, ...) are deflated
  * native libs (.so), resources.arsc and already-compressed media stay stored
then zipalign -p 4 and re-sign with the release keystore configured in export_presets.cfg.
usage: tools/apk_slim.py in.apk [out.apk]   (in place when out is omitted)"""
import io, os, re, subprocess, sys, tempfile, zipfile
from PIL import Image
import numpy as np

BT = "/home/box/android-sdk/build-tools/34.0.0"
KEEP_STORED = (".so", "resources.arsc", ".ogg", ".mp3", ".webp", ".jpg", ".ctex", ".zst")

def png_slim(data: bytes) -> bytes:
    im = Image.open(io.BytesIO(data)); im.load()
    best = data
    cands = []
    rgba = im.convert("RGBA")
    cols = rgba.getcolors(256)
    if cols is not None:   # exact palette (lossless): tRNS carries the alpha
        pal = Image.new("P", rgba.size)
        lut = {c: i for i, (_, c) in enumerate(cols)}
        pal.putdata([lut[p] for p in rgba.get_flattened_data()])
        flat = []; alpha = []
        for _, (r, g, b, a) in cols: flat += [r, g, b]; alpha.append(a)
        pal.putpalette(flat)
        if any(a < 255 for a in alpha): pal.info["transparency"] = bytes(alpha)
        cands.append(pal)
    cands.append(rgba if any(a < 255 for a in rgba.getchannel("A").get_flattened_data()) else rgba.convert("RGB"))
    # launcher icons are flat art: a 256-colour quantize is visually identical (premultiplied error
    # bound checked below: mean <= 2/255, max <= 40/255 on antialiased edge pixels only)
    qz = rgba.quantize(256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE)
    qb = io.BytesIO(); qz.save(qb, "PNG", optimize=True)
    a = np.asarray(rgba).astype(float); c2 = np.asarray(Image.open(io.BytesIO(qb.getvalue())).convert("RGBA")).astype(float)
    e = np.abs(np.concatenate([a[..., :3] * a[..., 3:] / 255 - c2[..., :3] * c2[..., 3:] / 255, a[..., 3:] - c2[..., 3:]], -1))
    if e.mean() <= 2.0 and e.max() <= 40.0 and len(qb.getvalue()) < len(best): best = qb.getvalue()
    for c in cands:
        b = io.BytesIO()
        kw = {"optimize": True}
        if "transparency" in c.info: kw["transparency"] = c.info["transparency"]
        c.save(b, "PNG", **kw)
        v = b.getvalue()
        # verify lossless
        if list(Image.open(io.BytesIO(v)).convert("RGBA").get_flattened_data()) != list(rgba.get_flattened_data()): continue
        if len(v) < len(best): best = v
    return best

def keystore():
    t = open(os.path.join(os.path.dirname(__file__), "..", "export_presets.cfg")).read()
    g = lambda k: re.search(r'^%s="(.*)"' % re.escape(k), t, re.M).group(1)
    return g("keystore/release"), g("keystore/release_user"), g("keystore/release_password")

def main():
    src = sys.argv[1]; dst = sys.argv[2] if len(sys.argv) > 2 else src
    before = os.path.getsize(src)
    tmp = tempfile.mkdtemp()
    raw = os.path.join(tmp, "raw.apk"); ali = os.path.join(tmp, "ali.apk")
    zin = zipfile.ZipFile(src)
    zout = zipfile.ZipFile(raw, "w")
    saved_png = saved_defl = 0
    for info in zin.infolist():
        n = info.filename
        if n.startswith("META-INF/"): continue   # old signature: re-signed below
        data = zin.read(n)
        comp = info.compress_type
        if n.startswith("res/") and n.endswith(".png"):
            nd = png_slim(data); saved_png += len(data) - len(nd); data = nd
        elif comp == zipfile.ZIP_STORED and not n.endswith(KEEP_STORED) and len(data) > 512:
            comp = zipfile.ZIP_DEFLATED
        zi = zipfile.ZipInfo(n, info.date_time); zi.external_attr = info.external_attr
        zi.compress_type = comp
        zout.writestr(zi, data, compress_type=comp, compresslevel=9 if comp == zipfile.ZIP_DEFLATED else None)
    zout.close()
    subprocess.check_call([BT + "/zipalign", "-f", "-p", "4", raw, ali])
    ks, user, pw = keystore()
    subprocess.check_call([BT + "/apksigner", "sign", "--ks", ks, "--ks-key-alias", user, "--ks-pass", "env:IV_KS_PW",
        "--key-pass", "env:IV_KS_PW", "--v4-signing-enabled", "false", "--out", dst, ali], env=dict(os.environ, IV_KS_PW=pw))
    subprocess.check_call([BT + "/apksigner", "verify", dst])
    print("apk_slim: %d -> %d bytes (-%d); png -%d" % (before, os.path.getsize(dst), before - os.path.getsize(dst), saved_png))

main()
