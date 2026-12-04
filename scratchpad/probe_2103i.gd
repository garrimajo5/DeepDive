extends SceneTree
## Зонд #2103: что за тёмные объекты за стеклом в позе кадра владельца (pose-g):
## глаз (−1.8, 1.65, −5.4) в осях корабля, yaw=+10°, pitch=−50°, кадр 1280x570, FOV 72.
## Решётка лучей по стеклу; каждой точке — ближайшее попадание (до 120 м): имя меша@дальность.
var _best_d := 0.0
var _best_name := ""

func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var eye: Vector3 = ship.global_transform * Vector3(-1.8, 1.65, -5.4)
	var yaw := deg_to_rad(10.0)
	var pitch := deg_to_rad(-50.0)
	var fwd := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	fwd = (ship.global_transform.basis * fwd).normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var fov := 72.0
	var aspect := 1280.0 / 570.0
	var t_y := tan(deg_to_rad(fov) * 0.5)
	var t_x := t_y * aspect
	var cols := 16
	var rows := 9
	print("глаз ", eye)
	for j in range(rows):
		var line := ""
		for i in range(cols):
			var px := 500.0 + (1100.0 - 500.0) * float(i) / float(cols - 1)
			var py := 120.0 + (520.0 - 120.0) * float(j) / float(rows - 1)
			var ndc := Vector2(px / 1280.0 * 2.0 - 1.0, 1.0 - py / 570.0 * 2.0)
			var ray := (fwd + right * (ndc.x * t_x) + up * (ndc.y * t_y)).normalized()
			_best_d = 120.0
			_best_name = "."
			for path in ["Корабль", "Живой мир", "Отмель"]:
				var n: Node = main.get_node_or_null(path)
				if n != null:
					_raycast(n, eye, ray)
			if _best_name == ".":
				line += "|."
			else:
				line += "|%s@%d" % [_best_name, int(_best_d)]
		print(line)
	quit()

func _raycast(n: Node, eye: Vector3, ray: Vector3) -> void:
	if n is MeshInstance3D and n.visible and n.mesh != null:
		var mi := n as MeshInstance3D
		if str(mi.name) == "Стекло окна":   # прозрачное — смотрим сквозь
			return
		var inv := mi.global_transform.affine_inverse()
		var o := inv * eye
		var d := (inv.basis * ray).normalized()
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var faces := PackedVector3Array()
			if idx.size() >= 3:
				for k in idx:
					faces.append(verts[k])
			else:
				faces = verts
			for i in range(0, faces.size() - 2, 3):
				var t := _tri(o, d, faces[i], faces[i+1], faces[i+2])
				if t > 0.0:
					var wp: Vector3 = mi.global_transform * (o + d * t)
					var dist := eye.distance_to(wp)
					if dist < _best_d:
						_best_d = dist
						_best_name = str(mi.name)
	for c in n.get_children():
		_raycast(c, eye, ray)

func _tri(o: Vector3, d: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var e1 := b - a
	var e2 := c - a
	var p := d.cross(e2)
	var det := e1.dot(p)
	if absf(det) < 1e-8:
		return -1.0
	var inv := 1.0 / det
	var tvec := o - a
	var u := tvec.dot(p) * inv
	if u < -0.01 or u > 1.01:
		return -1.0
	var q := tvec.cross(e1)
	var v := d.dot(q) * inv
	if v < -0.01 or u + v > 1.01:
		return -1.0
	var t := e2.dot(q) * inv
	return t if t > 0.0 else -1.0
