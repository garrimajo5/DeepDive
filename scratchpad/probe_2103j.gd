extends SceneTree
## Зонд #2103: цепочки попаданий по конкретным точкам кадра pose-g (1280x570).
## Глаз (−1.8, 1.65, −5.4) осях корабля, yaw=+10°, pitch=−50°, FOV 72.
## Для каждой точки — все пересечения до 60 м (стекло пропускаем), от ближнего к дальнему.
var _hits: Array = []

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
	var t_y := tan(deg_to_rad(72.0) * 0.5)
	var t_x := t_y * (1280.0 / 570.0)
	var points := {
		"тёмный осколок 1 (810,250)": Vector2(810, 250),
		"тёмный осколок 2 (850,290)": Vector2(850, 290),
		"позиция «цилиндра» владельца (678,275)": Vector2(678, 275),
		"позиция «торпеды» владельца (614,365)": Vector2(614, 365),
		"вода в стороне (560,200)": Vector2(560, 200),
	}
	for label in points:
		var px: Vector2 = points[label]
		var ndc := Vector2(px.x / 1280.0 * 2.0 - 1.0, 1.0 - px.y / 570.0 * 2.0)
		var ray := (fwd + right * (ndc.x * t_x) + up * (ndc.y * t_y)).normalized()
		_hits = []
		for path in ["Корабль", "Живой мир", "Отмель"]:
			var n: Node = main.get_node_or_null(path)
			if n != null:
				_raycast(n, eye, ray)
		_hits.sort_custom(func(a, b): return a[0] < b[0])
		print("точка ", label, ":")
		var seen := {}
		for h in _hits:
			var key: String = h[1]
			if seen.has(key):
				continue
			seen[key] = true
			print("   %.2f м  %s" % [h[0], h[1]])
	quit()

func _raycast(n: Node, eye: Vector3, ray: Vector3) -> void:
	if n is MeshInstance3D and n.visible and n.mesh != null:
		var mi := n as MeshInstance3D
		if str(mi.name) != "Стекло окна":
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
				var md := 60.0
				for i in range(0, faces.size() - 2, 3):
					var t := _tri(o, d, faces[i], faces[i+1], faces[i+2])
					if t > 0.0:
						var wp: Vector3 = mi.global_transform * (o + d * t)
						var dist := eye.distance_to(wp)
						if dist < md:
							md = dist
				if md < 60.0:
					_hits.append([md, str(mi.name)])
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
