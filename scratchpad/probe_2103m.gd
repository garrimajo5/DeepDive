extends SceneTree
## Зонд #2103: подбор позы кадра владельца по трём якорям с фильтром can_stand.
## Якоря: прожектор→(678,275), губки→(614,335), звено 1→(655,430). Кадр 1280x570, FOV 72.
func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var t_y := tan(deg_to_rad(72.0) * 0.5)
	var t_x := t_y * (1280.0 / 570.0)
	var anchors := [
		[ship.global_transform * Vector3(0, -0.1, -7.4), Vector2(678, 275)],
		[ship.global_transform * Vector3(0, -1.65, -8.85), Vector2(614, 335)],
		[ship.global_transform * Vector3(0, -1.9, -6.4), Vector2(655, 430)],
	]
	var results := []
	for xi in range(-25, -2):
		var x := xi * 0.1
		for zi in range(-29, -21):
			var z := zi * 0.2
			if not _standable(x, z):
				continue
			for yi in range(-40, 55, 2):
				var yaw := deg_to_rad(float(yi))
				for pi in range(-70, -25, 5):
					var pitch := deg_to_rad(float(pi))
					var eye: Vector3 = ship.global_transform * Vector3(x, 1.65, z)
					var fwd := (ship.global_transform.basis * Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))).normalized()
					var right := fwd.cross(Vector3.UP).normalized()
					var up := right.cross(fwd).normalized()
					var score := 0.0
					var ok := true
					for a in anchors:
						var p := _proj(a[0], eye, fwd, right, up, t_x, t_y)
						if p.x < 0:
							ok = false
							break
						score += p.distance_to(a[1])
					if ok:
						results.append([score, x, z, yi, pi])
	results.sort_custom(func(a, b): return a[0] < b[0])
	for i in range(min(10, results.size())):
		var r = results[i]
		print("score %.0f  x=%.1f z=%.1f yaw=%d pitch=%d" % [r[0], r[1], r[2], r[3], r[4]])
	quit()

func _standable(x: float, z: float) -> bool:
	var radius := 0.3
	if Vector2(x, z).distance_to(Vector2(0, -1.2)) < 0.75 + radius:
		return false
	if Vector2(x, z).distance_to(Vector2(0, -4.45)) < 0.4 + radius:
		return false
	for r in [Rect2(-1.3, -6.0, 2.6, 0.9), Rect2(-5.0, -2.6, 0.5, 1.2), Rect2(4.45, -2.5, 0.55, 1.0)]:
		if r.grow(radius).has_point(Vector2(x, z)):
			return false
	return true

func _proj(wp: Vector3, eye: Vector3, fwd: Vector3, right: Vector3, up: Vector3, t_x: float, t_y: float) -> Vector2:
	var rel := wp - eye
	var z := rel.dot(fwd)
	if z <= 0.1:
		return Vector2(-1, -1)
	var x := rel.dot(right)
	var y := rel.dot(up)
	return Vector2((x / (z * t_x) + 1.0) * 0.5 * 1280.0, (1.0 - (y / (z * t_y) + 1.0) * 0.5) * 570.0)
