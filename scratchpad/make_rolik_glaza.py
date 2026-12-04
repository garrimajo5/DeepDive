# Сборка ролика сдвинутого глаза (+0,5 м к порту) для #1788:
# 90 кадров scratchpad/m085e-kino -> GIF 10 к/с 1280x720,
# опорные PNG t=0..8 c и парные сравнения «штатный / сдвинутый» t=0 и t=2 с.
import os
import shutil

from PIL import Image

SRC = "scratchpad/m085e-kino"
SRC_REF = "scratchpad/m085r-kino"
OUT_GIF = "scratchpad/m085e-07-rolik-1280.gif"
KEY_DIR = "scratchpad/m085e-keys"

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
print(f"GIF: {OUT_GIF} — {os.path.getsize(OUT_GIF) / 1e6:.1f} МБ, кадров {len(imgs)}")

os.makedirs(KEY_DIR, exist_ok=True)
for t in (0, 10, 20, 30, 40, 50, 60, 80):
    dst = os.path.join(KEY_DIR, f"m085e-07-t{t // 10}s-1280.png")
    shutil.copyfile(os.path.join(SRC, f"{t:04d}.png"), dst)

# Парные сравнения: штатный глаз (верх) / сдвинутый +0,5 м (низ), 1280x1440
for t, name in ((0, "zahvat"), (20, "podem")):
    top = Image.open(os.path.join(SRC_REF, f"{t:04d}.png"))
    bot = Image.open(os.path.join(SRC, f"{t:04d}.png"))
    pair = Image.new("RGB", (1280, 1440))
    pair.paste(top, (0, 0))
    pair.paste(bot, (0, 720))
    out = os.path.join(KEY_DIR, f"m085-07-pair-{name}-1280.png")
    pair.save(out, optimize=True)
    print(out, os.path.getsize(out) // 1024, "КБ")
print("готово")
