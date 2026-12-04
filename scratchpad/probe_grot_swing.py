# Подбор LEG_SWING для модели гротовика: средняя скорость стопы назад за полцикла на дне ≈ SPEED (0,45 м/с).
# Интегрируем так же, как test_legs_step_in_tripods_without_slip (dt=0.01, контакт — y==0 на обоих концах).
import math

HIPS = [(-1.431, 0.116, 1.449), (-1.704, 0.129, 0.266), (-1.422, 0.146, -1.263),
        (1.589, 0.119, 1.227), (1.733, 0.130, 0.260), (1.530, 0.131, -1.248)]
FEET = [(-1.931, -1.075, 2.183), (-2.578, -1.128, 0.060), (-2.029, -1.070, -1.978),
        (2.371, -1.134, 1.428), (2.606, -1.077, 0.088), (2.288, -1.131, -1.750)]
RATE = 2.2
SPEED = 0.45
DROP = 1.25
LEG_LIFT = 0.12

def tripod(k):
    return 1 if (int(k / 3) + k % 3) % 2 == 0 else -1

def foot_z(i, t, swing, k=1.0):
    tri = tripod(i)
    ph = t * RATE
    sx = math.sin(ph) * tri * k
    sy = max(0.0, math.cos(ph) * tri) * k
    ang = -sx * swing
    h = HIPS[i]
    f = FEET[i]
    d = [f[j] - h[j] for j in range(3)]
    c, s = math.cos(ang), math.sin(ang)
    z = h[2] + d[1] * s + d[2] * c
    return z, sy

def avg_back_speed(i, swing):
    dt = 0.01
    back, span = 0.0, 0.0
    t = 0.0
    while t < math.tau / RATE:
        z0, y0 = foot_z(i, t, swing)
        z1, y1 = foot_z(i, t + dt, swing)
        if y0 == 0.0 and y1 == 0.0:
            back += z1 - z0
            span += dt
        t += dt
    return -back / span

for swing in [0.22, 0.24, 0.25, 0.26, 0.27, 0.28, 0.30]:
    speeds = [avg_back_speed(i, swing) for i in range(6)]
    print(f"swing={swing:.2f}: " + " ".join(f"{s:.3f}" for s in speeds) +
          f"  среднее {sum(speeds)/6:.3f} (цель {SPEED}±{SPEED*0.1:.3f})")
