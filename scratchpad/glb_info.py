import json, struct, sys

path = sys.argv[1]
data = open(path, "rb").read()
assert data[:4] == b"glTF"
length = struct.unpack("<I", data[8:12])[0]
off = 12
gltf = None
binchunk = None
while off < length:
    clen, ctype = struct.unpack("<II", data[off:off+8])
    chunk = data[off+8:off+8+clen]
    if ctype == 0x4E4F534A:
        gltf = json.loads(chunk.decode("utf-8"))
    elif ctype == 0x004E4942:
        binchunk = chunk
    off += 8 + clen

print("== nodes ==")
for n in gltf.get("nodes", []):
    print({k: n.get(k) for k in ("name", "mesh", "translation", "scale") if k in n})
print("== meshes ==")
for m in gltf.get("meshes", []):
    print("mesh:", m.get("name"), "primitives:", len(m["primitives"]))
    for pi, p in enumerate(m["primitives"]):
        pos_acc = gltf["accessors"][p["attributes"]["POSITION"]]
        idx_acc = gltf["accessors"][p["indices"]] if "indices" in p else None
        print(f"  prim {pi}: verts={pos_acc['count']} tris={(idx_acc['count']//3) if idx_acc else '?'} "
              f"min={pos_acc.get('min')} max={pos_acc.get('max')} mat={p.get('material')} mode={p.get('mode', 4)}")
        print(f"    attrs: {list(p['attributes'].keys())}")
print("== materials ==")
for mi, m in enumerate(gltf.get("materials", [])):
    print(mi, json.dumps(m, ensure_ascii=False))
print("== images/textures ==")
for im in gltf.get("images", []):
    print(im.get("name"), im.get("mimeType"))
print("== samplers ==", gltf.get("samplers"))

# POSITION actual min/max per primitive from bin
def read_accessor(ai):
    acc = gltf["accessors"][ai]
    bv = gltf["bufferViews"][acc["bufferView"]]
    start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    comp_size = {5126: 4, 5123: 2, 5121: 1, 5125: 4}[acc["componentType"]]
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[acc["type"]]
    stride = bv.get("byteStride") or comp_size * ncomp
    out = []
    for i in range(acc["count"]):
        o = start + i * stride
        vals = struct.unpack_from("<" + "f" * ncomp if acc["componentType"] == 5126 else "<" + "H" * ncomp, binchunk, o)
        out.append(vals)
    return out

for m in gltf.get("meshes", []):
    for pi, p in enumerate(m["primitives"]):
        pos = read_accessor(p["attributes"]["POSITION"])
        xs = [v[0] for v in pos]; ys = [v[1] for v in pos]; zs = [v[2] for v in pos]
        print(f"prim {pi} real bounds: x [{min(xs):.4f}, {max(xs):.4f}] y [{min(ys):.4f}, {max(ys):.4f}] z [{min(zs):.4f}, {max(zs):.4f}]")
        # vertex distribution along z (histo 10 buckets)
        import collections
        h = collections.Counter(int((z - min(zs)) / (max(zs) - min(zs) + 1e-9) * 10) for z in zs)
        print("   z-hist:", sorted(h.items()))
