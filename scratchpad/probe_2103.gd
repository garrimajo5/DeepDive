extends SceneTree
## Зонд #2103: какие меши/мультимеши видны снаружи корпуса у старта (0, -30, 95).
## Запуск: godot --headless --path . -s <абсолютный путь>

func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var sp: Vector3 = ship.global_position
	print("корабль @ ", sp)
	print("=== MeshInstance3D вне «Корабля» (r < 60 м, ниже палубы на 2 м) ===")
	_dump_mesh(main, ship, sp)
	print("=== MultiMeshInstance3D вне «Корабля»: экземпляры в r < 60 м ===")
	_dump_mm(main, ship, sp)
	quit()


func _dump_mesh(n: Node, ship: Node3D, sp: Vector3) -> void:
	if n is MeshInstance3D and not ship.is_ancestor_of(n):
		var gp: Vector3 = n.global_position
		var d := gp.distance_to(sp)
		if d < 60.0 and gp.y < sp.y - 2.0:
			var mesh_name := ""
			if n.mesh != null:
				mesh_name = "%s(%s)" % [n.mesh.get_class(), n.mesh.resource_name]
			print("%s | %s | gp=%s | далеко=%.1f" % [n.get_path(), mesh_name, gp, d])
	for c in n.get_children():
		_dump_mesh(c, ship, sp)


func _dump_mm(n: Node, ship: Node3D, sp: Vector3) -> void:
	if n is MultiMeshInstance3D and not ship.is_ancestor_of(n):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm != null:
			var near := 0
			var samples: Array[String] = []
			for i in mm.instance_count:
				var gp: Vector3 = n.global_transform * mm.get_instance_transform(i).origin
				if gp.distance_to(sp) < 60.0:
					near += 1
					if samples.size() < 4:
						samples.append(str(gp))
			if near > 0:
				print("%s | экземпляров рядом: %d | примеры: %s" % [n.get_path(), near, samples])
	for c in n.get_children():
		_dump_mm(c, ship, sp)
