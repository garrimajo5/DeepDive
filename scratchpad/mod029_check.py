# MOD-029 приёмка: разбор GLB + проверка критериев #2172 на камере E.
import json, struct, math
import numpy as np

GLB = r"D:\AI\mod029-check\art\MOD-029-energy-hand\energy-hand-r.glb"

# ---------- GLB ----------
with open(GLB, "rb") as f:
    data = f.read()
magic, ver, total = struct.unpack("<III", data[:12])
assert magic == 0x46546C67, "не GLB"
ln, ty = struct.unpack("<II", data[12:20])
gltf = json.loads(data[20:20 + ln].decode("utf-8"))
off = 20 + ln
bln, bty = struct.unpack("<II", data[off:off + 8])
binbuf = data[off + 8: off + 8 + bln]

def read_accessor(idx):
    a = gltf["accessors"][idx]
    bv = gltf["bufferViews"][a["bufferView"]]
    comp = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a["componentType"]]
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", 0)
    itemsize = np.dtype(comp).itemsize * ncomp
    if stride and stride != itemsize:
        raw = np.frombuffer(binbuf, dtype=np.uint8,
                            count=stride * a["count"] - (stride - itemsize), offset=start)
        arr = raw[: a["count"] * stride].reshape(a["count"], stride)[:, :itemsize].copy().view(comp).reshape(a["count"], ncomp)
    else:
        arr = np.frombuffer(binbuf, dtype=comp, count=a["count"] * ncomp, offset=start).reshape(a["count"], ncomp)
    return arr

meshes = gltf.get("meshes", [])
print("meshes:", len(meshes), "materials:", len(gltf.get("materials", [])))
total_tri = 0
positions_all = []
for m in meshes:
    for p in m["primitives"]:
        pos = read_accessor(p["attributes"]["POSITION"]).astype(np.float64)
        ind = read_accessor(p["indices"]).reshape(-1).astype(np.int64)
        total_tri += ind.size // 3
        positions_all.append((pos, ind))
print("triangles:", total_tri)
print("images:", [(i.get("mimeType"), i.get("name", "?")) for i in gltf.get("images", [])])
print("animations:", len(gltf.get("animations", [])), "skins:", len(gltf.get("skins", [])))
print("nodes:", [(n.get("name"), n.get("scale")) for n in gltf.get("nodes", [])])

# размеры картинок
from PIL import Image
import io
for i, img in enumerate(gltf.get("images", [])):
    bv = gltf["bufferViews"][img["bufferView"]]
    b = binbuf[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
    im = Image.open(io.BytesIO(b))
    print(f"image[{i}] {img.get('name')}: {im.size}")

# AABB
allpos = np.concatenate([p for p, _ in positions_all], axis=0)
print("AABB min:", allpos.min(0).round(4), "max:", allpos.max(0).round(4))
print("size:", (allpos.max(0) - allpos.min(0)).round(4))

# ---------- камера E ----------
E = np.array([-3.4976, 1.4541, -2.0])
yaw = math.radians(70.0)
pitch = math.radians(-32.0)
# Godot Basis.from_euler(pitch, yaw, 0) — порядок YXZ (yaw вокруг Y, затем pitch вокруг X)
cy, sy = math.cos(yaw), math.sin(yaw)
cx, sx = math.cos(pitch), math.sin(pitch)
Ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
Rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
B = Ry @ Rx   # мировые = B @ локальные
W, Hh = 2400.0, 1080.0
tan36 = math.tan(math.radians(36.0))
aspect = W / Hh

def project(p):
    cp = B.T @ (np.asarray(p, dtype=np.float64) - E)
    z = -cp[2]
    ndc_x = (cp[0] / z) / (tan36 * aspect)
    ndc_y = (cp[1] / z) / tan36
    return np.array([(ndc_x * 0.5 + 0.5) * W, (0.5 - ndc_y * 0.5) * Hh]), z

# ---------- CrewHands.energy ----------
ENERGY_POS = np.array([-4.9, 0.0, -2.0])
rot = math.radians(-90.0)
cr, sr = math.cos(rot), math.sin(rot)
Brot = np.array([[cr, 0, sr], [0, 1, 0], [-sr, 0, cr]])
SLIDER_X = [0.34, 0.17, 0.0, -0.17, -0.34]

def slider_y(share): return 0.72 + (1.28 - 0.72) * share
def slider_z(y): return -0.35 + 0.103 * (y - 0.75)
def knob(sx, share):
    y = slider_y(share)
    return ENERGY_POS + Brot @ np.array([sx, y, slider_z(y) - 0.03])

CRIT = {  # (sel_index, share) -> (px, py) из критериев #2172
    (2, 0.0): (984, 611), (2, 0.25): (969, 533), (2, 0.5): (952, 445), (2, 0.75): (933, 347), (2, 1.0): (912, 236),
    (1, 0.0): (872, 634), (1, 0.25): (850, 554), (1, 0.5): (825, 463), (1, 0.75): (797, 361), (1, 1.0): (764, 245),
    (3, 0.0): (1088, 590), (3, 0.25): (1079, 514), (3, 0.5): (1069, 429), (3, 0.75): (1058, 335), (3, 1.0): (1045, 228),
}
print("\n--- проверка проекций точек хвата ---")
maxerr = 0.0
for (sel, share), want in CRIT.items():
    px, z = project(knob(SLIDER_X[sel], share))
    err = max(abs(px[0] - want[0]), abs(px[1] - want[1]))
    maxerr = max(maxerr, err)
    flag = "OK" if err <= 3 else "РАСХОДИТСЯ"
    print(f"sel={sel} share={share}: got ({px[0]:.1f},{px[1]:.1f}) want {want}  err={err:.1f} {flag}")
print("max err:", round(maxerr, 2))
