# Макет #2105: зоны строк пульта и вертикальный жест. Левая часть — реальный кадр shot.gd power=1 (1600×720),
# правая — схема панели 1:1 по константам PowerScreen (макет 700×478).
from PIL import Image, ImageDraw, ImageFont

W_MOCK, H_MOCK = 700, 478
ACCENT = (103, 221, 235)
HOT = (255, 178, 89)
BG = (16, 43, 55)
FRAME = (50, 97, 109)
INK = (213, 228, 232)
SECOND = (154, 217, 232)

F = "C:/Windows/Fonts/arial.ttf"
def font(sz, bold=False):
    p = "C:/Windows/Fonts/arialbd.ttf" if bold else F
    try:
        return ImageFont.truetype(p, sz)
    except Exception:
        return ImageFont.load_default()

SCALE_SHOT = 0.72
shot = Image.open(r"D:\AI\DeepDive\scratchpad\ux-2105-power.png").convert("RGB")
sw, sh = shot.size
shot_sm = shot.resize((int(sw * SCALE_SHOT), int(sh * SCALE_SHOT)), Image.LANCZOS)

MARGIN = 28
CAP = 40
left_w, left_h = shot_sm.size
right_w = int(W_MOCK * 0.92)
ZOOM = right_w / W_MOCK
right_h = int(H_MOCK * ZOOM) + 150

W = left_w + right_w + MARGIN * 3 + 40
H = max(left_h, right_h) + CAP + MARGIN * 2 + 60
img = Image.new("RGB", (W, H), (10, 14, 18))
d = ImageDraw.Draw(img, "RGBA")

d.text((MARGIN, 10), "Макет #2105 — доли энергии вертикальным жестом (пульт энергии)", font=font(26, True), fill=INK)

# ── левая часть: кадр с зонами ──────────────────────────────────────────────
ox, oy = MARGIN, CAP + MARGIN
img.paste(shot_sm, (ox, oy))
zones_720 = [  # probe_ux2105b: 1600×720, масштаб 0.6667
    (1112.667, 168.0, 454.6667, 42.66666),
    (1112.667, 210.6667, 454.6667, 42.66666),
    (1112.667, 253.3333, 454.6667, 42.66666),
    (1112.667, 296.0, 454.6667, 42.66666),
    (1112.667, 338.6666, 454.6667, 42.66666),
]
names = ["Двигатели", "Сонар", "Жизнеобеспечение", "Разряд по корпусу", "Прожектор"]
for i, (zx, zy, zw, zh) in enumerate(zones_720):
    x0 = ox + zx * SCALE_SHOT
    y0 = oy + zy * SCALE_SHOT
    x1 = x0 + zw * SCALE_SHOT
    y1 = y0 + zh * SCALE_SHOT
    d.rectangle([x0, y0, x1, y1], outline=ACCENT + (255,), width=2)
    if i == 0:
        d.rectangle([x0, y0, x1, y1], fill=ACCENT + (46,))
    lbl = f"{i+1}"
    d.text((x0 + 6, (y0 + y1) / 2 - 9), lbl, font=font(16, True), fill=ACCENT)
# стрелка вертикального жеста по строке 1
ax = ox + (1112.667 + 454.6667 * 0.52) * SCALE_SHOT
y_top = oy + 130 * SCALE_SHOT
y_bot = oy + 420 * SCALE_SHOT
d.line([ax, y_bot, ax, y_top], fill=HOT + (255,), width=5)
d.polygon([(ax - 9, y_top + 16), (ax + 9, y_top + 16), (ax, y_top)], fill=HOT + (255,))
d.polygon([(ax - 9, y_bot - 16), (ax + 9, y_bot - 16), (ax, y_bot)], fill=HOT + (255,))
d.text((ax + 14, (y_top + y_bot) / 2 - 30), "свайп\nвверх +\nвниз −", font=font(16, True), fill=HOT)
d.text((ox, oy + left_h + 8), "Сейчас — shot.gd power=1, 1600×720 (зоны 455×43 px, вплотную, без мёртвых полос)", font=font(16), fill=SECOND)

# ── правая часть: схема панели 1:1 ──────────────────────────────────────────
px, py = left_w + MARGIN * 2, CAP + MARGIN
pw, ph = int(W_MOCK * ZOOM), int(H_MOCK * ZOOM)
d.rounded_rectangle([px, py, px + pw, py + ph], radius=int(12 * ZOOM), fill=BG, outline=FRAME, width=3)
d.text((px + int(20 * ZOOM), py + int(12 * ZOOM)), "ПУЛЬТ ЭНЕРГИИ — схема зон (макет 700×478, s = H/1080)", font=font(20, True), fill=INK)

row_y0, row_step, row_h = 62, 64, 62
for i in range(5):
    zy = py + (row_y0 + row_step * i) * ZOOM
    zh = row_step * ZOOM
    d.rectangle([px + 9 * ZOOM, zy, px + (W_MOCK - 9) * ZOOM, zy + zh], outline=ACCENT, width=2)
    d.text((px + 20 * ZOOM, zy + 8 * ZOOM), names[i], font=font(18), fill=INK)
    d.text((px + 20 * ZOOM, zy + 30 * ZOOM), "тяга" if i == 0 else "", font=font(13), fill=SECOND)
gy = py + (row_y0 + 1 * row_step) * ZOOM + row_step * ZOOM / 2
ax2 = px + (W_MOCK * 0.62) * ZOOM
d.line([ax2, gy + 90 * ZOOM, ax2, gy - 90 * ZOOM], fill=HOT, width=6)
d.polygon([(ax2 - 12, gy - 90 * ZOOM + 22), (ax2 + 12, gy - 90 * ZOOM + 22), (ax2, gy - 90 * ZOOM)], fill=HOT)
d.polygon([(ax2 - 12, gy + 90 * ZOOM - 22), (ax2 + 12, gy + 90 * ZOOM - 22), (ax2, gy + 90 * ZOOM)], fill=HOT)

ly = py + ph + 18
lines = [
    "Жест: касание внутри строки i → система i выбрана (рамка); вертикальное",
    "ведение пальца меняет её долю: вверх — больше, вниз — меньше.",
    "Чувствительность: 4 px (при s=1) = 1 ед.; полный ход 0→60 = 240 px.",
    "Округление к шагу 5 — через Reactor.set_share; палец можно вести за край строки.",
    "Крестовина: вверх-вниз — система; влево-вправо — доля ±5 (точный довод, сохранить).",
    "Конфликт с обзором: касание в зоне строки НЕ крутит взгляд; вне зон — обзор как сейчас.",
    "Приоритет разбора: крестовина → кнопка действия → noclip → зоны строк → блоки UI → обзор.",
    "Кадр взят после фикса #2102/#2113: свечение 3D-столбиков = доле (ручка на уровне).",
]
for ln in lines:
    d.text((px, ly), ln, font=font(16), fill=SECOND if not ln.startswith("Конфликт") else HOT)
    ly += 24

img.save(r"D:\AI\DeepDive\scratchpad\ux-2105-maket.png")
print("saved", img.size)
