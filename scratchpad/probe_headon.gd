extends SceneTree
## Зонд #2199 на ветке оболочки: рывок ската при встрече с новым корпусом.

func _make(ship_y: float, yaw: float, moving: bool, floor_y: float) -> EcoWorld:
	var w := EcoWorld.new()
	w.ground = func(_x: float, _z: float) -> float: return floor_y
	w.ship.pos = Vector3(0, 0, 10000)
	w.add(EcoRay.new(null))
	var rays: EcoRay
	for s in w.systems:
		if s is EcoRay:
			rays = s
	var ry: EcoRay.Ray = rays.rays[0]
	if moving:
		var at: float = ry.ang + 40.0 / ry.radius
		var c := Vector3(ry.center.x + cos(at) * ry.radius, ship_y, ry.center.z + sin(at) * ry.radius)
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
		w.ship.yaw = yaw
		w.ship.speed = 3.0
		w.ship.pos = c - fwd * 40.0
	else:
		var at2: float = ry.ang + 25.0 / ry.radius
		w.ship.pos = Vector3(ry.center.x + cos(at2) * ry.radius, ship_y, ry.center.z + sin(at2) * ry.radius)
	return w


func _run(tag: String, w: EcoWorld, moving: bool, from: int, to: int) -> void:
	var rays: EcoRay
	for s in w.systems:
		if s is EcoRay:
			rays = s
	var ry: EcoRay.Ray = rays.rays[0]
	var dt := 1.0 / 30.0
	var prev := ry.p
	var prev_v := Vector3.ZERO
	var fwd := Vector3(-sin(w.ship.yaw), 0, -cos(w.ship.yaw))
	for i in 400:
		if moving:
			w.ship.pos += fwd * w.ship.speed * dt
		w.step(dt)
		var v := (ry.p - prev) / dt
		var acc := (v - prev_v).length() / dt
		if i >= from and i <= to:
			prints("%s шаг %d: y %.2f vy %.2f |v| %.1f acc %.1f over %s under %s touch %s" % [
				tag, i, ry.p.y, v.y, v.length(), acc, ry.over, ry.under,
				EcoHull.touches(ry.p, w.ship.pos, w.ship.yaw, 0.5)])
		prev_v = v
		prev = ry.p


func _init() -> void:
	_run("лед", _make(-8.0, 0.0, false, -17.0), false, 55, 75)
	_run("встреча", _make(-8.0, 3.0 * TAU / 8.0, true, -60.0), true, 150, 200)
	quit()
