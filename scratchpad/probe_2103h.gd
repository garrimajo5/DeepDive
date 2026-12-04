extends SceneTree
## Зонд #2103: что за деталь у окна. Поза кадра 2103-repro-d: eye (0.5, 1.65, -5.0) в осях корабля,
## yaw=+35°, pitch=-28°. Луч через точку кадра (1024, 384) из 1600x720. Печатает пересечения.
func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var eye: Vector3 = ship.global_transform * Vector3(0.5, 1.65, -5.0)
	var yaw := deg_to_rad(35.0)
	var pitch := deg_to_rad(-28.0)
	var dir := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	dir = (ship.global_transform.basis * dir).normalized()
	# FOV камеры игры — из активной камеры; точка (1024,384) от (1600,720)
	var cam := root.get_viewport().get_camera_3d()
	var fov := 70.0
	var aspect := 1600.0 / 720.0
	if cam:
		fov = cam.fov
	var ndc := Vector2(1024.0 / 1600.0 * 2.0 - 1.0, 1.0 - 384.0 / 720.0 * 2.0)
	var t_y := tan(deg_to_rad(fov) * 0.5)
	var t_x := t_y * aspect
	# базис камеры: взгляд dir, вверх ~y
	var fwd := dir
	var right := fwd.cross(Vector3.UP).normalized()
	var up := right.cross(fwd).normalized()
	var ray := (fwd + right * (ndc.x * t_x) + up * (ndc.y * t_y)).normalized()
	print("глаз ", eye, " луч ", ray, " fov ", fov)
	var best := {}
	_raycast(ship, eye, ray, best)
	var eco: Node3D = main.get_node_or_null("Живой мир")
	if eco:
		_raycast(eco, eye, ray, best)
	var otmeli: Node3D = main.get_node_or_null("Отмель")
	if otmeli:
		_raycast(otmeli, eye, ray, best)
	if best.is_empty():
		print("пересечений нет")
	else:
		var keys := best.keys()
		keys.sort()
		for k in keys:
			print("  %.2f м: %s" % [k, best[k]])
	quit()

func _raycast(n: Node, eye: Vector3, ray: Vector3, best: Dictionary) -> void:
	if n is MeshInstance3D and n.visible and n.mesh != null:
		var mi := n as MeshInstance3D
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
			if idx != null and idx.size() >= 3:
				for k in idx:
					faces.append(verts[k])
			else:
				faces = verts
			for i in range(0, faces.size() - 2, 3):
				var hit := _tri(o, d, faces[i], faces[i+1], faces[i+2])
				if hit.x > 0.0:
					var wp: Vector3 = mi.global_transform * (o + d * hit.x)
					var dist := eye.distance_to(wp)
					if not best.has(dist) or true:
						best[dist] = "%s (mesh %s)" % [mi.get_path(), mi.mesh.get_class()]
	for c in n.get_children():
		_raycast(c, eye, ray, best)

func _tri(o: Vector3, d: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector2:
	var e1 := b - a
	var e2 := c - a
	var p := d.cross(e2)
	var det := e1.dot(p)
	if absf(det) < 1e-8:
		return Vector2(-1, 0)
	var inv := 1.0 / det
	var tvec := o - a
	var u := tvec.dot(p) * inv
	if u < -0.01 or u > 1.01:
		return Vector2(-1, 0)
	var q := tvec.cross(e1)
	var v := d.dot(q) * inv
	if v < -0.01 or u + v > 1.01:
		return Vector2(-1, 0)
	var t := e2.dot(q) * inv
	return Vector2(t, 0) if t > 0.0 else Vector2(-1, 0)
