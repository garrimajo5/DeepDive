extends SceneTree
## Зонд MOD-028 (3): точные якоря для встройки — сечения корпуса по z (полуось x, верх/низ y),
## центр линзы рабочего прожектора, стёкла портов.

func _init() -> void:
	var n: Node3D = (load("res://models/kovcheg-7-exterior.glb") as PackedScene).instantiate()
	var body := n.get_node("Kovcheg_7") as MeshInstance3D
	var m := body.mesh
	# сечения основного объёма (surf 0) по z-полосам ±0,5 м
	var bands := {}
	for z in [-13.0, -11.0, -6.0, -2.0, 2.0, 7.0, 12.0, 13.5]:
		bands[z] = {"x": 0.0, "top": -99.0, "bot": 99.0}
	var lens_box := AABB()
	var lens_n := 0
	for s in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var is_lens: bool = m.surface_get_material(s).resource_name == "Work light"
		for v in vs:
			if is_lens:
				lens_box = lens_box.expand(v)
				lens_n += 1
				continue
			if s != 0:
				continue
			for z in bands:
				if absf(v.z - z) <= 0.5:
					bands[z]["x"] = maxf(bands[z]["x"], absf(v.x))
					bands[z]["top"] = maxf(bands[z]["top"], v.y)
					bands[z]["bot"] = minf(bands[z]["bot"], v.y)
	for z in bands:
		print("z=%5.1f | полуось x=%.2f | верх y=%.2f | низ y=%.2f" % [z, bands[z]["x"], bands[z]["top"], bands[z]["bot"]])
	print("линза Work light: центр %s, размер %s, вершин %d" % [str(lens_box.get_center()), str(lens_box.size), lens_n])
	for g in ["Glass_+0_00", "Glass_+1_15", "Glass_-1_15"]:
		var mi := body.get_node(g) as MeshInstance3D
		var box := mi.transform * mi.mesh.get_aabb()
		print("%s: центр %s, размер %s" % [g, str(box.get_center()), str(box.size)])
	n.free()
	quit()
