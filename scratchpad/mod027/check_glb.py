# Сверка GLB MOD-027 с заказом #2161 (чек-лист приёмки потока Б)
import json, struct, sys

path = sys.argv[1]
with open(path, "rb") as f:
    data = f.read()

assert data[:4] == b"glTF", "не GLB"
length = struct.unpack("<I", data[8:12])[0]
assert length == len(data), f"длина в заголовке {length} != файлу {len(data)}"

off = 12
gltf = None
binchunk = None
while off < len(data):
    clen, ctype = struct.unpack("<II", data[off:off+8])
    chunk = data[off+8:off+8+clen]
    if ctype == 0x4E4F534A:
        gltf = json.loads(chunk)
    elif ctype == 0x004E4942:
        binchunk = chunk
    off += 8 + clen

def accessor(idx):
    a = gltf["accessors"][idx]
    bv = gltf["bufferViews"][a["bufferView"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    ncomp = {"SCALAR":1, "VEC2":2, "VEC3":3, "VEC4":4}[a["type"]]
    ctype = a["componentType"]
    fmt = {5120:"b",5121:"B",5122:"h",5123:"H",5125:"I",5126:"f"}[ctype]
    sz = struct.calcsize(fmt)
    out = []
    stride = bv.get("byteStride") or ncomp*sz
    for i in range(a["count"]):
        o = start + i*stride
        out.append(struct.unpack("<"+"%d"%ncomp+fmt, binchunk[o:o+ncomp*sz]))
    return out, a

print("=== Сводка GLB ===")
print("узлов:", len(gltf.get("nodes", [])), "| мешей:", len(gltf.get("meshes", [])),
      "| материалов:", len(gltf.get("materials", [])), "| текстур:", len(gltf.get("images", [])))
print("скелет:", "skins" in gltf, "| анимации:", len(gltf.get("animations", [])))

total_tris = 0
mesh_reports = []
for mi, mesh in enumerate(gltf.get("meshes", [])):
    tris = 0
    for prim in mesh["primitives"]:
        if "indices" in prim:
            _, a = accessor(prim["indices"])
            tris += a["count"] // 3
    total_tris += tris
    mesh_reports.append((mi, mesh.get("name", "?"), tris))
print("\n=== Треугольники по мешам ===")
for mi, name, tris in mesh_reports:
    print(f"  mesh {mi} '{name}': {tris}")
print("ИТОГО:", total_tris, "(бюджет <= 4000)")

# Габариты по POSITION min/max всех примитивов с учётом трансформов узлов
import math
def node_world(idx, parent=( [1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1] )):
    n = gltf["nodes"][idx]
    if "matrix" in n:
        m = n["matrix"]
        local = [[m[0],m[4],m[8],m[12]],[m[1],m[5],m[9],m[13]],[m[2],m[6],m[10],m[14]],[m[3],m[7],m[11],m[15]]]
    else:
        t = n.get("translation",[0,0,0]); r = n.get("rotation",[0,0,0,1]); s = n.get("scale",[1,1,1])
        x,y,z,w = r
        R = [[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
             [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
             [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]
        local = [[R[i][j]*s[j] for j in range(3)]+[t[i]] for i in range(3)]+[[0,0,0,1]]
    def mul(A,B):
        return [[sum(A[i][k]*B[k][j] for k in range(4)) for j in range(4)] for i in range(4)]
    world = mul(parent, local)
    return world

def transform(p, m):
    return tuple(m[i][0]*p[0]+m[i][1]*p[1]+m[i][2]*p[2]+m[i][3] for i in range(3))

scene = gltf["scenes"][gltf.get("scene",0)]
allmin = [1e9]*3; allmax = [-1e9]*3
per_node_bounds = {}
def walk(idx, parent):
    n = gltf["nodes"][idx]
    world = node_world(idx, parent)
    name = n.get("name","?")
    if "mesh" in n:
        mesh = gltf["meshes"][n["mesh"]]
        nmin=[1e9]*3; nmax=[-1e9]*3
        for prim in mesh["primitives"]:
            pa = gltf["accessors"][prim["attributes"]["POSITION"]]
            # min/max из аксессора (обязаны быть в glTF для POSITION)
            mn, mx = pa.get("min"), pa.get("max")
            if mn and mx:
                # 8 углов AABB через трансформ
                for cx in (mn[0],mx[0]):
                    for cy in (mn[1],mx[1]):
                        for cz in (mn[2],mx[2]):
                            p = transform((cx,cy,cz), world)
                            for i in range(3):
                                nmin[i]=min(nmin[i],p[i]); nmax[i]=max(nmax[i],p[i])
                                allmin[i]=min(allmin[i],p[i]); allmax[i]=max(allmax[i],p[i])
        per_node_bounds[name] = (nmin, nmax)
    for c in n.get("children", []):
        walk(c, world)

ident = [[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]]
for root in scene["nodes"]:
    walk(root, ident)

print("\n=== Габарит модели (мир) ===")
print("X: %.3f .. %.3f (ширина %.3f)" % (allmin[0], allmax[0], allmax[0]-allmin[0]))
print("Y: %.3f .. %.3f (высота %.3f)" % (allmin[1], allmax[1], allmax[1]-allmin[1]))
print("Z: %.3f .. %.3f (длина %.3f)" % (allmin[2], allmax[2], allmax[2]-allmin[2]))

print("\n=== Узлы и их рамки ===")
for name,(mn,mx) in per_node_bounds.items():
    print(f"  '{name}': x [{mn[0]:+.3f},{mx[0]:+.3f}] y [{mn[1]:+.3f},{mx[1]:+.3f}] z [{mn[2]:+.3f},{mx[2]:+.3f}]")

print("\n=== Материалы ===")
for i, m in enumerate(gltf.get("materials", [])):
    pbr = m.get("pbrMetallicRoughness", {})
    em = m.get("emissiveFactor", [0,0,0])
    def hexof(c):
        return "#%02X%02X%02X" % tuple(round(v*255) for v in c[:3])
    print(f"  [{i}] '{m.get('name','?')}' base={pbr.get('baseColorFactor','(текстура)')}"
          f" metal={pbr.get('metallicFactor',1)} rough={pbr.get('roughnessFactor',1)}"
          f" emissive={em} ({hexof(em) if any(em) else 'нет'})"
          f" emissiveTex={'да' if 'emissiveTexture' in m else 'нет'}")

print("\n=== Имена узлов ===")
for i, n in enumerate(gltf.get("nodes", [])):
    print(f"  {i}: '{n.get('name','?')}' mesh={n.get('mesh','-')} children={n.get('children',[])}")
