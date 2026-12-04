# Разбор GLB MOD-026 гротовика: узлы, атрибуты примитивов, материалы, текстуры, габариты.
import json, struct, sys

path = sys.argv[1] if len(sys.argv) > 1 else r"D:\AI\DeepDive\art\MOD-026-grotovik\grotovik.glb"
data = open(path, "rb").read()
assert data[:4] == b"glTF"
ln = struct.unpack("<I", data[12:16])[0]
gltf = json.loads(data[20:20 + ln])

print("== узлы ==")
for i, n in enumerate(gltf.get("nodes", [])):
    print(i, n.get("name"), "mesh" if "mesh" in n else "", n.get("translation"), n.get("scale"))

print("== меши/примитивы ==")
for mi, m in enumerate(gltf.get("meshes", [])):
    for pi, p in enumerate(m.get("primitives", [])):
        attrs = list(p.get("attributes", {}).keys())
        print(f"mesh {mi} prim {pi}: attrs={attrs} mat={p.get('material')} indices={p.get('indices')}")
        for a, acc_i in p["attributes"].items():
            acc = gltf["accessors"][acc_i]
            print(f"   {a}: {acc['type']} count={acc['count']}")
        acc = gltf["accessors"][p["indices"]]
        print(f"   indices: count={acc['count']} -> {acc['count']//3} треуг.")

print("== материалы ==")
for i, m in enumerate(gltf.get("materials", [])):
    print(i, json.dumps(m, ensure_ascii=False))

print("== текстуры/картинки ==")
for i, t in enumerate(gltf.get("textures", [])):
    print(i, t)
for i, im in enumerate(gltf.get("images", [])):
    print(i, im.get("name"), im.get("mimeType"))

print("== габарит POSITION ==")
for m in gltf.get("meshes", []):
    for p in m.get("primitives", []):
        acc = gltf["accessors"][p["attributes"]["POSITION"]]
        print("min", acc.get("min"), "max", acc.get("max"))
