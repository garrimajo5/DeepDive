extends SceneTree
## Проба: как COLOR с разметкой ног доезжает до меша (отрицательные и > 1 значения).


func _initialize() -> void:
	var mat := ShaderMaterial.new()
	var m := EcoGrotModel.mesh(mat)
	var arr := m.surface_get_arrays(0)
	print("COLOR в массивах: ", arr[Mesh.ARRAY_COLOR] == null)
	var col := arr[Mesh.ARRAY_COLOR] as PackedColorArray
	print("colors: ", col.size())
	var nz := 0
	var maxv := -1e9
	var minv := 1e9
	for c in col:
		if c.r != 0.0 or c.g != 0.0 or c.b != 0.0:
			nz += 1
		maxv = maxf(maxv, maxf(c.r, maxf(c.g, c.b)))
		minv = minf(minv, minf(c.r, minf(c.g, c.b)))
	print("ненулевых: ", nz, " макс: ", maxv, " мин: ", minv)
	print("col[999] = ", col[999], " legs[999] = ", EcoGrotModel.legs[999])
	for i in EcoGrotModel.legs.size():
		if EcoGrotModel.legs[i].y > 0.99:
			print("полный вес ", i, ": legs = ", EcoGrotModel.legs[i], " col = ", col[i])
			break
	quit()
