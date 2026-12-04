extends SceneTree
## Зонд MOD-028 (2): поверхности меша корпуса — материал и AABB каждой (линза прожектора, стёкла).

func _init() -> void:
	var n: Node3D = (load("res://models/kovcheg-7-exterior.glb") as PackedScene).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		for s in m.get_surface_count():
			var mat := m.surface_get_material(s)
			var a: Array = m.surface_get_arrays(s)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var box := AABB()
			for v in vs:
				box = box.expand((mi as MeshInstance3D).transform * v)
			print("%s surf %d | mat %s | aabb %s … %s" % [mi.name, s, mat.resource_name if mat != null else "?", str(box.position), str(box.end)])
	n.free()
	quit()
