# -*- coding: utf-8 -*-
# Приёмка MOD-031: чек-лист сверки GLB Python-разбором (правило #1350, 26.11)
import json, struct, sys

def parse_glb(path):
    with open(path, "rb") as f:
        data = f.read()
    magic, ver, length = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67, "не GLB"
    off = 12
    gltf = None
    bin_chunk = b""
    while off < length:
        clen, ctype = struct.unpack_from("<II", data, off)
        off += 8
        chunk = data[off:off + clen]
        off += clen
        if ctype == 0x4E4F534A:
            gltf = json.loads(chunk.decode("utf-8"))
        elif ctype == 0x004E4942:
            bin_chunk = chunk
    return gltf, bin_chunk

def accessor_data(gltf, bin_chunk, idx):
    acc = gltf["accessors"][idx]
    bv = gltf["bufferViews"][acc["bufferView"]]
    comp_size = {5120:1,5121:1,5122:2,5123:2,5125:4,5126:4}[acc["componentType"]]
    ncomp = {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[acc["type"]]
    fmt = {5123:"H",5125:"I",5126:"f"}[acc["componentType"]]
    start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = bv.get("byteStride", comp_size * ncomp)
    out = []
    for i in range(acc["count"]):
        o = start + i * stride
        vals = struct.unpack_from("<" + fmt * ncomp, bin_chunk, o)
        out.append(vals)
    return out

def image_size(bin_chunk, gltf, img_idx):
    img = gltf["images"][img_idx]
    bv = gltf["bufferViews"][img["bufferView"]]
    start = bv.get("byteOffset", 0)
    raw = bin_chunk[start:start + bv["byteLength"]]
    if raw[:8] == b"\x89PNG\r\n\x1a\n":
        w, h = struct.unpack_from(">II", raw, 16)
        return "PNG %dx%d" % (w, h)
    if raw[:2] == b"\xff\xd8":
        i = 2
        while i < len(raw) - 9:
            if raw[i] != 0xFF:
                i += 1; continue
            marker = raw[i + 1]
            if marker in (0xC0, 0xC1, 0xC2):
                h, w = struct.unpack_from(">HH", raw, i + 5)
                return "JPEG %dx%d" % (w, h)
            ln = struct.unpack_from(">H", raw, i + 2)[0]
            i += 2 + ln
        return "JPEG ?"
    return "unknown"

def hexc(rgb):
    return "#%02X%02X%02X" % tuple(round(c * 255) for c in rgb[:3])

def report(path, budget_tri, expect_len_z=None):
    print("=" * 70)
    print(path)
    gltf, bin_chunk = parse_glb(path)
    print("glTF:", gltf["asset"].get("version"))
    print("узлов:", len(gltf.get("nodes", [])), "| сеток:", len(gltf.get("meshes", [])),
          "| материалов:", len(gltf.get("materials", [])), "| скинов:", len(gltf.get("skins", [])),
          "| анимаций:", len(gltf.get("animations", [])))
    for n in gltf.get("nodes", []):
        print("  узел '%s': scale=%s translation=%s" % (n.get("name"), n.get("scale", [1,1,1]), n.get("translation", [0,0,0])))
    mesh = gltf["meshes"][0]
    print("примитивов в сетке:", len(mesh["primitives"]))
    tri_total = 0
    for p in mesh["primitives"]:
        pos = gltf["accessors"][p["attributes"]["POSITION"]]
        n_tri = 0
        if "indices" in p:
            ind_acc = gltf["accessors"][p["indices"]]
            n_tri = ind_acc["count"] // 3
            real_indices = True
        else:
            n_tri = pos["count"] // 3
            real_indices = False
        tri_total += n_tri
        print("  примитив: вершин %d, треугольников %d, индексы %s" % (pos["count"], n_tri, "есть" if real_indices else "НЕТ"))
        print("  POSITION min:", [round(v, 4) for v in pos["min"]])
        print("  POSITION max:", [round(v, 4) for v in pos["max"]])
        dims = [pos["max"][i] - pos["min"][i] for i in range(3)]
        print("  габарит X×Y×Z: %.3f × %.3f × %.3f м" % tuple(dims))
        center = [(pos["max"][i] + pos["min"][i]) / 2 for i in range(3)]
        print("  центр AABB:", [round(v, 4) for v in center])
        if expect_len_z:
            ok = abs(dims[2] - expect_len_z) < 0.02
            print("  длина по Z %.3f (заказ %.2f) — %s" % (dims[2], expect_len_z, "ок" if ok else "МИМО"))
    print("  ТРЕУГОЛЬНИКОВ ВСЕГО: %d (бюджет ≤ %d) — %s" % (tri_total, budget_tri, "ок" if tri_total <= budget_tri else "ПРЕВЫШЕН"))
    for mi, m in enumerate(gltf.get("materials", [])):
        pbr = m.get("pbrMetallicRoughness", {})
        print("  материал %d '%s':" % (mi, m.get("name")))
        print("    baseColorFactor:", hexc(pbr["baseColorFactor"]) if "baseColorFactor" in pbr else None,
              "| baseColorTexture:", "есть" if "baseColorTexture" in pbr else "нет")
        print("    metallic:", pbr.get("metallicFactor"), "| roughness:", pbr.get("roughnessFactor"))
        print("    emissiveFactor:", hexc(m["emissiveFactor"]) if "emissiveFactor" in m else None,
              "| emissiveTexture:", "есть" if "emissiveTexture" in m else "нет")
        print("    alphaMode:", m.get("alphaMode", "OPAQUE"))
    for ii, img in enumerate(gltf.get("images", [])):
        print("  карта %d '%s': %s (%s)" % (ii, img.get("name"), image_size(bin_chunk, gltf, ii), img.get("mimeType")))

report("scratchpad/mod031/svetlyak.glb", 150, expect_len_z=0.70)
report("scratchpad/mod031/ognevka.glb", 100)
