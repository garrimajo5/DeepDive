# Сборка исходного ролика 1280x720 для #1788: 90 кадров scratchpad/m085r-kino -> GIF 10 к/с
# + ключевые кадры t=0,1,2,3,4,5,6,8 с для покадрового разбора (PNG как есть, < 900 КБ).
import glob
import os
import shutil
import sys

from PIL import Image

SRC = "scratchpad/m085r-kino"
OUT_GIF = "scratchpad/m085-07-rolik-1280.gif"
KEY_DIR = "scratchpad/m085r-keys"

frames = sorted(f for f in os.listdir(SRC) if f.endswith(".png"))
assert len(frames) == 90, f"ожидалось 90 кадров, есть {len(frames)}"

imgs = []
for f in frames:
    im = Image.open(os.path.join(SRC, f)).convert("P", palette=Image.ADAPTIVE, colors=256)
    imgs.append(im)

imgs[0].save(
    OUT_GIF,
    save_all=True,
    append_images=imgs[1:],
    duration=100,
    loop=0,
    optimize=True,
)
size_mb = os.path.getsize(OUT_GIF) / 1e6
print(f"GIF: {OUT_GIF} — {size_mb:.1f} МБ, кадров {len(imgs)}")

os.makedirs(KEY_DIR, exist_ok=True)
for t in (0, 10, 20, 30, 40, 50, 60, 80):
    src = os.path.join(SRC, f"{t:04d}.png")
    dst = os.path.join(KEY_DIR, f"m085-07-t{t // 10}s-1280.png")
    shutil.copyfile(src, dst)
    print(dst, os.path.getsize(dst) // 1024, "КБ")
