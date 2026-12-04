import json, struct, sys

path = sys.argv[1]
with open(path, "rb") as f:
    data = f.read()

magic, version, length = struct.unpack_from("<4sII", data, 0)
assert magic == b"glTF", "not a GLB"
clen, ctype = struct.unpack_from("<I4s", data, 12)
gltf = json.loads(data[20:20 + clen].decode("utf-8"))
print(f"GLB v{version}, заявленная длина {length}, файл {len(data)}")

imgs = gltf.get("images", [])
print(f"Изображений: {len(imgs)}")
for i, im in enumerate(imgs):
    print(f"  [{i}] {im.get('name','?')} {im.get('mimeType','?')}")

mats = gltf.get("materials", [])
print(f"Материалов: {len(mats)}")
for i, m in enumerate(mats):
    pbr = m.get("pbrMetallicRoughness", {})
    bct = pbr.get("baseColorTexture")
    ef = m.get("emissiveFactor")
    et = m.get("emissiveTexture")
    print(f"  [{i}] {m.get('name','?')}: alphaMode={m.get('alphaMode','OPAQUE')}, doubleSided={m.get('doubleSided',False)}, "
          f"metallic={pbr.get('metallicFactor',1)}, roughness={pbr.get('roughnessFactor',1)}")
    print(f"       baseColorTex={'да' if bct else 'нет'}, emissiveFactor={ef}, emissiveTex={'да' if et else 'нет'}, normalTex={'да' if m.get('normalTexture') else 'нет'}")
    if ef and any(c > 0 for c in ef):
        def lin2srgb(c):
            return int(round((12.92 * c if c <= 0.0031308 else 1.055 * c ** (1/2.4) - 0.055) * 255))
        print(f"       эмиссия sRGB ≈ #{lin2srgb(ef[0]):02X}{lin2srgb(ef[1]):02X}{lin2srgb(ef[2]):02X}")

total_tris = 0
for mi, mesh in enumerate(gltf.get("meshes", [])):
    print(f"Меш [{mi}] {mesh.get('name','?')}: примитивов {len(mesh['primitives'])}")
    for pi, p in enumerate(mesh["primitives"]):
        acc_i = gltf["accessors"][p["indices"]] if "indices" in p else None
        tris = (acc_i["count"] // 3) if acc_i else 0
        total_tris += tris
        pos = gltf["accessors"][p["attributes"]["POSITION"]]
        mat_name = mats[p["material"]].get("name","?") if "material" in p else "без материала"
        print(f"  примитив [{pi}]: материал '{mat_name}', треугольников {tris}, вершин {pos['count']}")
        print(f"    POSITION min={pos.get('min')}, max={pos.get('max')}")
print(f"ВСЕГО треугольников: {total_tris}")

nodes = gltf.get("nodes", [])
for ni, n in enumerate(nodes):
    if "mesh" in n:
        print(f"Узел [{ni}] {n.get('name','?')}: mesh={n['mesh']}, scale={n.get('scale',[1,1,1])}, translation={n.get('translation',[0,0,0])}, rotation={n.get('rotation','нет')}")
