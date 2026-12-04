extends SceneTree
## Точные центры светящихся полос пульта: точки свечения в y-окне полос, кластеры по x — центр и разброс.

const HUE_MIN := 0.45
const HUE_MAX := 0.56
const SAT_MIN := 0.4
const VAL_MIN := 0.55
const STEPS := 10


static func glows(c: Color) -> bool:
	return c.h >= HUE_MIN and c.h <= HUE_MAX and c.s > SAT_MIN and c.v > VAL_MIN


func _init() -> void:
	var scene: PackedScene = load("res://models/pult-energii.glb")
	var n: Node3D = scene.instantiate()
	root.add_child(n)
	var mi: MeshInstance3D
	for c in n.find_children("*", "MeshInstance3D", true, false):
		mi = c
	var mesh := mi.mesh
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var img := Image.load_from_file("res://models/pult-energii_pult-energii-color.png")
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width()
	var h := img.get_height()

	# Все светящиеся точки в грубом окне полос по y
	var pts: Array[Vector3] = []
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		for i in STEPS + 1:
			for j in STEPS + 1 - i:
				var wa := 1.0 - float(i + j) / STEPS
				var wb := float(i) / STEPS
				var wc := float(j) / STEPS
				var uv := uvs[a] * wa + uvs[b] * wb + uvs[c] * wc
				var px := img.get_pixel(clampi(int(uv.x * w), 0, w - 1), clampi(int(uv.y * h), 0, h - 1))
				if not glows(px):
					continue
				var p := verts[a] * wa + verts[b] * wb + verts[c] * wc
				if p.y > 0.65 and p.y < 1.15 and p.z < -0.2:
					pts.append(p)
	print("точек в y-окне 0,65…1,15: ", pts.size())
	# Кластеры по x: сортировка, разрыв > 0,05 — новый кластер
	pts.sort_custom(func(a, b): return a.x < b.x)
	var clusters := []
	var cur: Array[Vector3] = []
	for p in pts:
		if not cur.is_empty() and p.x - cur[cur.size() - 1].x > 0.05:
			clusters.append(cur)
			cur = []
		cur.append(p)
	if not cur.is_empty():
		clusters.append(cur)
	print("кластеров: ", clusters.size())
	for cl in clusters:
		var xs := []
		var ys := []
		var zs := []
		for p in cl:
			xs.append(p.x)
			ys.append(p.y)
			zs.append(p.z)
		xs.sort()
		ys.sort()
		zs.sort()
		var medx: float = xs[xs.size() / 2]
		print("  n=", cl.size(),
			" x=[", snappedf(xs[0], 0.001), " … ", snappedf(xs[xs.size() - 1], 0.001), "] мед=",
			snappedf(medx, 0.001),
			" y=[", snappedf(ys[0], 0.001), " … ", snappedf(ys[ys.size() - 1], 0.001), "]",
			" z=[", snappedf(zs[0], 0.001), " … ", snappedf(zs[zs.size() - 1], 0.001), "]")
	quit()
