# Разметка вершин гротовика: нога k по близости к оси «корень → стопа» (notes MOD-026), иначе тело.
# Отчёт: вершин и габарит по каждой ноге, проверка, что голова и низ купола не попали в ноги.
import json, struct, math

path = r"D:\AI\DeepDive\art\MOD-026-grotovik\grotovik.glb"
data = open(path, "rb").read()
ln = struct.unpack("<I", data[12:16])[0]
gltf = json.loads(data[20:20 + ln])
bin_off = 20 + ln
# BIN chunk
blen = struct.unpack("<I", data[bin_off:bin_off + 4])[0]
bin_data = data[bin_off + 8: bin_off + 8 + blen]

def acc_floats(i):
    acc = gltf["accessors"][i]
    bv = gltf["bufferViews"][acc["bufferView"]]
    off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    n = acc["count"]
    t = acc["type"]
    comp = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[t]
    out = []
    for k in range(n):
        vals = struct.unpack_from("<%df" % comp, bin_data, off + k * comp * 4)
        out.append(vals if comp > 1 else vals[0])
    return out

pos = [tuple(p) for p in acc_floats(gltf["meshes"][0]["primitives"][0]["attributes"]["POSITION"])]

# Порядок вида: 0..2 левый борт (−X) спереди назад, 3..5 правый (+X).
ROOTS = [(-1.431, 0.116, 1.449), (-1.704, 0.129, 0.266), (-1.422, 0.146, -1.263),
         (1.589, 0.119, 1.227), (1.733, 0.130, 0.260), (1.530, 0.131, -1.248)]
FEET = [(-1.931, -1.075, 2.183), (-2.578, -1.128, 0.060), (-2.029, -1.070, -1.978),
        (2.371, -1.134, 1.428), (2.606, -1.077, 0.088), (2.288, -1.131, -1.750)]
NAMES = ["левая передняя", "левая средняя", "левая задняя", "правая передняя", "правая средняя", "правая задняя"]

def axis_dist(p, a, b):
    ab = [b[j] - a[j] for j in range(3)]
    tt = sum((p[j] - a[j]) * ab[j] for j in range(3)) / sum(x * x for x in ab)
    tt = max(0.0, min(1.0, tt))
    q = [a[j] + ab[j] * tt for j in range(3)]
    return math.sqrt(sum((p[j] - q[j]) ** 2 for j in range(3)))

for LEG_TOP, LEG_D in [(0.25, 0.20), (0.30, 0.25), (0.20, 0.22)]:
    counts = [0] * 6
    body = 0
    head_leg = 0   # голова (z > 2.3, y < 0.6) в ногах?
    lo_body = 0    # вершины тела ниже y=-0.2, не в ногах (проверка низа купола)
    for p in pos:
        if p[1] < LEG_TOP:
            best, bd = -1, LEG_D
            for k in range(6):
                d = axis_dist(p, ROOTS[k], FEET[k])
                if d < bd:
                    bd, best = d, k
            if best >= 0:
                counts[best] += 1
                if p[2] > 2.3 and p[1] > -0.6:
                    head_leg += 1
                continue
        body += 1
        if p[1] < -0.2:
            lo_body += 1
    print(f"LEG_TOP={LEG_TOP} LEG_D={LEG_D}: ноги {counts} тело {body} (ниже -0.2: {lo_body}), голова в ногах: {head_leg}")

# габариты ног при LEG_TOP=0.25 LEG_D=0.20
print("\nгабариты ног (0.25/0.20):")
for k in range(6):
    pts = [p for p in pos if p[1] < 0.25 and axis_dist(p, ROOTS[k], FEET[k]) < 0.20]
    if pts:
        mn = [min(p[j] for p in pts) for j in range(3)]
        mx = [max(p[j] for p in pts) for j in range(3)]
        print(f"  {NAMES[k]}: {len(pts)} верш., y [{mn[1]:.2f}..{mx[1]:.2f}], x [{mn[0]:.2f}..{mx[0]:.2f}], z [{mn[2]:.2f}..{mx[2]:.2f}]")

# что за вершины тела ниже -0.2 и ближе 0.35 к оси, но дальше LEG_D — риск размытой границы
border = [p for p in pos if p[1] < 0.0 and min(axis_dist(p, ROOTS[k], FEET[k]) for k in range(6)) < 0.35
          and min(axis_dist(p, ROOTS[k], FEET[k]) for k in range(6)) >= 0.20]
print(f"\nпограничных (0.20..0.35 от оси, ниже 0): {len(border)}")
for p in border[:10]:
    print("  ", [round(v, 2) for v in p])
