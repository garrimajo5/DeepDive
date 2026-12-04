# -*- coding: utf-8 -*-
"""Приёмка MOD-028: разбор GLB — габариты, треугольники, материалы, узлы."""
import json, struct, sys

def load_glb(path):
    with open(path, "rb") as f:
        data = f.read()
    magic, ver, length = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67, "не GLB"
    clen, ctype = struct.unpack_from("<II", data, 12)
    js = json.loads(data[20:20 + clen].decode("utf-8"))
    return js

def report(path):
    js = load_glb(path)
    print("=" * 70)
    print(path)
    print("glTF:", js.get("asset", {}).get("version"))
    # Треугольники по индексам
    tris = 0
    for m in js.get("meshes", []):
        for p in m.get("primitives", []):
            if "indices" in p:
                tris += js["accessors"][p["indices"]]["count"] // 3
            elif "POSITION" in p.get("attributes", {}):
                tris += js["accessors"][p["attributes"]["POSITION"]]["count"] // 3
    print("треугольников:", tris)
    # Габариты по min/max позиций (без учёта трансформов узлов — проверить единичный масштаб)
    mn = [1e9] * 3; mx = [-1e9] * 3
    for m in js.get("meshes", []):
        for p in m.get("primitives", []):
            ai = p.get("attributes", {}).get("POSITION")
            if ai is None: continue
            a = js["accessors"][ai]
            if "min" in a and "max" in a:
                for i in range(3):
                    mn[i] = min(mn[i], a["min"][i]); mx[i] = max(mx[i], a["max"][i])
    print("bbox min:", [round(v, 3) for v in mn])
    print("bbox max:", [round(v, 3) for v in mx])
    print("размер X x Y x Z:", [round(mx[i] - mn[i], 3) for i in range(3)])
    # Узлы
    print("узлы (%d):" % len(js.get("nodes", [])))
    for n in js.get("nodes", []):
        t = []
        if "translation" in n: t.append("t=" + str([round(v, 3) for v in n["translation"]]))
        if "scale" in n: t.append("s=" + str([round(v, 4) for v in n["scale"]]))
        print("  -", n.get("name", "?"), ("mesh" if "mesh" in n else ""), " ".join(t))
    # Материалы
    print("материалы (%d):" % len(js.get("materials", [])))
    for mt in js.get("materials", []):
        pbr = mt.get("pbrMetallicRoughness", {})
        ef = mt.get("emissiveFactor")
        flags = []
        if "normalTexture" in mt: flags.append("normal")
        if "occlusionTexture" in mt: flags.append("AO")
        if "metallicRoughnessTexture" in pbr: flags.append("MR-tex")
        if "baseColorTexture" in pbr: flags.append("color-tex")
        bcf = pbr.get("baseColorFactor")
        print("  -", mt.get("name", "?"),
              "| emissive:", ([round(v, 3) for v in ef] if ef else None),
              "| base:", ([round(v, 3) for v in bcf] if bcf else None),
              "| rough:", pbr.get("roughnessFactor"), "metal:", pbr.get("metallicFactor"),
              "|", ",".join(flags))
    print("текстур:", len(js.get("textures", [])), "изображений:", len(js.get("images", [])))

for p in sys.argv[1:]:
    report(p)
