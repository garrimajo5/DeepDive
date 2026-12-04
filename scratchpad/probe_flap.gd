extends SceneTree
## Зонд: почему test_flaps_harder_climbing_over_ship не доходит до планирования (корабль −13 м).

func _init() -> void:
	var w := EcoWorld.new()
	w.ground = func(_x: float, _z: float) -> float: return -60.0
	w.ship.pos = Vector3(0, 0, 10000)
	w.add(EcoRay.new(null))
	var rays: EcoRay
	for s in w.systems:
		if s is EcoRay:
			rays = s
	var ry: EcoRay.Ray = rays.rays[0]
	var at: float = ry.ang + 25.0 / ry.radius
	w.ship.pos = Vector3(ry.center.x + cos(at) * ry.radius, -13.0, ry.center.z + sin(at) * ry.radius)
	var dt := 1.0 / 30.0
	var low := 1.0
	for i in 1400:
		w.step(dt)
		low = minf(low, ry.flap_k)
		if i % 60 == 0 or i == 1399:
			prints("t=%.1f y=%.2f vy=%.2f over=%s under=%s want=%.2f flap_k=%.3f" % [
				i * dt, ry.p.y, ry.vy, ry.over, ry.under, EcoRay.flap_want(ry.vy), ry.flap_k])
	prints("low =", low)
	quit()
