extends SceneTree
## Зонд #2103: геометрия внешних частей корпуса — огни, дуги, корпус снаружи, луч прожектора.
func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var sp: Vector3 = ship.global_position
	for name in ["Огни корпуса", "Дуги у окна и дна", "Корпус снаружи", "Оболочка", "Луч прожектора"]:
		var n: Node = _find(ship, name)
		if n == null:
			print("!! не найден: ", name)
			continue
		if n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			print("== ", name, " (MultiMesh x", mm.instance_count, ") mesh AABB: ", mm.mesh.get_aabb() if mm.mesh else "—")
			for i in mm.instance_count:
				var gp: Vector3 = n.global_transform * mm.get_instance_transform(i).origin
				var sc: Vector3 = mm.get_instance_transform(i).basis.get_scale()
				print("   [", i, "] gp=", gp, " от корабля: ", gp - sp, " scale=", sc)
		elif n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var aabb: AABB = mi.get_aabb()
			print("== ", name, " AABB лок: ", aabb)
			print("   центр мир: ", mi.global_transform * aabb.get_center(), " размер: ", aabb.size)
	quit()

func _find(n: Node, name: String) -> Node:
	if n.name == name:
		return n
	for c in n.get_children():
		var r := _find(c, name)
		if r:
			return r
	return null
