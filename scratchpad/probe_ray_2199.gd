extends SceneTree
## Зонд #2199: где рывок ската на оболочке MOD-028 (test_ship_head_on_without_jerk и
## test_climb_over_ship_near_ice_without_jerk). Запуск: godot --headless --path <wt> -s <этот файл> -- head|ice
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


func _init() -> void:
	var mode := "head"
	for a in OS.get_cmdline_user_args():
		if a in ["head", "ice"]:
			mode = a
	print("SHIP_TOP=%.2f SHIP_BOTTOM=%.2f CENTER_Y=%.2f box=%s" % [
		EcoRay.SHIP_TOP, EcoRay.SHIP_BOTTOM, HullPlan.CENTER_Y, EcoHull.box(0.0)])
	if mode == "head":
		_head(3.0 * TAU / 8.0, -8.0)
	else:
		_ice(-10.0)
	quit()


func _head(yaw: float, ship_y: float) -> void:
	var w := _world()
	var ry := _rays(w).rays[0]
	var at := ry.ang + 40.0 / ry.radius
	var c := Vector3(ry.center.x + cos(at) * ry.radius, ship_y, ry.center.z + sin(at) * ry.radius)
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	w.ship.yaw = yaw
	w.ship.speed = 3.0
	w.ship.pos = c - fwd * 40.0
	print("старт: скат %s (курс %.2f рад), корабль %s, dist=%.1f, лок %s" % [
		ry.p, ry.ang, w.ship.pos, ry.p.distance_to(w.ship.pos), EcoHull.to_ship(ry.p, w.ship.pos, w.ship.yaw)])
	var dt := 1.0 / 30.0
	var prev := ry.p
	var prev_v := Vector3.ZERO
	for i in 400:
		w.ship.pos += fwd * w.ship.speed * dt
		var y0 := ry.p.y
		var vy0 := ry.vy
		var was := ry.over
		w.step(dt)
		if not was and ry.over:
			print("шаг %d: over стал true, dist=%.1f, лок %s" % [
				i, ry.p.distance_to(w.ship.pos), EcoHull.to_ship(ry.p, w.ship.pos, w.ship.yaw)])
		var v := (ry.p - prev) / dt
		var acc := (v - prev_v).length() / dt
		var to := EcoHull.to_ship(ry.p, w.ship.pos, w.ship.yaw)
		if i > 10 and acc > 40.0:
			print("шаг %d acc=%.0f over=%s under=%s vy %.2f→%.2f y %.2f→%.2f лок(x %.1f y %.1f z %.1f) корабль %s vy0_до=%.2f" % [
				i, acc, ry.over, ry.under, vy0, ry.vy, y0, ry.p.y, to.x, to.y, to.z, w.ship.pos, vy0])
		prev_v = v
		prev = ry.p
	print("конец: over=%s under=%s" % [ry.over, ry.under])


func _ice(ship_y: float) -> void:
	var w := _world()
	w.ground = func(_x: float, _z: float) -> float: return -17.0
	var ry := _rays(w).rays[0]
	var at := ry.ang + 25.0 / ry.radius
	w.ship.pos = Vector3(ry.center.x + cos(at) * ry.radius, ship_y, ry.center.z + sin(at) * ry.radius)
	var dt := 1.0 / 30.0
	var prev_vy := 0.0
	var prev := ry.p
	for i in 400:
		var vy0 := ry.vy
		w.step(dt)
		var v := (ry.p - prev) / dt
		if i >= 55 and i <= 70:
			print("шаг %d: vy %.3f→%.3f, v.y(pos)=%.3f, y=%.4f, over=%s under=%s" % [i, vy0, ry.vy, v.y, ry.p.y, ry.over, ry.under])
		if absf(v.y - prev_vy) > EcoRay.CLIMB_ACCEL * dt + 0.7:
			print("шаг %d рывок vy %.2f→%.2f y=%.2f over=%s under=%s" % [i, prev_vy, v.y, ry.p.y, ry.over, ry.under])
		prev_vy = v.y
		prev = ry.p
	print("конец: верх=%.2f" % ry.p.y)
