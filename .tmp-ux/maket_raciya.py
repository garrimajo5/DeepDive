#!/usr/bin/env python3
# Макет «Рация: кегль второго плана до 10 sp» — пара «сейчас / макет» для issue ux (18.11.2026).
# Левая часть — реальный снимок shot.gd raciya=wall (1600x720), правая — отрисовка 1:1 по константам Radio.
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.abspath(__file__))
SHOT = os.path.join(ROOT, "raciya-wall-1600.png")
OUT = os.path.join(ROOT, "raciya-pair.png")

MPL = os.path.join(os.path.dirname(__import__("matplotlib").__file__), "mpl-data", "fonts", "ttf")
FONT = os.path.join(MPL, "DejaVuSans.ttf")
FONT_B = os.path.join(MPL, "DejaVuSans-Bold.ttf")

def fnt(px, bold=False):
    return ImageFont.truetype(FONT_B if bold else FONT, px)

# Палитра UiStyle / radio_panel
TEXT = "#D5E4E8"; DIM = "#9AD9E8"; OFF = "#6E909A"; ACCENT = "#67DDEB"; DARK = "#0B1C24"; EDGE = "#32616D"
BG = "#10181D"

S = 720.0 / 1080.0  # масштаб констант REF_H=1080 на экран H=720
W, H = 1600, 760
CROP_Y0, CROP_Y1 = 130, 340           # полоса экрана в снимке и макете
CROP_H = CROP_Y1 - CROP_Y0            # 210

img = Image.new("RGB", (W, H), BG)
dr = ImageDraw.Draw(img)

def title(y, text):
    dr.text((16, y), text, font=fnt(20), fill=TEXT, anchor="lt")

# --- Сейчас: кадр из игры
title(6, "Сейчас — shot.gd raciya=wall, 1600×720: «Рация · игроки» 16 px (9,0 sp), «Вне поля зрения» 14 px (8,2 sp)")
shot = Image.open(SHOT).convert("RGB").crop((0, CROP_Y0, W, CROP_Y1))
img.paste(shot, (0, 40))

# --- Макет: та же полоса, перерисованная с новыми кеглями
title(258, "Макет 1:1 — заголовок и подстрока 18 px при H = 720 = 10,1 sp (предел второго плана из docs/ux/kegl.md)")
MY0 = 298  # верх полосы макета в картинке

def sy(y):  # экранная y -> y картинки в полосе макета
    return MY0 + (y - CROP_Y0)

# фон макета — тёмный мостик
for i in range(CROP_H):
    k = i / CROP_H
    dr.line([(0, MY0 + i), (W, MY0 + i)], fill=(
        int(0x0E + (0x0B - 0x0E) * k), int(0x21 + (0x1C - 0x21) * k), int(0x29 + (0x24 - 0x29) * k)))

def box(x, y, w, h, r, fill, border):
    dr.rounded_rectangle([x, y, x + w, y + h], radius=r, fill=fill, outline=border, width=2)

# координаты — как в Radio (при 2400x1080) с _from_right для W=1600: x = W - x*s
ROW_X, ROW_Y, ROW_W, ROW_H = 1600 - 780 * S, 280 * S, 360 * S, 72 * S
HEAD_X, HEAD_Y = ROW_X, ROW_Y - 46 * S
ST_X, ST_Y, ST_W, ST_H = 1600 - 370 * S, 280 * S, 300 * S, 48 * S
BT_X, BT_Y, BT_W, BT_H = 1600 - 370 * S, 340 * S, 300 * S, 128 * S

# макетные кегли при H=720
HEAD_PX, SUB_PX, NAME_PX, LETTER_PX, STATE_PX, BTN_PX = 18, 18, 21, 20, 18, 24

# заголовок списка
dr.text((HEAD_X, sy(HEAD_Y)), "Рация · игроки", font=fnt(HEAD_PX), fill=DIM, anchor="lt")
# строка говорящего
box(ROW_X, sy(ROW_Y), ROW_W, ROW_H, 8, DARK, ACCENT)
cx, cy = ROW_X + 40 * S, sy(ROW_Y) + ROW_H / 2
dr.ellipse([cx - 16, cy - 16, cx + 16, cy + 16], outline=TEXT, width=2)
dr.text((cx, cy), "И", font=fnt(LETTER_PX), fill=TEXT, anchor="mm")
nx = ROW_X + 80 * S
dr.text((nx, cy - 1), "Игорь", font=fnt(NAME_PX), fill=TEXT, anchor="ls")  # baseline как в коде (ny)
dr.text((nx, sy(280 * S + 8 * S + ROW_H / 2 - 0 * S)), "Вне поля зрения", font=fnt(SUB_PX), fill=DIM, anchor="lt")
# штрихи активности
for k, hh in enumerate([10, 18, 14]):
    x = ROW_X + ROW_W - 32 + k * 6.67
    dr.line([(x, cy - hh / 2), (x, cy + hh / 2)], fill=ACCENT, width=2)
# строка состояния
box(ST_X, sy(ST_Y), ST_W, ST_H, 5.3, DARK, EDGE)
dr.text((ST_X + 14 * S, sy(ST_Y) + ST_H / 2), "Вас слышно", font=fnt(STATE_PX), fill=TEXT, anchor="lm")
# кнопка «Говорить» (светлая — голос уходит)
box(BT_X, sy(BT_Y), BT_W, BT_H, 8, ACCENT, ACCENT)
mic_c = (BT_X + 58 * S, sy(BT_Y) + BT_H / 2 + 1.3)
dr.rounded_rectangle([mic_c[0] - 6, mic_c[1] - 17.3, mic_c[0] + 6, mic_c[1] + 4], radius=6, outline=DARK, width=2)
dr.arc([mic_c[0] - 10.7, mic_c[1] - 10, mic_c[0] + 10.7, mic_c[1] + 12], 10, 170, fill=DARK, width=2)
dr.line([(mic_c[0], mic_c[1] + 8), (mic_c[0], mic_c[1] + 16)], fill=DARK, width=2)
dr.line([(mic_c[0] - 6.7, mic_c[1] + 16), (mic_c[0] + 6.7, mic_c[1] + 16)], fill=DARK, width=2)
dr.text((BT_X + 100 * S, sy(BT_Y) + BT_H / 2), "Говорить", font=fnt(BTN_PX), fill=DARK, anchor="lm")

# --- Увеличенный фрагмент: строка говорящего ×2 (вырезаем ДО выносок, чтобы линии не попали в зум)
ZX0, ZY0, ZX1, ZY1 = 1060, 150, 1340, 245   # область экрана
ZW, ZH = (ZX1 - ZX0) * 2, (ZY1 - ZY0) * 2   # 560x190
real_z = Image.open(SHOT).convert("RGB").crop((ZX0, ZY0, ZX1, ZY1)).resize((ZW, ZH), Image.LANCZOS)
moc = img.crop((0, MY0, W, MY0 + CROP_H))   # полоса макета
mx0, my0 = ZX0, ZY0 - CROP_Y0
moc_z = moc.crop((mx0, my0, mx0 + (ZX1 - ZX0), my0 + (ZY1 - ZY0))).resize((ZW, ZH), Image.LANCZOS)

# выноски в макете (после вырезки зума)
dr.line([(HEAD_X - 8, sy(HEAD_Y) + 9), (920, sy(HEAD_Y) - 10)], fill=OFF, width=1)
dr.text((560, sy(HEAD_Y) - 30), "заголовок: 16 → 18 px", font=fnt(16), fill=OFF, anchor="lt")
sub_top_y = sy(280 * S + 8 * S + ROW_H / 2)
dr.line([(nx + 118, sub_top_y + 18), (900, sub_top_y + 44)], fill=OFF, width=1)
dr.text((560, sub_top_y + 40), "«Вне поля зрения»: 14 → 18 px", font=fnt(16), fill=OFF, anchor="lt")

title(516, "Фрагмент ×2 — строка говорящего: сейчас | макет")
img.paste(real_z, (16, 556))
img.paste(moc_z, (16 + ZW + 16, 556))
dr.rectangle([16, 556, 16 + ZW, 556 + ZH], outline=EDGE, width=1)
dr.rectangle([16 + ZW + 16, 556, 16 + 2 * ZW + 16, 556 + ZH], outline=EDGE, width=1)

img.save(OUT)
print("OK", OUT, img.size)
