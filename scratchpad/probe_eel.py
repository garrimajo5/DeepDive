import json, struct, sys

path = "models/stekloust.glb"
data = open(path, "rb").read()
assert data[:4] == b"glTF"
jlen = struct.unpack("<I", data[12:16])[0]
gltf = json.loads(data[20:20+jlen])
# бинарный чанк
off = 20 + jlen
blen = struct.unpack("<I", data[off:off+4])[0]
bin_ = data[off+8:off+8+blen]

def accessor_floats(idx):
    a = gltf["accessors"][idx]
    bv = gltf["bufferViews"][a["bufferView"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    n = a["count"]
    ncomp = {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]
    stride = bv.get("byteStride", 4*ncomp)
    out = []
    for i in range(n):
        o = start + i*stride
        out.append(struct.unpack_from("<%df" % ncomp, bin_, o))
    return out

for mi, mesh in enumerate(gltf["meshes"]):
    for pi, prim in enumerate(mesh["primitives"]):
        pos = accessor_floats(prim["attributes"]["POSITION"])
        xs=[p[0] for p in pos]; ys=[p[1] for p in pos]; zs=[p[2] for p in pos]
        print("mesh %d prim %d (%s): verts %d, x [%.3f, %.3f], y [%.3f, %.3f], z [%.3f, %.3f]" % (
            mi, pi, mesh.get("name","?"), len(pos), min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)))
        # чаша присоски: z >= -0.176
        cup = [p for p in pos if p[2] >= -0.176]
        if cup:
            r = max((p[0]**2+p[1]**2)**0.5 for p in cup)
            cy = [p[1] for p in cup]
            print("   чаша присоски: verts %d, max радиус %.3f, y [%.3f, %.3f]" % (len(cup), r, min(cy), max(cy)))
        # тело без чаши — макс радиус
        body = [p for p in pos if p[2] < -0.176]
        if body:
            r = max((p[0]**2+p[1]**2)**0.5 for p in body)
            print("   тело: max радиус %.3f" % r)
