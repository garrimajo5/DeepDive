extends SceneTree
## Зонд #2103: все меши ВНУТРИ «Корабля» — что из них видно снаружи у мостика.
func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var sp: Vector3 = ship.global_position
	print("корабль @ ", sp)
	_dump(ship, sp, "")
	quit()

func _dump(n: Node, sp: Vector3, pad: String) -> void:
	if n is MeshInstance3D or n is MultiMeshInstance3D:
		var gp: Vector3 = (n as Node3D).global_position
		var mesh_name := ""
		if n is MeshInstance3D and n.mesh != null:
			mesh_name = "%s(%s)" % [n.mesh.get_class(), n.mesh.resource_name]
		elif n is MultiMeshInstance3D and n.multimesh != null:
			mesh_name = "MultiMesh x%d" % n.multimesh.instance_count
		print("%s%s | %s | gp=%s" % [pad, n.name, mesh_name, gp])
	for c in n.get_children():
		_dump(c, sp, pad + "  ")
