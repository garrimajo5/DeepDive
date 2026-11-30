extends TestCase
## Модель гротовика MOD-026 (EcoGrotModel, встройка #2107): разбор GLB — один меш, бюджет, габариты, оси (голова
## в +Z, pivot на кромке купола); разметка ног (6 ног, треноги, мягкие веса; голова и купол — чистое тело);
## поза posed — та же формула, что в шейдере GrotView (поворот ноги вокруг бедра, подъём стопы, поджатие, вдох).


## Вершина ноги k с весом не ниже wmin, ближайшая к стопе (максимум подъёма и выноса).
static func _leg_vert(k: int, wmin := 0.999) -> int:
	var best := -1
	for i in EcoGrotModel.legs.size():
		var l := EcoGrotModel.legs[i]
		if int(l.z + 0.5) == k and l.y >= wmin and (best < 0 or EcoGrotModel.rest[i].distance_to(
				EcoGrotModel.FEET[k]) < EcoGrotModel.rest[best].distance_to(EcoGrotModel.FEET[k])):
			best = i
	return best


## Самая высокая вершина тела (без веса ноги) — верх рифа.
static func _body_vert() -> int:
	var best := -1
	for i in EcoGrotModel.rest.size():
		if EcoGrotModel.legs[i].y <= 0.0 and (best < 0 or EcoGrotModel.rest[i].y > EcoGrotModel.rest[best].y):
			best = i
	return best


func test_model_budget_and_axes() -> void:
	eq(EcoGrotModel.tris_n, 6635, "треугольников по разбору GLB")
	ok(EcoGrotModel.tris_n <= 6800, "в бюджете заказа MOD-026")
	eq(EcoGrotModel.rest.size(), 5734, "вершин")
	ok(EcoGrotModel.skin != null and EcoGrotModel.normal_map != null and EcoGrotModel.glow_map != null,
		"три карты на месте")
	eq(EcoGrotModel.uvs.size(), EcoGrotModel.rest.size(), "развёртка цвета на каждую вершину")
	eq(EcoGrotModel.uv2s.size(), EcoGrotModel.rest.size(), "второй UV (эмиссия) на каждую вершину")
	eq(EcoGrotModel.tris.size(), EcoGrotModel.tris_n * 3, "индексы сходятся")
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for v in EcoGrotModel.rest:
		lo = lo.min(v)
		hi = hi.max(v)
	near(lo.y, -1.152, 1e-3, "подошвы на −1,15 (встанут на дно при lift = 1)")
	near(hi.y, 1.371, 1e-3, "верх рифа")
	ok(hi.x <= 3.01 and lo.x >= -3.01, "бока в ±3 м")
	ok(hi.z <= 3.01 and lo.z >= -3.01, "нос и хвост в ±3 м")
	# бёдра и стопы из notes MOD-026: левый борт −X, правый +X; порядок спереди назад
	for k in 6:
		var side := -1.0 if k < 3 else 1.0
		ok(signf(EcoGrotModel.HIPS[k].x) == side and signf(EcoGrotModel.FEET[k].x) == side,
			"нога %d на своём борту" % k)
		ok(EcoGrotModel.FEET[k].z > EcoGrotModel.FEET[k + (1 if k % 3 < 2 else -2)].z or k % 3 == 2,
			"нога %d — спереди назад" % k)
		ok(EcoGrotModel.HIPS[k].y > EcoGrotModel.FEET[k].y, "бедро выше стопы: %d" % k)


## Разметка: у каждой из 6 ног свои вершины с полным весом; веса 0…1; тренога — знак как у leg_step вида;
## голова под передним ободом и верх купола с рифом — чистое тело (ноги их не тянут).
func test_leg_markup() -> void:
	for k in 6:
		ok(EcoGrotModel.leg_verts(k) >= 50, "нога %d размечена: %d вершин с весом" % [k, EcoGrotModel.leg_verts(k)])
		ok(EcoGrotModel.leg_verts(k, 0.999) >= 20, "у ноги %d есть мясо с полным весом" % k)
	var head_clear := true
	var dome := 0
	for i in EcoGrotModel.rest.size():
		var r := EcoGrotModel.rest[i]
		var l := EcoGrotModel.legs[i]
		ok(l.y >= -1e-6 and l.y <= 1.0 + 1e-6, "вес в 0…1")
		if l.y > 0.0:
			var k := int(l.z + 0.5)
			ok(k >= 0 and k < 6, "номер ноги на месте")
			eq(int(l.x), EcoGrotModel.tripod(k), "тренога ноги %d — как у формы" % k)
			ok(r.y < EcoGrotModel.LEG_TOP, "крашеное — ниже верха ног")
			if r.z > 2.3 and r.y > -0.6 and l.y >= 0.5:
				head_clear = false
		elif r.y > 1.0:
			dome += 1
	ok(head_clear, "голова под ободом — без веса ноги")
	ok(dome > 100, "верх купола и риф — тело (%d вершин)" % dome)
	# треноги вида и модели совпадают: чётные (0, 2, 4) против нечётных
	for k in 6:
		eq(EcoGrotModel.tripod(k), 1 if k % 2 == 0 else -1, "тренога %d" % k)


## Меш для GrotView: одна поверхность, разметка доезжает в COLOR, материал — общий видовый, кэш один.
func test_mesh_markup_in_color() -> void:
	var mat := ShaderMaterial.new()
	var m := EcoGrotModel.mesh(mat)
	eq(m.get_surface_count(), 1, "одна поверхность")
	eq(m.surface_get_material(0), mat, "материал вида")
	ok(EcoGrotModel.mesh(mat) == m, "меш закэширован")
	var arr := m.surface_get_arrays(0)
	eq((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, 6635, "треугольников в меше")
	eq((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), 5734, "вершин")
	ok(arr[Mesh.ARRAY_TEX_UV2] != null, "второй UV доехал")
	var col := arr[Mesh.ARRAY_COLOR] as PackedColorArray
	eq(col.size(), EcoGrotModel.legs.size(), "разметка на каждую вершину")
	# цвета вершин — байты 0…1: тренога (x + 1) / 2, вес как есть (шаг 1/255), номер ноги / 6
	for i in [0, 7, 100, 999, 2500, 5733]:
		var c := col[i]
		var l := EcoGrotModel.legs[i]
		near(c.r * 2.0 - 1.0, l.x, 0.02, "тренога в COLOR: %d" % i)
		near(c.g, l.y, 0.02, "вес в COLOR: %d" % i)
		eq(int(c.b * 6.0 + 0.5), int(l.z + 0.5), "нога в COLOR: %d" % i)
	var box := m.custom_aabb
	ok(box.position.y < -1.3 and box.end.y > 1.5, "рамка с запасом на шаг и вдох")


## Покой (шаг 0, ноги выпущены, без вдоха) — поза совпадает с GLB.
func test_posed_zero_is_rest() -> void:
	for i in [0, 7, 100, 999, 2500, 5733]:
		var p := EcoGrotModel.posed(i, 1.3, 0.0, 1.0, Vector2.ONE, GrotView.LEG_SWING, GrotView.LEG_LIFT)
		near(p.distance_to(EcoGrotModel.rest[i]), 0.0, 1e-5, "покой — как в GLB: %d" % i)


## Шаг: на фазе π/2 стопа ноги 0 (тренога +1) уходит вперёд (+z, к голове), ноги 1 — назад; на фазе 0 стопа
## поднята на LEG_LIFT пропорционально глубине под бедром; без шага — всё на месте.
func test_posed_leg_swings_and_lifts() -> void:
	var i0 := _leg_vert(0)
	var i1 := _leg_vert(1)
	ok(i0 >= 0 and i1 >= 0, "вершины стоп с полным весом найдены")
	var r0 := EcoGrotModel.rest[i0]
	var fwd := EcoGrotModel.posed(i0, PI / 2.0, 1.0, 1.0, Vector2.ONE, GrotView.LEG_SWING, GrotView.LEG_LIFT)
	ok(fwd.z > r0.z + 0.15, "стопа ноги 0 вынесена вперёд: %+.2f" % (fwd.z - r0.z))
	var back := EcoGrotModel.posed(i1, PI / 2.0, 1.0, 1.0, Vector2.ONE, GrotView.LEG_SWING, GrotView.LEG_LIFT)
	ok(back.z < EcoGrotModel.rest[i1].z - 0.15, "нога 1 — в противофазе: %+.2f" % (back.z - EcoGrotModel.rest[i1].z))
	var up := EcoGrotModel.posed(i0, 0.0, 1.0, 1.0, Vector2.ONE, GrotView.LEG_SWING, GrotView.LEG_LIFT)
	ok(up.y > r0.y + GrotView.LEG_LIFT * 0.8, "стопа поднята на переносе: %+.2f" % (up.y - r0.y))
	near(up.z - r0.z, 0.0, 0.05, "на переносе — без сдвига назад")
	# полшага — половина размаха (как k в leg_step)
	var half := EcoGrotModel.posed(i0, PI / 2.0, 0.5, 1.0, Vector2.ONE, GrotView.LEG_SWING, GrotView.LEG_LIFT)
	near(half.z - r0.z, (fwd.z - r0.z) * 0.5, 0.06, "полшага — половина выноса")
	# частичный вес (граница нога/купол) гнётся частично — сетка не рвётся
	var soft := -1
	for i in EcoGrotModel.legs.size():
		var l := EcoGrotModel.legs[i]
		if int(l.z + 0.5) == 0 and l.y > 0.3 and l.y < 0.7:
			soft = i
			break
	ok(soft >= 0, "пограничная вершина с полувесом есть")
	var sf := EcoGrotModel.posed(soft, PI / 2.0, 1.0, 1.0, Vector2.ONE, GrotView.LEG_SWING, GrotView.LEG_LIFT)
	var w := EcoGrotModel.legs[soft].y
	near(sf.z - EcoGrotModel.rest[soft].z, (fwd.z - r0.z) * w, 0.08, "полувес — половинный изгиб")


## Поджатие ног (испуг): y ноги множится на tuck, тело не трогает. Дыхание — тело выше и шире, ноги не дышат.
func test_posed_tuck_and_breath() -> void:
	var i0 := _leg_vert(0)
	var r0 := EcoGrotModel.rest[i0]
	var t := EcoGrotModel.posed(i0, 0.0, 0.0, 0.35, Vector2.ONE, GrotView.LEG_SWING, GrotView.LEG_LIFT)
	near(t.y, r0.y * 0.35, 1e-4, "нога поджата под купол")
	near(t.x, r0.x, 1e-5, "по борту не съехала")
	var ib := _body_vert()
	ok(ib >= 0, "вершина тела найдена")
	var rb := EcoGrotModel.rest[ib]
	var tb := EcoGrotModel.posed(ib, 0.0, 0.0, 0.35, Vector2.ONE, GrotView.LEG_SWING, GrotView.LEG_LIFT)
	near(tb.distance_to(rb), 0.0, 1e-5, "поджатие тело не трогает")
	var b := EcoGrotModel.posed(ib, 0.0, 0.0, 1.0, Vector2(1.02, 1.04), GrotView.LEG_SWING, GrotView.LEG_LIFT)
	near(b.x, rb.x * 1.02, 1e-5, "купол шире на вдохе")
	near(b.y, rb.y * 1.04, 1e-5, "и выше")
	near(b.z, rb.z, 1e-5, "длина та же — голова на месте")
	var l := EcoGrotModel.posed(i0, 0.0, 0.0, 1.0, Vector2(1.02, 1.04), GrotView.LEG_SWING, GrotView.LEG_LIFT)
	near(l.distance_to(r0), 0.0, 1e-5, "нога не дышит")
