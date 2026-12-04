extends SceneTree
## Зонд #2103: куда проецируются внешние детали носа в кадре pose-g (1280x570, FOV 72).
## Глаз (−1.8, 1.65, −5.4) осях корабля, yaw=+10°, pitch=−50°.
## Цель: «цилиндр» владельца ≈ (678,275), «торпеда» ≈ (614,365).
func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var eye_local := Vector3(-1.8, 1.65, -5.4)
	var eye: Vector3 = ship.global_transform * eye_local
	var yaw := deg_to_rad(10.0)
	var pitch := deg_to_rad(-50.0)
	var fwd := (ship.global_transform.basis * Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var t_y := tan(deg_to_rad(72.0) * 0.5)
	var t_x := t_y * (1280.0 / 570.0)
	# части из HullPlan.parts() в осях корабля (центр, размер)
	var parts := [
		["Корпус прожектора (0,-0.1,-7.4) r=0.45 l=0.3", Vector3(0, -0.1, -7.4)],
		["Линза прожектора (0,-0.1,-7.75)", Vector3(0, -0.1, -7.75)],
		["Основание манипулятора (0,-1.5,-5.5)", Vector3(0, -1.5, -5.5)],
		["Звено 1 манипулятора (0,-1.9,-6.4)", Vector3(0, -1.9, -6.4)],
		["Звено 2 манипулятора (0,-1.95,-7.95)", Vector3(0, -1.95, -7.95)],
		["Губка L (-0.17,-1.65,-8.85)", Vector3(-0.17, -1.65, -8.85)],
		["Губка R (0.17,-1.65,-8.85)", Vector3(0.17, -1.65, -8.85)],
	]
	for p in parts:
		var wp: Vector3 = ship.global_transform * p[1]
		var rel := wp - eye
		var z := rel.dot(fwd)
		var x := rel.dot(right)
		var y := rel.dot(up)
		var sx := (x / (z * t_x) + 1.0) * 0.5 * 1280.0
		var sy := (1.0 - (y / (z * t_y) + 1.0) * 0.5) * 570.0
		print("%-45s глубина %.2f м  →  экран (%.0f, %.0f)" % [p[0], z, sx, sy])
	quit()
