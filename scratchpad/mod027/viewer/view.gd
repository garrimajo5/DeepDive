# Просмотр GLB MOD-027 в Godot: модель + свет + камера, кадр в PNG.
# Запуск: godot --path <папка viewer> -s view.gd -- out.png
extends SceneTree

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := "view.png"
	var cam_yaw := 35.0  # градусы вокруг Y; 0 — камера на +Z (спереди)
	var cam_pitch := 18.0
	for a in args:
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("yaw="):
			cam_yaw = a.trim_prefix("yaw=").to_float()
		elif a.begins_with("pitch="):
			cam_pitch = a.trim_prefix("pitch=").to_float()

	var scene: PackedScene = load("res://kolchuzhnik.glb")
	if scene == null:
		printerr("GLB не загрузился")
		quit(1)
		return
	var model := scene.instantiate()
	root.add_child(model)

	# Печать структуры узлов и размеров
	var aabb: AABB = _collect_aabb(model, Transform3D.IDENTITY)
	print("AABB: ", aabb)
	print("размер: ", aabb.size, " центр: ", aabb.get_center())
	_print_tree(model, 0)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.10, 0.12, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.55, 0.6)
	env.ambient_light_energy = 0.6
	env_node.environment = env
	root.add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.2
	root.add_child(sun)

	var center := aabb.get_center()
	var radius: float = max(aabb.size.x, max(aabb.size.y, aabb.size.z)) * 0.5
	var dist: float = radius / tan(deg_to_rad(30.0)) * 1.15
	var cam := Camera3D.new()
	var yaw := deg_to_rad(cam_yaw)
	var pitch := deg_to_rad(cam_pitch)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	root.add_child(cam)
	cam.position = center + dir * dist
	cam.look_at(center, Vector3.UP)

	await process_frame
	await process_frame
	await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("кадр сохранён: ", out)
	quit(0)

func _collect_aabb(node: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var have := false
	var stack: Array = [[node, xf]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var m: Transform3D = item[1]
		if n is MeshInstance3D:
			var local: AABB = n.get_aabb()
			for i in 8:
				var c := Vector3(
					local.position.x + (local.size.x if i & 1 else 0.0),
					local.position.y + (local.size.y if i & 2 else 0.0),
					local.position.z + (local.size.z if i & 4 else 0.0))
				var p: Vector3 = m * c
				if not have:
					out = AABB(p, Vector3.ZERO)
					have = true
				else:
					out = out.expand(p)
		if n is Node3D:
			for ch in n.get_children():
				stack.append([ch, m * (ch as Node3D).transform])
	return out

func _print_tree(node: Node, depth: int) -> void:
	var info := ""
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		info = " mesh surfaces=%d tris≈%d" % [mesh.get_surface_count(), _mesh_tris(mesh)]
	print("  ".repeat(depth) + node.name + info)
	for ch in node.get_children():
		_print_tree(ch, depth + 1)

func _mesh_tris(mesh: Mesh) -> int:
	var t := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			t += idx.size() / 3
		else:
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			t += v.size() / 3
	return t
