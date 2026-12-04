import json, struct, sys, math

path = sys.argv[1]
data = open(path, "rb").read()
length = struct.unpack("<I", data[8:12])[0]
off = 12
gltf = None
binchunk = None
while off < length:
    clen, ctype = struct.unpack("<II", data[off:off+8])
    chunk = data[off+8:off+8+clen]
    if ctype == 0x4E4F534A:
        gltf = json.loads(chunk.decode("utf-8"))
    elif ctype == 0x004E4942:
        binchunk = chunk
    off += 8 + clen

def read_vec3(ai):
    acc = gltf["accessors"][ai]
    bv = gltf["bufferViews"][acc["bufferView"]]
    start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = bv.get("byteStride") or 12
    out = []
    for i in range(acc["count"]):
        o = start + i * stride
        out.append(struct.unpack_from("<fff", binchunk, o))
    return out

CHAINS = [
    [(-0.139, 0.288, 0.409), (-0.251, 0.304, 0.535), (-0.325, 0.239, 0.644), (-0.348, 0.080, 0.770), (-0.671, 0, 0.833)],
    [(-0.185, 0.283, 0.350), (-0.360, 0.299, 0.384), (-0.630, 0.187, 0.443), (-0.830, 0.071, 0.485), (-0.993, 0, 0.526)],
    [(-0.189, 0.258, 0.195), (-0.431, 0.297, 0.229), (-0.690, 0.186, 0.221), (-0.860, 0.079, 0.195), (-0.939, 0, 0.033)],
    [(-0.189, 0.221, 0.087), (-0.411, 0.302, 0.050), (-0.608, 0.257, -0.004), (-0.720, 0.124, -0.097), (-0.681, 0, -0.268)],
    [(0.139, 0.288, 0.409), (0.251, 0.304, 0.535), (0.325, 0.239, 0.644), (0.348, 0.080, 0.770), (0.671, 0, 0.832)],
    [(0.185, 0.283, 0.350), (0.360, 0.299, 0.384), (0.630, 0.187, 0.443), (0.830, 0.071, 0.485), (0.993, 0, 0.526)],
    [(0.189, 0.257, 0.195), (0.431, 0.299, 0.229), (0.690, 0.185, 0.221), (0.860, 0.078, 0.195), (0.933, 0, 0.033)],
    [(0.189, 0.221, 0.087), (0.411, 0.303, 0.050), (0.608, 0.257, -0.004), (0.720, 0.124, -0.097), (0.681, 0, -0.268)],
]
MANTLE_C = (0.0, 0.39, 0.03)
MANTLE_S = (0.355, 0.26, 0.53)

def seg_dist_u(p, chain):
    best = 1e9; best_u = 0.0; total = 0.0; lens = []
    for i in range(len(chain) - 1):
        a, b = chain[i], chain[i+1]
        l = math.dist(a, b); lens.append(l); total += l
    acc = 0.0
    for i in range(len(chain) - 1):
        a, b = chain[i], chain[i+1]
        ab = [b[k]-a[k] for k in range(3)]
        ll = sum(x*x for x in ab)
        t = max(0.0, min(1.0, sum((p[k]-a[k])*ab[k] for k in range(3)) / ll))
        q = [a[k]+ab[k]*t for k in range(3)]
        d = math.dist(p, q)
        if d < best:
            best = d; best_u = (acc + lens[i]*t) / total
        acc += lens[i]
    return best, best_u

def mantle_d(p):
    return math.sqrt(sum(((p[k]-MANTLE_C[k])/MANTLE_S[k])**2 for k in range(3)))

prim = gltf["meshes"][0]["primitives"][0]
verts = read_vec3(prim["attributes"]["POSITION"])

# stats: distance to nearest chain for verts outside mantle (d>1) and inside
hist = {}
per_arm = [0]*8
per_arm_tip = [0]*8
mantle_verts = 0
for p in verts:
    md = mantle_d(p)
    if md < 1.0:
        mantle_verts += 1
        continue
    best = 1e9; bi = -1; bu = 0.0
    for ai, ch in enumerate(CHAINS):
        d, u = seg_dist_u(p, ch)
        if d < best:
            best = d; bi = ai; bu = u
    b = round(best, 2)
    hist[b] = hist.get(b, 0) + 1
    if best <= 0.16:
        per_arm[bi] += 1
        if bu > 0.9:
            per_arm_tip[bi] += 1

print("verts total:", len(verts), "inside mantle ellipsoid:", mantle_verts)
print("dist-to-chain histogram (outside mantle):")
for k in sorted(hist):
    print(f"  {k:.2f}: {hist[k]}")
print("per-arm verts (d<=0.16):", per_arm)
print("per-arm tip verts (u>0.9):", per_arm_tip)

# weight profile check: how many verts get w>0.5 with D_IN=0.05, D_OUT=0.16
def smooth(a, b, x):
    t = max(0.0, min(1.0, (x-a)/(b-a)))
    return t*t*(3-2*t)
w05 = 0
for p in verts:
    if mantle_d(p) < 1.0:
        continue
    best = min(seg_dist_u(p, ch)[0] for ch in CHAINS)
    if 1.0 - smooth(0.05, 0.16, best) > 0.5:
        w05 += 1
print("verts with w>0.5 (D_IN=0.05, D_OUT=0.16):", w05)

# arm tip positions after reach scaling (for test design): farthest vert per arm u>0.85
tips = [None]*8
for p in verts:
    if mantle_d(p) < 1.0:
        continue
    best = 1e9; bi = -1; bu = 0.0
    for ai, ch in enumerate(CHAINS):
        d, u = seg_dist_u(p, ch)
        if d < best:
            best = d; bi = ai; bu = u
    if best <= 0.16 and bu > 0.85:
        root = CHAINS[bi][0]
        r = math.dist((p[0], p[2]), (root[0], root[2]))
        if tips[bi] is None or r > tips[bi][0]:
            tips[bi] = (r, p)
for i, tp in enumerate(tips):
    print(f"arm {i}: max horizontal extent from root = {tp[0]:.3f} at {tp[1] if tp else None}")
