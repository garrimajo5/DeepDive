#!/usr/bin/env python3
# Макет «Схема корабля: кегль второго плана до 10 sp» — пара «сейчас / макет» для issue ux (20.11.2026).
# Верх — реальный снимок shot.gd shema=door (1600x720), низ — макет 1:1 по константам ShipMap после правки.
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.abspath(__file__))
SHOT = os.path.join(ROOT, "..", "scratchpad", "raciya2000", "shema-1600.png")
OUT = os.path.join(ROOT, "shema-pair.png")

MPL = os.path.join(os.path.dirname(__import__("matplotlib").__file__), "mpl-data", "fonts", "ttf")
FONT = os.path.join(MPL, "DejaVuSans.ttf")

def fnt(px):
    return ImageFont.truetype(FONT, px)

# Палитра (MainMenu / ShipMap)
INK = "#D5E4E8"; SOFT = "#9AD9E8"; ACCENT = "#67DDEB"; DARK = "#0B1C24"; EDGE = "#32616D"; PANEL = "#12303C"
BG = "#0A141A"

K = 720.0 / 1080.0          # масштаб констант REF_H=1080 на экран H=720
W = 1600
CROP_Y0, CROP_Y1 = 450, 580  # полоса экрана: низ мостика, линейка, подписи люков
CROP_H = CROP_Y1 - CROP_Y0   # 130
H = 30 + CROP_H + 30 + CROP_H + 24 + 200 + 16

img = Image.new("RGB", (W, H), BG)
dr = ImageDraw.Draw(img)

def title(y, text):
    dr.text((16, y), text, font=fnt(20), fill=INK, anchor="lt")

# --- Сейчас: кадр из игры
title(4, "Сейчас — shot.gd shema=door, 1600×720: «5 м» 14 px (8,2 sp), «Люк закрыт» 16 px (9,0 sp)")
shot = Image.open(SHOT).convert("RGB")
img.paste(shot.crop((0, CROP_Y0, W, CROP_Y1)), (0, 34))

# --- Макет 1:1
MY0 = 34 + CROP_H + 30       # верх полосы макета
title(MY0 - 28, "Макет 1:1 — «5 м» и «Люк закрыт» 18 px при H = 720 = 10,1 sp; линейка ниже на 7 px (RULER_GAP 40 → 50)")

def sy(y):  # экранная y -> y картинки в полосе макета
    return MY0 + (y - CROP_Y0)

# фон макета — затемнённая сцена
for i in range(CROP_H):
    k = i / CROP_H
    dr.line([(0, MY0 + i), (W, MY0 + i)], fill=(int(0x0E + (0x0A - 0x0E) * k),
        int(0x1C + (0x14 - 0x1C) * k), int(0x24 + (0x1A - 0x24) * k)))

# Мостик: низ (заливка + контур). z −6…2 → x 300…566,7; низ на 513,3 экрана
BX0, BX1, BY1 = 300, 567, (520 + 250) * K
dr.rectangle([BX0, MY0, BX1, sy(BY1)], fill=PANEL, outline=EDGE, width=2)
# Лаборатория: низ на (520+200)·K = 480, x z 8…14 → 766…967
dr.rectangle([767, MY0, 967, sy(480)], fill=PANEL, outline=EDGE, width=2)
# (Машинное и трюм в этой полосе не видны: их низ выше CROP_Y0.)

# Линейка 5 м — после правки: y = (520 + 250 + 50)·K = 546,7 (было 540)
RX0, RX1, RY = 300, 300 + 5 * 50 * K, (520 + 250 + 50) * K
dr.line([(RX0, sy(RY)), (RX1, sy(RY))], fill=ACCENT, width=1)
for e in (RX0, RX1):
    dr.line([(e, sy(RY) - 8 * K), (e, sy(RY) + 8 * K)], fill=ACCENT, width=1)
dr.text(((RX0 + RX1) / 2, sy(RY) - 37 * K), "5 м", font=fnt(18), fill=SOFT, anchor="mt")

# Подписи закрытых люков z = 2, 14, 19,5: центр, верх глифов; плашка DARK
def door_label(z, top_screen):
    cx = (450 + (z + 6) * 50) * K
    w = 119.0   # 109 («Люк закрыт» @18 шрифтом игры) + 16·K
    dr.rectangle([cx - w / 2, sy(top_screen) - 6 * K, cx + w / 2, sy(top_screen) + 18 + 6 * K], fill=DARK)
    dr.text((cx, sy(top_screen)), "Люк закрыт", font=fnt(18), fill=INK, anchor="mt")

door_label(2.0, (520 + 250 + 30) * K)     # под мостиком
door_label(14.0, (520 + 200 + 30) * K)    # под лабораторией
door_label(19.5, (520 + 150 + 30) * K)    # под машинным

# --- Фрагменты ×2: «5 м» и «Люк закрыт» (сейчас | макет)
ZY = 34 + CROP_H + 30 + CROP_H + 24
title(ZY - 22, "Фрагменты ×2 — сейчас | макет")

def zoom(box, src_img, x):
    z = src_img.crop(box).resize(((box[2] - box[0]) * 2, (box[3] - box[1]) * 2), Image.LANCZOS)
    img.paste(z, (x, ZY + 8))
    dr.rectangle([x, ZY + 8, x + (box[2] - box[0]) * 2, ZY + 8 + (box[3] - box[1]) * 2], outline=EDGE, width=1)
    return (box[2] - box[0]) * 2

# «5 м»: экранная область (290, 505)–(480, 555); в макете те же экранные координаты со сдвигом MY0−CROP_Y0
ruler_box = (290, 505, 480, 555)
w1 = zoom(ruler_box, shot, 16)
moc = img.crop((0, MY0, W, MY0 + CROP_H))   # полоса макета в экранных координатах (y − CROP_Y0)
def moc_zoom(box, x):
    b = (box[0], box[1] - CROP_Y0, box[2], box[3] - CROP_Y0)
    z = moc.crop(b).resize(((box[2] - box[0]) * 2, (box[3] - box[1]) * 2), Image.LANCZOS)
    img.paste(z, (x, ZY + 8))
    dr.rectangle([x, ZY + 8, x + (box[2] - box[0]) * 2, ZY + 8 + (box[3] - box[1]) * 2], outline=EDGE, width=1)
    return (box[2] - box[0]) * 2

x = 16 + w1 + 16
x += moc_zoom(ruler_box, x) + 40
door_box = (505, 520, 630, 555)
x += zoom(door_box, shot, x) + 16
moc_zoom(door_box, x)

# подписи фрагментов (под рамками: «5 м» — высота 100, «Люк закрыт» — 70)
dr.text((16, ZY + 8 + 100 + 4), "«5 м»: 14 → 18 px, линейка ниже", font=fnt(14), fill=SOFT, anchor="lt")
dr.text((16 + w1 * 2 + 56, ZY + 8 + 70 + 4), "«Люк закрыт»: 16 → 18 px", font=fnt(14), fill=SOFT, anchor="lt")

img.save(OUT)
print("OK", OUT, img.size)
