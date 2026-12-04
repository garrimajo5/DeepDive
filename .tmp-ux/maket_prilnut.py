#!/usr/bin/env python3
# Схема к карточке «Прильнуть к порту»: вид сбоку, нос вправо. Глаз в (0;0), палуба −1,33, дно −9,33 (как у 07).
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

BG = "#0b1a22"; FG = "#cfe8ee"; ACC = "#67DDEB"; WARN = "#e0a050"; GOOD = "#7de08a"; BAD = "#e06a6a"
FLOOR = -9.33


def scene(ax, ang, blind, title):
    ax.set_facecolor(BG)
    a = np.radians(ang)
    hit = -FLOOR / np.tan(a)
    # палуба под глазом
    ax.plot([-5, 6], [-1.33, -1.33], color="#557080", lw=4)
    ax.text(-4.7, -1.05, "палуба", color="#557080", fontsize=12)
    # дно
    ax.axhline(FLOOR, color="#3a5560", lw=3)
    ax.fill_between([-6, 34], FLOOR - 1.5, FLOOR, color="#16262e", zorder=0)
    # порт: стенка поперёк луча в 1,1 м от глаза, удлинённая
    px, py = 1.1 * np.cos(a), -1.1 * np.sin(a)
    ux, uy = np.sin(a), np.cos(a)  # вдоль стекла
    ax.plot([px - 1.5 * ux, px + 1.5 * ux], [py - 1.5 * uy, py + 1.5 * uy], color=ACC, lw=7,
            solid_capstyle="round", zorder=4)
    ax.annotate("стекло порта", (px + 1.5 * ux, py + 1.5 * uy), textcoords="offset points",
                xytext=(8, 10), color=ACC, fontsize=13)
    # глаз
    ax.scatter(0, 0, s=240, color=ACC, zorder=6)
    ax.annotate("глаз", (0, 0), textcoords="offset points", xytext=(-40, 10), color=ACC, fontsize=15)
    # луч до дна (предел взгляда вниз через порт)
    ax.plot([0, hit], [0, FLOOR], color=WARN, lw=2.5, ls="--")
    ax.scatter(hit, FLOOR, s=70, color=WARN, zorder=6)
    ax.annotate("", xy=(hit, FLOOR - 0.7), xytext=(0, FLOOR - 0.7),
                arrowprops=dict(arrowstyle="<->", color=BAD, lw=2.6))
    ax.text(hit / 2, FLOOR - 1.5, f"слепая зона ≈ {blind} м", ha="center", color=BAD, fontsize=17, weight="bold")
    # цель у дна за кромкой
    tx = hit + 4
    ax.scatter(tx, FLOOR + 0.12, s=190, color=GOOD, zorder=6)
    ax.plot([0, tx], [0, FLOOR + 0.12], color=GOOD, lw=2, alpha=0.9)
    ax.annotate("работа у дна видна", (tx, FLOOR), textcoords="offset points", xytext=(-10, 26),
                color=GOOD, fontsize=14, ha="center")
    ax.set_title(title, color=FG, fontsize=19, pad=12)
    ax.text(-4.5, 2.7, f"взгляд вниз через порт — до {ang:.1f}°", color=FG, fontsize=13.5, alpha=0.9)
    ax.set_xlim(-6, 30)
    ax.set_ylim(FLOOR - 2.3, 3.6)
    ax.axis("off")


fig, axes = plt.subplots(1, 2, figsize=(16, 8.2), dpi=100)
fig.patch.set_facecolor(BG)
scene(axes[0], 24.6, 20, "Штатное кресло — глаз (0; 1,33; −11,8)")
scene(axes[1], 38.2, 13, "«Прильнул к порту» — глаз (0; 1,33; −12,3)")
fig.text(0.5, 0.97, "«Прильнуть к порту»: приближение глаза пилота на 0,5 м (вид сбоку, схема UX, не снимок)",
         ha="center", va="top", color=FG, fontsize=19, weight="bold")
fig.text(0.25, 0.035, "вход: свайп вниз до упора + дожим — плавно, ≈0,5 с", ha="center", color=ACC, fontsize=14.5)
fig.text(0.75, 0.035, "выход: свайп вверх до упора · «Назад» · крестовина", ha="center", color=ACC, fontsize=14.5)
plt.subplots_adjust(left=0.02, right=0.98, top=0.88, bottom=0.09, wspace=0.04)
plt.savefig("prilnut-shema.png", facecolor=BG)
print("ok")
