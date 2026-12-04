extends SceneTree
## Зонд #2103: подбор позы кадра владельца по двум якорям:
## корпус прожектора → «цилиндр» (678,275); губки манипулятора → «плавники торпеды» (614,335).
## Перебираем x глаза и yaw; z=-5.4, y=1.65, pitch=-50° фиксированы; кадр 1280x570, FOV 72.
func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var t_y := tan(deg_to_rad(72.0) * 0.5)
	var t_x := t_y * (1280.0 / 570.0)
	var sl_local := Vector3(0, -0.1, -7.4)
	var jaw_local := Vector3(0, -1.65, -8.85)
	var sl_w: Vector3 = ship.global_transform * sl_local
	var jaw_w: Vector3 = ship.global_transform * jaw_local
	var target_sl := Vector2(678, 275)
	var target_jaw := Vector2(614, 335)
	var results := []
	for xi in range(-30, -4):
		var x := xi * 0.1
		for yi in range(-40, 55):
			var yaw := deg_to_rad(float(yi))
			var pitch := deg_to_rad(-50.0)
			var eye: Vector3 = ship.global_transform * Vector3(x, 1.65, -5.4)
			var fwd := (ship.global_transform.basis * Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))).normalized()
			var right := fwd.cross(Vector3.UP).normalized()
			var up := right.cross(fwd).normalized()
			var p1 := _proj(sl_w, eye, fwd, right, up, t_x, t_y)
			var p2 := _proj(jaw_w, eye, fwd, right, up, t_x, t_y)
			if p1.x < 0 or p2.x < 0:
				continue
			var score := p1.distance_to(target_sl) + p2.distance_to(target_jaw)
			results.append([score, x, yi, p1, p2])
	results.sort_custom(func(a, b): return a[0] < b[0])
	for i in range(min(8, results.size())):
		var r = results[i]
		print("score %.0f  x=%.1f yaw=%d  прожектор→(%.0f,%.0f)  губки→(%.0f,%.0f)" % [r[0], r[1], r[2], r[3].x, r[3].y, r[4].x, r[4].y])
	quit()

func _proj(wp: Vector3, eye: Vector3, fwd: Vector3, right: Vector3, up: Vector3, t_x: float, t_y: float) -> Vector2:
	var rel := wp - eye
	var z := rel.dot(fwd)
	if z <= 0.1:
		return Vector2(-1, -1)
	var x := rel.dot(right)
	var y := rel.dot(up)
	return Vector2((x / (z * t_x) + 1.0) * 0.5 * 1280.0, (1.0 - (y / (z * t_y) + 1.0) * 0.5) * 570.0)
