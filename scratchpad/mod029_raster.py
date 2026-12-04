# MOD-029 приёмка, часть 2: растеризация силуэта руки на камере E в 15 положениях.
# Проверки #2172: площадь силуэта ≤ 648000 px; таблица (x 1660..2360, y 190..668) — 0 px;
# центры соседних рукояток открыты (в кружке r=6 px нет руки); эмиссии нет.
import json, struct, math
import numpy as np

GLB = r"D:\AI\mod029-check\art\MOD-029-energy-hand\energy-hand-r.glb"
with open(GLB, "rb") as f:
    data = f.read()
ln, ty = struct.unpack("<II", data[12:20])
gltf = json.loads(data[20:20 + ln].decode("utf-8"))
off = 20 + ln
bln, bty = struct.unpack("<II", data[off:off + 8])
binbuf = data[off + 8: off + 8 + bln]

def read_accessor(idx):
    a = gltf["accessors"][idx]
    bv = gltf["bufferViews"][a["bufferView"]]
    comp = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a["componentType"]]
    ncomp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", 0)
    itemsize = np.dtype(comp).itemsize * ncomp
    if stride and stride != itemsize:
        raw = np.frombuffer(binbuf, dtype=np.uint8, count=stride * a["count"], offset=start)
        arr = raw.reshape(a["count"], stride)[:, :itemsize].copy().view(comp).reshape(a["count"], ncomp)
    else:
        arr = np.frombuffer(binbuf, dtype=comp, count=a["count"] * ncomp, offset=start).reshape(a["count"], ncomp)
    return arr

mat = gltf["materials"][0]
print("material:", json.dumps({k: v for k, v in mat.items() if k != "name"}, ensure_ascii=False)[:400])
print("emissive:", mat.get("emissiveFactor", [0, 0, 0]), "emissiveTexture:", "emissiveTexture" in mat)

prim = gltf["meshes"][0]["primitives"][0]
POS = read_accessor(prim["attributes"]["POSITION"]).astype(np.float64)
IDX = read_accessor(prim["indices"]).reshape(-1, 3).astype(np.int64)

E = np.array([-3.4976, 1.4541, -2.0])
yaw, pitch = math.radians(70.0), math.radians(-32.0)
cy, sy = math.cos(yaw), math.sin(yaw)
cx, sx = math.cos(pitch), math.sin(pitch)
B = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
W, Hh = 2400, 1080
tan36 = math.tan(math.radians(36.0)); aspect = W / Hh

def project_pts(p):
    cp = (p - E) @ B
    z = -cp[:, 2]
    ok = z > 0.01
    px = np.full((len(p), 2), np.nan)
    px[ok, 0] = ((cp[ok, 0] / z[ok]) / (tan36 * aspect) * 0.5 + 0.5) * W
    px[ok, 1] = (0.5 - (cp[ok, 1] / z[ok]) / tan36 * 0.5) * Hh
    return px

ENERGY_POS = np.array([-4.9, 0.0, -2.0])
r90 = math.radians(-90.0)
cr, sr = math.cos(r90), math.sin(r90)
Brot = np.array([[cr, 0, sr], [0, 1, 0], [-sr, 0, cr]])
SLIDER_X = [0.34, 0.17, 0.0, -0.17, -0.34]
def knob(sx_, share):
    y = 0.72 + 0.56 * share
    return ENERGY_POS + Brot @ np.array([sx_, y, -0.35 + 0.103 * (y - 0.75) - 0.03])

TABLE = (1660, 2360, 190, 668)  # x0,x1,y0,y1
NEIGHBOR_R = 6  # px кружок вокруг центра соседней рукоятки

def raster(tris_px):
    """маска 1080x2400 bool по 2D-треугольникам (без z, для силуэта достаточно)"""
    mask = np.zeros((Hh, W), dtype=bool)
    for t in t_px:
        if np.isnan(t).any():
            continue
        x0 = max(int(math.floor(t[:, 0].min())), 0); x1 = min(int(math.ceil(t[:, 0].max())), W - 1)
        y0 = max(int(math.floor(t[:, 1].min())), 0); y1 = min(int(math.ceil(t[:, 1].max())), Hh - 1)
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        a, b, c = t[0], t[1], t[2]
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        l1 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / d
        l2 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / d
        l3 = 1.0 - l1 - l2
        sub = (l1 >= 0) & (l2 >= 0) & (l3 >= 0)
        mask[y0:y1 + 1, x0:x1 + 1] |= sub
    return mask

print("\nsel share | area_px | таблица px | соседи закрыты | верх y<285 px")
all_ok = True
for sel in (2, 1, 3):
    for share in (0.0, 0.25, 0.5, 0.75, 1.0):
        origin = knob(SLIDER_X[sel], share)
        world = POS + origin
        px = project_pts(world)
        t_px = px[IDX]
        mask = raster(t_px)
        area = int(mask.sum())
        tsub = mask[TABLE[2]:TABLE[3] + 1, TABLE[0]:TABLE[1] + 1]
        tpx = int(tsub.sum())
        # соседние центры (те же доля, соседние пазы по x)
        closed = 0
        for nsx in (0.34, 0.17, 0.0, -0.17, -0.34):
            if abs(nsx - SLIDER_X[sel]) < 1e-9:
                continue
            npx, _ = project_pts(knob(nsx, share).reshape(1, 3))[0] if False else (None, None)
            p2 = project_pts(knob(nsx, share).reshape(1, 3))[0]
            xi, yi = int(round(p2[0])), int(round(p2[1]))
            if 0 <= xi < W and 0 <= yi < Hh:
                win = mask[max(0, yi - NEIGHBOR_R):yi + NEIGHBOR_R + 1, max(0, xi - NEIGHBOR_R):xi + NEIGHBOR_R + 1]
                if win.any():
                    closed += 1
        up = int(mask[0:285, :].sum())
        ok = area <= 648000 and tpx == 0 and closed == 0
        all_ok &= ok
        print(f"sel={sel} share={share:<4} | {area:>7} | {tpx} | {closed} | {up}  {'OK' if ok else 'FAIL'}")
print("\nИТОГ:", "все 15 позиций проходят" if all_ok else "ЕСТЬ НАРУШЕНИЯ")
