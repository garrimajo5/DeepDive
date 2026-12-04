extends SceneTree
## Зонд MOD-028: дерево узлов внешнего корпуса — имена, позиции, AABB (для переноса огней/дуг/прожектора).

func _init() -> void:
	var n: Node3D = (load("res://models/kovcheg-7-exterior.glb") as PackedScene).instantiate()
	_walk(n, 0, Transform3D.IDENTITY)
	n.free()
	quit()


func _walk(n: Node, depth: int, parent: Transform3D) -> void:
	var t := parent
	if n is Node3D:
		t = parent * (n as Node3D).transform
	if n is MeshInstance3D:
		var box: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
		print("%s%s | pos %s | aabb %s … %s" % ["  ".repeat(depth), n.name, str(t.origin), str(box.position), str(box.end)])
	else:
		print("%s%s%s" % ["  ".repeat(depth), n.name, " | pos " + str(t.origin) if n is Node3D else ""])
	for c in n.get_children():
		_walk(c, depth + 1, t)
