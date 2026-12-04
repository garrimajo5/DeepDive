# Сверка GLB MOD-026 с критериями приёмки #2140 (поток Б, 28.11)
import json, struct, sys

path = "scratchpad/mod026/grotovik.glb"
with open(path, "rb") as f:
    data = f.read()

magic, version, length = struct.unpack_from("<4sII", data, 0)
assert magic == b"glTF", magic
print(f"GLB: version={version}, length={length} (файл {len(data)} байт)")

off = 12
gltf = None
while off < length:
    clen, ctype = struct.unpack_from("<II", data, off)
    chunk = data[off + 8: off + 8 + clen]
    if ctype == 0x4E4F534A:  # JSON
        gltf = json.loads(chunk)
    off += 8 + clen

meshes = gltf.get("meshes", [])
print(f"meshes: {len(meshes)}")
for mi, m in enumerate(meshes):
    prims = m.get("primitives", [])
    print(f"  mesh[{mi}] '{m.get('name')}': primitives={len(prims)}")
    for pi, p in enumerate(prims):
        idx_acc = p.get("indices")
        tris = gltf["accessors"][idx_acc]["count"] // 3 if idx_acc is not None else 0
        pos_acc = p["attributes"]["POSITION"]
        a = gltf["accessors"][pos_acc]
        print(f"  prim[{pi}]: triangles={tris}, vertices={a['count']}")
        print(f"    POSITION min={a['min']}")
        print(f"    POSITION max={a['max']}")
        mn, mx = a["min"], a["max"]
        size = [round(mx[i] - mn[i], 3) for i in range(3)]
        center = [round((mx[i] + mn[i]) / 2, 3) for i in range(3)]
        print(f"    габарит (x,y,z)={size}, центр={center}")

mats = gltf.get("materials", [])
print(f"materials: {len(mats)}")
for m in mats:
    print(f"  '{m.get('name')}'")
    pbr = m.get("pbrMetallicRoughness", {})
    print(f"    baseColorTexture: {'да' if 'baseColorTexture' in pbr else 'нет'}, "
          f"metallic={pbr.get('metallicFactor')}, roughness={pbr.get('roughnessFactor')}")
    print(f"    normalTexture: {'да' if 'normalTexture' in m else 'нет'}")
    print(f"    emissiveFactor={m.get('emissiveFactor')}, emissiveTexture: {'да' if 'emissiveTexture' in m else 'нет'}")
    if "emissiveTexture" in m:
        et = m["emissiveTexture"]
        print(f"    emissive texCoord={et.get('texCoord', 0)}")

imgs = gltf.get("images", [])
print(f"images: {len(imgs)}")
for im in imgs:
    print(f"  '{im.get('name')}' mime={im.get('mimeType')}")

texs = gltf.get("textures", [])
print(f"textures: {len(texs)}")
for t in texs:
    print(f"  source={t.get('source')} name={t.get('name')}")

# размеры карт по заголовкам PNG в буфере
bvs = gltf.get("bufferViews", [])
for i, im in enumerate(imgs):
    bv = bvs[im["bufferView"]]
    boff = bv.get("byteOffset", 0)
    # бинарный чанк начинается после JSON-чанка; найдём его
    off2 = 12
    bin_start = None
    while off2 < length:
        clen, ctype = struct.unpack_from("<II", data, off2)
        if ctype == 0x004E4942:  # BIN
            bin_start = off2 + 8
            break
        off2 += 8 + clen
    start = bin_start + boff
    if data[start:start+8] == b"\x89PNG\r\n\x1a\n":
        w, h = struct.unpack_from(">II", data, start + 16)
        print(f"  image[{i}] '{im.get('name')}': PNG {w}x{h}")
    elif data[start:start+3] == b"\xff\xd8\xff":
        print(f"  image[{i}] '{im.get('name')}': JPEG")
    else:
        print(f"  image[{i}] '{im.get('name')}': сигнатура неизвестна ({data[start:start+8].hex()})")

skins = gltf.get("skins", [])
anims = gltf.get("animations", [])
print(f"skins: {len(skins)}, animations: {len(anims)} (по заказу — без них)")
nodes = gltf.get("nodes", [])
print(f"nodes: {len(nodes)}")
for n in nodes:
    print(f"  '{n.get('name')}' scale={n.get('scale')}, translation={n.get('translation')}")
