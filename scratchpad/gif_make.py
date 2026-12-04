#!/usr/bin/env python3
"""Сборка GIF из кадров <dir>/NNNN.png (Pillow): даунскейл до заданной ширины, одна палитра на кадр,
реальная скорость (fps). Размер печатается."""
import os
import sys
from PIL import Image

src, out, width, fps = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
names = sorted(n for n in os.listdir(src) if n.endswith(".png"))
frames = []
for n in names:
    im = Image.open(os.path.join(src, n)).convert("RGB")
    if im.width > width:
        im = im.resize((width, int(im.height * width / im.width)), Image.LANCZOS)
    frames.append(im)
frames[0].save(out, save_all=True, append_images=frames[1:], duration=int(1000 / fps),
               loop=0, optimize=True)
print("GIF", out, len(frames), "кадров,", frames[0].size, "%.1f МБ" % (os.path.getsize(out) / 1e6))
