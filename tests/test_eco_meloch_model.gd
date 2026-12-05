extends TestCase
## Встройка #2198: загрузчики моделей мелочи MOD-031 (`svetlyak_model.gd`, `ognevka_model.gd`) — геометрия,
## разметка движения и карты по фактам приёмки (#2196, PR #2197) и notes MOD-031.


## Габарит набора вершин (max − min по осям).
static func _span(v: PackedVector3Array) -> Vector3:
	var lo := v[0]
	var hi := v[0]
	for p in v:
		lo = lo.min(p)
		hi = hi.max(p)
	return hi - lo


## Ближайшее расстояние от точки до вершин набора.
static func _nearest(v: PackedVector3Array, p: Vector3) -> float:
	var d := INF
	for q in v:
		d = minf(d, q.distance_to(p))
	return d


func test_svetlyak_mesh_matches_acceptance() -> void:
	eq(EcoSvetlyakModel.tris.size() / 3, EcoSvetlyakModel.TRIS, "светляк: число треугольников")
	eq(EcoSvetlyakModel.verts.size() > 0, true, "светляк: вершины есть")
	eq(EcoSvetlyakModel.norms.size(), EcoSvetlyakModel.verts.size(), "светляк: нормали на вершину")
	eq(EcoSvetlyakModel.uvs.size(), EcoSvetlyakModel.verts.size(), "светляк: развёртка на вершину")
	var s := _span(EcoSvetlyakModel.verts)
	near(s.x, EcoSvetlyakModel.SIZE.x, 0.01, "светляк: габарит X")
	near(s.y, EcoSvetlyakModel.SIZE.y, 0.01, "светляк: габарит Y")
	near(s.z, EcoSvetlyakModel.SIZE.z, 0.01, "светляк: габарит Z")
	var hi_z := -INF
	for p in EcoSvetlyakModel.verts:
		hi_z = maxf(hi_z, p.z)
	near(hi_z, EcoSvetlyakModel.MOUTH_Z, 0.02, "светляк: нос смотрит в +Z")
	ok(EcoSvetlyakModel.skin != null, "светляк: карта цвета")
	ok(EcoSvetlyakModel.mask != null, "светляк: маска полос")


func test_svetlyak_tail_markup() -> void:
	near(EcoSvetlyakModel.tail_bend(EcoSvetlyakModel.TAIL_FROM), 0.0, 1e-5, "светляк: изгиб у границы тела = 0")
	near(EcoSvetlyakModel.tail_bend(EcoSvetlyakModel.TAIL_TIP), 1.0, 1e-5, "светляк: изгиб у кончика = 1")
	near(EcoSvetlyakModel.tail_bend(EcoSvetlyakModel.MOUTH_Z), 0.0, 1e-5, "светляк: нос не гнётся")
	## задняя точка модели лежит на размеченном кончике хвоста (вершина — край веера, выше оси хвоста)
	var lo_z := INF
	for p in EcoSvetlyakModel.verts:
		lo_z = minf(lo_z, p.z)
	near(lo_z, EcoSvetlyakModel.TAIL_TIP, 0.01, "светляк: кончик хвоста у разметки notes")


func test_svetlyak_mesh_cached() -> void:
	var m := EcoSvetlyakModel.mesh()
	ok(m != null and m.get_surface_count() == 1, "светляк: меш из одной поверхности")
	eq(EcoSvetlyakModel.mesh(), m, "светляк: меш кэширован")


func test_ognevka_mesh_matches_acceptance() -> void:
	eq(EcoOgnevkaModel.tris.size() / 3, EcoOgnevkaModel.TRIS, "огнёвка: число треугольников")
	eq(EcoOgnevkaModel.norms.size(), EcoOgnevkaModel.verts.size(), "огнёвка: нормали на вершину")
	eq(EcoOgnevkaModel.uvs.size(), EcoOgnevkaModel.verts.size(), "огнёвка: развёртка на вершину")
	var s := _span(EcoOgnevkaModel.verts)
	near(s.x, EcoOgnevkaModel.SIZE.x, 0.01, "огнёвка: габарит X с усиками")
	near(s.y, EcoOgnevkaModel.SIZE.y, 0.01, "огнёвка: габарит Y с усиками")
	near(s.z, EcoOgnevkaModel.SIZE.z, 0.01, "огнёвка: габарит Z с усиками")
	ok(EcoOgnevkaModel.skin != null, "огнёвка: карта цвета")
	ok(EcoOgnevkaModel.mask != null, "огнёвка: маска пятен")


func test_ognevka_antenna_markup() -> void:
	## кончики усиков из notes лежат на вершинах модели и получают полный вес, основания — нулевой
	ok(_nearest(EcoOgnevkaModel.verts, EcoOgnevkaModel.ANT_TIP_L) < 0.02, "огнёвка: кончик левого усика на меше")
	ok(_nearest(EcoOgnevkaModel.verts, EcoOgnevkaModel.ANT_TIP_R) < 0.02, "огнёвка: кончик правого усика на меше")
	near(EcoOgnevkaModel.antenna_k(EcoOgnevkaModel.ANT_TIP_L), 1.0, 0.15, "огнёвка: вес кончика левого усика")
	near(EcoOgnevkaModel.antenna_k(EcoOgnevkaModel.ANT_TIP_R), 1.0, 0.15, "огнёвка: вес кончика правого усика")
	near(EcoOgnevkaModel.antenna_k(Vector3.ZERO), 0.0, 1e-5, "огнёвка: центр тела — не усик")
	near(EcoOgnevkaModel.antenna_k(EcoOgnevkaModel.TAIL_TIP), 0.0, 1e-5, "огнёвка: хвост — не усик")
	var n_ant := 0
	for p in EcoOgnevkaModel.verts:
		if EcoOgnevkaModel.antenna_k(p) > 0.5:
			n_ant += 1
	ok(n_ant >= 4, "огнёвка: на усиках есть вершины")
