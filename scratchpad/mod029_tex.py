# MOD-029, часть 3: текстура цвета руки против принятой текстуры экипажа (манжета/ткань/перчатка).
import json, struct, io
import numpy as np
from PIL import Image

GLB = r"D:\AI\mod029-check\art\MOD-029-energy-hand\energy-hand-r.glb"
CREW = r"D:\AI\mod029-check\models\ekipazh-zhenshchina_ekipazh-zhenshchina-color.png"

with open(GLB, "rb") as f:
    data = f.read()
ln, ty = struct.unpack("<II", data[12:20])
gltf = json.loads(data[20:20 + ln].decode("utf-8"))
off = 20 + ln
bln, bty = struct.unpack("<II", data[off:off + 8])
binbuf = data[off + 8: off + 8 + bln]

img_meta = [i for i in gltf["images"] if i.get("name") == "energy-hand-color"][0]
bv = gltf["bufferViews"][img_meta["bufferView"]]
b = binbuf[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
hand = Image.open(io.BytesIO(b)).convert("RGB")
crew = Image.open(CREW).convert("RGB")
print("hand:", hand.size, "crew:", crew.size)

ha = np.asarray(hand, dtype=np.float64).reshape(-1, 3)
ca = np.asarray(crew, dtype=np.float64).reshape(-1, 3)
# только непустые (не тёмный фон) пиксели
hs = ha[ha.sum(1) > 60]
cs = ca[ca.sum(1) > 60]
print("hand mean RGB:", hs.mean(0).round(1), "crew mean RGB:", cs.mean(0).round(1))

# сравнение гистограмм по 16 корзинам на канал
def hist(a):
    h, _ = np.histogramdd(a, bins=16, range=[(0, 256)] * 3)
    return h / h.sum()
hh, ch = hist(hs), hist(cs)
inter = np.minimum(hh, ch).sum()
print("пересечение гистограмм (0..1):", round(float(inter), 3))

# миниатюры рядом для визуальной сверки
side = Image.new("RGB", (512, 256), (24, 32, 40))
side.paste(hand.resize((256, 256)), (0, 0))
side.paste(crew.resize((256, 256)), (256, 0))
side.save(r"D:\AI\DeepDive\scratchpad\mod029_tex_compare.png")
print("saved scratchpad/mod029_tex_compare.png")
