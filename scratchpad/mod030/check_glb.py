import json, struct, sys

p = "scratchpad/mod030/skalnik.glb"
data = open(p, "rb").read()
magic, ver, length = struct.unpack_from("<III", data, 0)
assert magic == 0x46546C67, "not GLB"
clen, ctype = struct.unpack_from("<II", data, 12)
gltf = json.loads(data[20:20 + clen])

def acc(i):
    return gltf["accessors"][i]

tris_total = 0
for mi, mesh in enumerate(gltf.get("meshes", [])):
    for pi, prim in enumerate(mesh.get("primitives", [])):
        mode = prim.get("mode", 4)
        assert mode == 4, f"mesh {mi} prim {pi} mode {mode} != TRIANGLES"
        idx = prim.get("indices")
        pos = acc(prim["attributes"]["POSITION"])
        n = acc(idx)["count"] // 3 if idx is not None else pos["count"] // 3
        tris_total += n
        mat = prim.get("material")
        print(f"mesh{mi} prim{pi}: tris={n}, verts={pos['count']}, mat={mat}, "
              f"POS min={pos.get('min')}, max={pos.get('max')}")
print(f"TOTAL triangles: {tris_total}")

print("\nMATERIALS:")
for i, m in enumerate(gltf.get("materials", [])):
    pbr = m.get("pbrMetallicRoughness", {})
    print(f"  [{i}] {m.get('name')}: base={pbr.get('baseColorFactor')}, "
          f"metal={pbr.get('metallicFactor')}, rough={pbr.get('roughnessFactor')}, "
          f"emissive={m.get('emissiveFactor')}, "
          f"baseTex={'baseColorTexture' in pbr}, normTex={'normalTexture' in m}, "
          f"emisTex={'emissiveTexture' in m}")

print("\nNODES:")
for n in gltf.get("nodes", []):
    print(" ", {k: n.get(k) for k in ("name", "mesh", "translation", "rotation", "scale")})

print("\nIMAGES:", [(im.get("name"), im.get("mimeType")) for im in gltf.get("images", [])])
print("MESHES:", [m.get("name") for m in gltf.get("meshes", [])])
