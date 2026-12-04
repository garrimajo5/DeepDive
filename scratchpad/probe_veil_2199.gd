extends SceneTree
## Зонд #2199: какие вершины щупалец «прыгают» на оболочке MOD-028 (test_hull_parts_tentacles).
## Копия цикла теста с журналом прыжков: шаг, вершина, точки, борт, локальные координаты, hull_half.
const FLAT := -40.0
const FAR := Vector3(500, -30, 500)


static func _flat(_x: float, _z: float) -> float:
	return FLAT


func _init() -> void:
	var w := EcoWorld.new()
	w.ground = _flat
	w.ship.pos = FAR
	var vv := w.add(EcoVeil.new([Vector2(0, 0)] as Array[Vector2])) as EcoVeil
	var vl: EcoVeil.Veil = vv.veils[0]
	var m := VeilView.build_tentacles_all([vl])
	var arr := m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var params := VeilView.tentacle_params()
	var flow := Vector3(0.2, 0, -0.22)
	var dt := 1.0 / 30.0
	var yaw := 0.35
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var prev := PackedVector3Array()
	prev.resize(v.size())
	var view := VeilView.new(vv)
	root.add_child(view)
	var jump := 0
	var fresh := true
	var n := int(100.0 / 6.0 / dt)
	print("HULL_A=%.2f HULL_B=%.2f Z0=%.2f Z1=%.2f CENTER_Y=%.2f вершин=%d" % [
		EcoVeil.HULL_A, EcoVeil.HULL_B, EcoVeil.HULL_Z0, EcoVeil.HULL_Z1, HullPlan.CENTER_Y, v.size()])
	for s in n:
		var t := 30.0 + s * dt
		var ship := vl.p + Vector3(1.2, -10.0, 0.0) - fwd * 50.0 + fwd * (s * 6.0 * dt)
		var custom := Color(EcoVeil.pulse(vl, t).x, vl.ph, vl.index, vl.w / EcoVeil.PULSE_W)
		view.sync(t, ship, yaw, flow)
		var lp := EcoHull.to_ship(vl.p, ship, yaw)
		var far := absf(lp.x) > 40.0 or absf(lp.z) > 45.0
		if far:
			fresh = true
			continue
		for i in v.size():
			var plain := VeilView.instance_point(v[i], uv[i], uv2[i].x, custom, vl.p, t, params, flow, 1.0, vl.drag)
			var got := VeilView.instance_point(v[i], uv[i], uv2[i].x, custom, vl.p, t, params, flow, 1.0, vl.drag,
				true, ship, yaw, view.sides[int(uv[i].x)])
			if not fresh and got.distance_to(prev[i]) > 1.5:
				jump += 1
				var l := EcoHull.to_ship(plain, ship, yaw)
				print("шаг %d вершина %d (нить %d звено %d): прыжок %.2f м, борт %.0f, лок(x %.1f y %.1f z %.1f), half %.2f, plain %s → got %s" % [
					s, i, int(uv[i].x), int(uv[i].y), got.distance_to(prev[i]), view.sides[int(uv[i].x)],
					l.x, l.y, l.z, EcoVeil.hull_half(l), prev[i], got])
			prev[i] = got
		fresh = false
	print("всего прыжков: %d" % jump)
	quit()
