# Детектор #2103: кадры с тёмным компактным объектом на светлом фоне (дно/вода).
# Делит кадр на ячейки 40x40; флагает ячейки заметно темнее среднего по кадру,
# у которых соседи светлые (объект на светлом фоне, а не тень/стена).
import os, sys
from PIL import Image
import numpy as np

d = "scratchpad/2103-kino-kino"
files = sorted(f for f in os.listdir(d) if f.endswith(".png"))
print(f"кадров: {len(files)}")
rows = []
for f in files:
    img = np.asarray(Image.open(os.path.join(d, f)).convert("L"), dtype=np.float32)
    h, w = img.shape
    gh, gw = h // 40, w // 40
    cell = img[: gh * 40, : gw * 40].reshape(gh, 40, gw, 40).mean(axis=(1, 3))
    mean = cell.mean()
    dark = cell < 0.45 * mean
    bright = cell > 1.1 * mean
    # тёмная ячейка с >=3 светлыми соседями (из 8)
    flagged = 0
    for y in range(1, gh - 1):
        for x in range(1, gw - 1):
            if not dark[y, x]:
                continue
            nb = bright[y-1:y+2, x-1:x+2].sum()
            if nb >= 3:
                flagged += 1
    rows.append((f, flagged, mean))
rows.sort(key=lambda r: -r[1])
print("топ кадров по числу флагов:")
for f, fl, m in rows[:15]:
    print(f"  {f}: флагов {fl}, средняя яркость {m:.1f}")
print("медиана флагов:", sorted(r[1] for r in rows)[len(rows)//2])
