extends SceneTree
## Зонд #2199: все кейсы _head_on — начальная дистанция, был ли over/under, худшее ускорение.
const FLAT := -40.0
const FAR := Vector3(500, -30, 500)


static func _flat(_x: float, _z: float) -> float:
	return FLAT


func _world() -> EcoWorld:
	var w := EcoWorld.new()
	w.ground = _flat
	w.ship.pos = FAR
	w.add(EcoRay.new())
	return w


func _rays(w: EcoWorld) -> EcoRay:
	for s in w.systems:
		if s is EcoRay:
			return s
	return null


func _head_on(yaw: float, ship_y: float) -> Dictionary:
	var w := _world()
	var ry := _rays(w).rays[0]
	var at := ry.ang + 40.0 / ry.radius
	var c := Vector3(ry.center.x + cos(at) * ry.radius, ship_y, ry.center.z + sin(at) * ry.radius)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	w.ship.yaw = yaw
	w.ship.speed = 3.0
	w.ship.pos = c - fwd * 40.0
	var d0 := ry.p.distance_to(w.ship.pos)
	var dt := 1.0 / 30.0
	var prev := ry.p
	var prev_v := Vector3.ZERO
	var worst := 0.0
	var touched := false
	var under := false
	var was_over := false
	for i in 400:
		w.ship.pos += fwd * w.ship.speed * dt
		w.step(dt)
		var v := (ry.p - prev) / dt
		if i > 10:
			worst = maxf(worst, (v - prev_v).length() / dt)
		touched = touched or EcoHull.touches(ry.p, w.ship.pos, w.ship.yaw, 0.5)
		under = under or ry.under
		was_over = was_over or ry.over
		prev_v = v
		prev = ry.p
	return {"a": worst, "touch": touched, "under": under, "over": was_over, "d0": d0}


func _init() -> void:
	for cse in [[7.0, -8.0], [3.0, -8.0], [3.0, -12.0], [0.0, -16.0], [5.0, -12.0]]:
		var r := _head_on(cse[0] * TAU / 8.0, cse[1])
		print("курс %.0f/8, y %.0f: dist0=%.1f over=%s under=%s touch=%s acc=%.0f" % [
			cse[0], cse[1], r["d0"], r["over"], r["under"], r["touch"], r["a"]])
	quit()
