#!/usr/bin/env python3
# Диаграмма к спецификации «Прильнуть к порту» (по решению #2067): геометрия нынешнего мостика и автомат режима.
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches
import numpy as np

BG = "#0b1a22"; FG = "#cfe8ee"; ACC = "#67DDEB"; WARN = "#e0a050"; GOOD = "#7de08a"; BAD = "#e06a6a"
BOX = "#132830"

fig = plt.figure(figsize=(16, 10), dpi=100)
fig.patch.set_facecolor(BG)
fig.text(0.5, 0.978, "«Прильнуть к порту» — состояния и жесты (спецификация по решению #2067)",
         ha="center", va="top", color=FG, fontsize=19, weight="bold")
fig.text(0.25, 0.925, "Геометрия мостика (вид сбоку, схема): предел взгляда вниз через окно",
         ha="center", color=FG, fontsize=12.5)
fig.text(0.725, 0.925, "Автомат режима (жест — вариант 1 карточки #2067)",
         ha="center", color=FG, fontsize=13.5)

# ---------- слева: геометрия нынешнего мостика ----------
ax = fig.add_axes([0.045, 0.295, 0.40, 0.615])
ax.set_facecolor(BG)
ax.plot([-3.6, 2.6], [-1.33, -1.33], color="#557080", lw=4)
ax.text(-3.5, -1.13, "палуба", color="#557080", fontsize=10.5)
ax.plot([-3.6, 11.5], [-4.33, -4.33], color="#3a5560", lw=3)
ax.fill_between([-3.6, 11.5], -5.75, -4.33, color="#16262e", zorder=0)
ax.text(-2.6, -4.12, "дно (палуба +3 м)", color="#557080", fontsize=10)
ax.plot([1.07, 1.07], [-0.48, 0.9], color=ACC, lw=7, solid_capstyle="round")
ax.text(1.3, 0.35, "окно,\nниз рамы\ny 0,85", color=ACC, fontsize=10, va="center")
ax.plot([0.62, 1.0], [-0.28, -0.28], color=WARN, lw=5)
ax.text(0.82, -0.08, "пульт", color=WARN, fontsize=9.5, ha="center")
ax.add_patch(mpatches.Circle((0.34, -0.38), 0.17, fill=False, color=WARN, lw=2.6))
ax.text(0.30, -0.74, "колесо", color=WARN, fontsize=9.5, ha="center")
ax.scatter(0, 0, s=190, color=FG, zorder=6)
ax.scatter(0.5, 0, s=190, color=ACC, zorder=6)
ax.annotate("глаз штатно\n(0; 1,33; −4,85)", (0, 0), xytext=(-3.5, 0.8), color=FG, fontsize=11.5,
            arrowprops=dict(arrowstyle="->", color=FG))
ax.annotate("«у порта»\n(0; 1,33; −5,35)", (0.5, 0), xytext=(1.15, 1.5), color=ACC, fontsize=11.5,
            arrowprops=dict(arrowstyle="->", color=ACC))
ax.annotate("", xy=(0.5, -0.2), xytext=(0.02, -0.2), arrowprops=dict(arrowstyle="->", color=ACC, lw=2))
ax.text(0.26, -0.46, "+0,5 м", color=ACC, fontsize=10.5, ha="center")
for x, ang, col, lab, t in [(0.0, 24.2, WARN, "штатно 24,2°", 0.44), (0.5, 40.1, GOOD, "у порта 40,1°", 0.62)]:
    a = np.radians(ang)
    hit = 4.33 / np.tan(a)
    ax.plot([x, x + hit], [0, -4.33], color=col, lw=2.4, ls="--")
    ax.scatter(x + hit, -4.33, s=60, color=col, zorder=6)
    ax.text(x + hit * t, -4.33 * t - 0.32, lab, color=col, fontsize=11.5, weight="bold", ha="center",
            bbox=dict(facecolor=BG, edgecolor="none", pad=1))
ax.annotate("", xy=(0.5 + 4.33 / np.tan(np.radians(40.1)), -4.72),
            xytext=(4.33 / np.tan(np.radians(24.2)), -4.72),
            arrowprops=dict(arrowstyle="<->", color=BAD, lw=2.2))
ax.text(6.7, -5.25, "слепая зона ≈ 9,6 м → ≈ 5,1 м", color=BAD, fontsize=13.5, weight="bold", ha="center")
ax.set_xlim(-3.7, 11.6); ax.set_ylim(-5.9, 2.4); ax.axis("off")

# ---------- справа: автомат режима ----------
bx = fig.add_axes([0.475, 0.295, 0.50, 0.615])
bx.set_facecolor(BG); bx.axis("off")
bx.set_xlim(0, 1); bx.set_ylim(0, 1)

def box(x, y, w, h, title, lines, col):
    bx.add_patch(mpatches.FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.008",
                 facecolor=BOX, edgecolor=col, lw=2.2))
    bx.text(x + w / 2, y + h - 0.068, title, color=col, fontsize=14, weight="bold", ha="center")
    for i, t in enumerate(lines):
        bx.text(x + 0.024, y + h - 0.14 - i * 0.062, t, color=FG, fontsize=10.8, va="top")

box(0.16, 0.60, 0.68, 0.37, "ЗА ШТУРВАЛОМ (штатно)",
    ["глаз (0; 1,33; −4,85) — Deck.SEAT_Z",
     "взгляд свайпом: pitch ±83°, как сейчас",
     "ряд 1 приборов: «За штурвалом»",
     "крестовина — ход/руль; «Свет», «Всплыть», «Вниз»"], FG)
box(0.16, 0.02, 0.68, 0.45, "У ПОРТА (прильнул)",
    ["глаз (0; 1,33; −5,35) — сдвиг +0,5 м к окну",
     "взгляд: pitch −83…−35°, yaw свободен",
     "ряд 1 приборов: «У порта» (764 ≤ 900 px)",
     "сообщение 4,2 с: «Вы прильнули к порту»",
     "виртуальные органы и тревога (ряд 3) — на месте"], ACC)

bx.annotate("", xy=(0.26, 0.49), xytext=(0.26, 0.585),
            arrowprops=dict(arrowstyle="-|>", color=ACC, lw=2.6))
bx.text(0.02, 0.50, "вход:\nсвайп вниз до упора (−83°)\n+ дожим ≥ 48 точек (≈0,3″)", color=ACC,
        fontsize=10.5, ha="left", weight="bold")
bx.annotate("", xy=(0.74, 0.585), xytext=(0.74, 0.49),
            arrowprops=dict(arrowstyle="-|>", color=GOOD, lw=2.6))
bx.text(0.99, 0.50, "выход:\nсвайп вверх до упора (−35°)\n+ дожим ≥ 48 точек", color=GOOD,
        fontsize=10.5, ha="right", weight="bold")
bx.text(0.5, 0.535, "переход ≈ 0,5 с, ease in-out", color=WARN, fontsize=11, ha="center", weight="bold",
        bbox=dict(facecolor=BOX, edgecolor=WARN, lw=1.6, boxstyle="round,pad=0.3"))

fig.text(0.5, 0.252, "мгновенный выход: крестовина (та же тяга — сразу ход/руль, без второго нажатия) · «Встать» · «Назад» (без паузы) · тревога не мешает",
         ha="center", color=BAD, fontsize=12, weight="bold")
fig.text(0.5, 0.214, "v3 (когда корабль придёт в игру) — то же правило «+0,5 м к порту»: глаз (0; 1,33; −11,8) → (0; 1,33; −12,3), проверено на макете (#1788)",
         ha="center", color=FG, fontsize=11.5)
fig.text(0.5, 0.183, "сеть: режим локальный (как наклон взгляда), хосту не шлём; фигура пилота у других не меняется — отдельная полировка",
         ha="center", color=FG, fontsize=11.5)
fig.text(0.5, 0.152, "добровольность: не условие диагностики 07 — эпизод проходится со штатного кресла (соседняя стоянка #2012 + строка приборов)",
         ha="center", color=FG, fontsize=11.5)
fig.text(0.5, 0.11, "пролёт над колесом в переходе — приёмка снимком середины (port_t=0.5): обод не срезан ближней плоскостью",
         ha="center", color=FG, fontsize=11.5)

plt.savefig("prilnut-spec-shema.png", facecolor=BG)
print("saved")
