# Извлечение текстур из GLB и проверка пикселей карты эмиссии
import json, struct, sys, io
from PIL import Image

path = sys.argv[1]
with open(path, "rb") as f:
    data = f.read()
off = 12
gltf = binchunk = None
while off < len(data):
    clen, ctype = struct.unpack("<II", data[off:off+8])
    chunk = data[off+8:off+8+clen]
    if ctype == 0x4E4F534A:
        gltf = json.loads(chunk)
    elif ctype == 0x004E4942:
        binchunk = chunk
    off += 8 + clen

for i, img in enumerate(gltf.get("images", [])):
    bv = gltf["bufferViews"][img["bufferView"]]
    start = bv.get("byteOffset", 0)
    raw = binchunk[start:start+bv["byteLength"]]
    im = Image.open(io.BytesIO(raw))
    name = img.get("name", f"img{i}")
    print(f"[{i}] '{name}' {im.size} {im.mode} {img.get('mimeType')}")
    im.save(f"scratchpad/mod027/tex_{i}_{name}.png")
    if "emission" in name.lower():
        im2 = im.convert("RGB")
        w, h = im2.size
        px = im2.load()
        vals = {}
        for y in range(h):
            for x in range(w):
                vals[px[x, y]] = vals.get(px[x, y], 0) + 1
        print("  уникальные цвета эмиссии (rgb: кол-во пикселей):")
        for c, n in sorted(vals.items(), key=lambda kv: -kv[1]):
            print(f"    {c}  #{c[0]:02X}{c[1]:02X}{c[2]:02X}  x{n}")
    if "color" in name.lower() and im.size[0] <= 64:
        # малая палитра игл — тоже посмотреть
        im2 = im.convert("RGB")
        w, h = im2.size
        px = im2.load()
        vals = {}
        for y in range(h):
            for x in range(w):
                vals[px[x, y]] = vals.get(px[x, y], 0) + 1
        print("  палитра (rgb: кол-во):")
        for c, n in sorted(vals.items(), key=lambda kv: -kv[1])[:8]:
            print(f"    {c}  #{c[0]:02X}{c[1]:02X}{c[2]:02X}  x{n}")
