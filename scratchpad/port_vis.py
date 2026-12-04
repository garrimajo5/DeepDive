import math

# Геометрия (scripts/core/deck.gd, bridge_props.gd, bridge_plan.gd, eel.gd, eel_view.gd)
EYE = (0.0, 1.33, -13.25)          # глаз «у порта» (SEAT_EYE, SEAT_PORT_Z)
TOP = math.radians(-35.0 + 72.0/2) # верх кадра при полном подъёме: -35+36 = +1°
CONSOLE_TOP = 1.42 * 0.74          # 1.0508
CONSOLE_ZF = -13.8                 # дальняя кромка пульта (у окна)
NOSE_CUT = -13.89
FRONT_Z = NOSE_CUT - 0.65          # -14.54
X0, DX, WAVE = -3.4, 0.5, 0.3
RIM = 0.365 * 1.35 * 1.08          # кольцо присоски расплющено + такт = 0.532
WIN_BOT, WIN_TOP = 0.8, 2.7

def visible_count(front_y, phase):
    seen = 0
    detail = []
    for k in range(14):
        wave = math.sin(k*0.8 + phase*2.2) * WAVE * min(1.0, k/3.0)
        x = X0 + k*DX
        y = front_y + wave
        dx, dy, dz = x - EYE[0], y - EYE[1], FRONT_Z - EYE[2]
        horiz = math.hypot(dx, dz)
        pitch = math.atan2(dy, horiz)
        # луч над пультом на дальней кромке (z = -13.8)
        t = (CONSOLE_ZF - EYE[2]) / dz
        cx = EYE[0] + dx * t
        cy = EYE[1] + dy * t
        over = abs(cx) > 1.3 or cy > CONSOLE_TOP
        v = pitch <= TOP and over
        seen += 1 if v else 0
        detail.append((k, round(x,1), round(y,2), round(math.degrees(pitch),1), v))
    return seen, detail

for fy in [1.75, 1.45, 1.35, 1.33, 1.25, 1.1]:
    worst, best = 99, -1
    for p40 in range(40):
        ph = p40 * (2*math.pi/2.2) / 40
        s, _ = visible_count(fy, ph)
        worst = min(worst, s); best = max(best, s)
    cup = "OK" if fy - RIM >= WIN_BOT and fy + RIM <= WIN_TOP else "ВНЕ СТЕКЛА"
    print(f"FRONT.y={fy}: видно звеньев {worst}..{best} из 14, кольцо присоски [{fy-RIM:.2f}..{fy+RIM:.2f}] на стекле [0.8..2.7]: {cup}")

print()
fy = 1.35
s, det = visible_count(fy, 0.0)
print(f"детально при FRONT.y={fy}, фаза 0: видно {s}")
for d in det: print("  k=%2d x=%+.1f y=%.2f pitch=%+.1f° %s" % d)
