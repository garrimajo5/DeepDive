extends TestCase
## Арка врат 07 — модель MOD-023 в сцене (#1757; до неё — временные блоки, #826): габарит, проход 48 × 22 м,
## блоки коллизии по силуэту модели, LOD, гнёзда снаружи, корабль не проходит сквозь опору, но проходит проходом.


func _c(dx: float, y: float, dz: float) -> Vector3:
	return Vector3(EcoGate.CENTER.x + dx, y, EcoGate.CENTER.y + dz)


func test_size_and_top_under_ice() -> void:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for b: AABB in GateArch.boxes():
		lo = lo.min(b.position)
		hi = hi.max(b.end)
	near(hi.x - lo.x, 120.0, 0.01, "ширина 120 м")
	near(hi.z - lo.z, 23.0, 0.01, "глубина 23 м")
	near(hi.y, GateArch.HEIGHT, 0.01, "рост модели")
	near(GateArch.floor_y(), Seabed.Layer.TROUGH_FLOOR, 0.5, "пол — дно жёлоба, 66 м")
	near(GateArch.floor_y() + hi.y, -GateArch.TOP_DEPTH, 0.5, "верх на 8 м")
	ok(GateArch.floor_y() + hi.y < Helm.Ship.CEILING, "верх ниже потолка хода")


## Проход модели 48 × 22 м пуст, выше него — плечи опор; свод проёма между плечами — до перемычки.
func test_passage_free() -> void:
	var f := GateArch.floor_y()
	eq(GateArch.PASS_HALF, 24.0, "полуширина прохода по модели")
	eq(GateArch.PASS_TOP, 22.0, "высота прохода по модели")
	for x in [-23.5, -12.0, 0.0, 12.0, 23.5]:
		for y in [0.5, 11.0, 21.5]:
			for z in [-11.0, 0.0, 11.0]:
				ok(not GateArch.inside(_c(x, f + y, z)), "проход пуст: %s %s %s" % [x, y, z])
	ok(GateArch.inside(_c(45.0, f + 10.0, 0.0)), "правая опора твёрдая")
	ok(GateArch.inside(_c(-45.0, f + 10.0, 0.0)), "левая опора твёрдая")
	ok(GateArch.inside(_c(-20.0, f + 25.0, 0.0)), "левое плечо над проходом")
	ok(GateArch.inside(_c(24.0, f + 25.0, 0.0)), "правое плечо над проходом")
	ok(not GateArch.inside(_c(3.0, f + 35.0, 0.0)), "проём между плечами пуст")
	ok(GateArch.inside(_c(3.0, f + 43.0, 0.0)), "перемычка над проёмом")


## Блоки идут по силуэту модели: в каждом блоке есть её вершины (не пустой объём), и не меньше 85 % вершин LOD0
## выше пола лежат в блоках с запасом 2,5 м (фактура Meshy бугристая).
func test_boxes_follow_model() -> void:
	var n: Node3D = (load(GateArch.MODEL) as PackedScene).instantiate()
	var mi := n.get_node("LOD0/LOD0_Mineral") as MeshInstance3D
	var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var boxes := GateArch.boxes()
	var filled: Array[int] = []
	filled.resize(boxes.size())
	var total := 0
	var covered := 0
	for i in range(0, v.size(), 7):
		var p: Vector3 = mi.transform * v[i]
		total += 1
		var got := false
		for k in boxes.size():
			if boxes[k].has_point(p):
				filled[k] += 1
			if boxes[k].grow(2.5).has_point(p):
				got = true
		if got:
			covered += 1
	for k in boxes.size():
		ok(filled[k] > 0, "в блоке %d есть модель" % k)
	ok(covered >= total * 0.85, "вершин модели в блоках: %d из %d" % [covered, total])
	n.free()


## Запас по высоте — корпус: под плечом (низ на 22 м от пола) центр корабля проходит не выше 22 − 4,8 м.
func test_hull_height_under_shoulder() -> void:
	var f := GateArch.floor_y()
	ok(not GateArch.hits(_c(-18.0, f + 22.0 - GateArch.SHIP_UP - 0.2, 0.0), 0.0), "под плечом корпус проходит")
	ok(GateArch.hits(_c(-18.0, f + 22.0 - GateArch.SHIP_UP + 0.2, 0.0), 0.0), "рубка задевает плечо")
	ok(GateArch.hits(_c(0.0, f + 41.0 - 2.0, 0.0), 0.0), "под перемычкой рубка задевает её")
	ok(not GateArch.hits(_c(3.0, f + 33.0, 0.0), 0.0), "середина проёма между плечами свободна")


func test_lod_ranges_no_gaps() -> void:
	for lite in [false, true]:
		var at := 0.0
		for i in 3:
			var r := GateArch.ranges(i, lite)
			if r.x < 0.0:
				continue
			near(r.x, at, 0.001, "LOD %d начинается, где кончился прежний (lite %s)" % [i, lite])
			at = r.y
		eq(at, 0.0, "последний LOD — без предела")
	ok(GateArch.ranges(0, true).x < 0.0, "«Экономно» — без LOD0")
	ok(GateArch.ranges(0, false).y > 100.0, "обычно LOD0 — вблизи")


func test_nests_outside_arch_and_dome_home_free() -> void:
	for i in GateDiag.NESTS.size():
		ok(not GateArch.inside(GateDiag.nest_pos(i) + Vector3.UP * 0.5), "гнездо %d перед аркой" % i)
	var h := EcoGate.CENTER + EcoDome.HOME_OFF
	ok(not GateArch.inside(Vector3(h.x, GateArch.floor_y() + 5.0, h.y)), "ниша купольника свободна")


func test_ship_through_passage_not_through_pillar() -> void:
	var ship := Helm.Ship.new()
	ship.ground = Seabed.height
	ship.solid = GateArch.hits
	ship.pos = _c(0.0, -58.0, 55.0)   # в жёлобе на проектных 58 м (#1757): выше — плечи арки
	ship.yaw = 0.0   # нос к −Z — вдоль прохода
	ship.in_thrust = 1.0
	for i in 600:
		ship.update(1.0 / 30.0)
	ok(ship.pos.z < EcoGate.CENTER.y - 20.0, "проходом прошёл насквозь: z %.1f" % ship.pos.z)
	var s2 := Helm.Ship.new()
	s2.ground = Seabed.height
	s2.solid = GateArch.hits
	s2.pos = _c(45.0, -52.0, 60.0)   # над склоном жёлоба, на высоте правой опоры (выше 28 м от пола там пусто)
	s2.yaw = 0.0
	s2.in_thrust = 1.0
	for i in 600:
		s2.update(1.0 / 30.0)
		ok(not GateArch.inside(s2.pos), "середина корабля не в опоре")
	ok(s2.pos.z > EcoGate.CENTER.y + GateArch.HALF_DEPTH, "в опору не вошёл: z %.1f" % s2.pos.z)


func test_turn_does_not_swing_stern_into_pillar() -> void:
	# #1847: корабль за аркой, бортом к ней (нос к −X, корма у правой опоры); разворот заводил корму в опору.
	# Поза калибрована под оболочку MOD-028 (#2109, этап 2): корма 8,41 м от центра (была 29) — корабль ближе
	# к арке (z −16): вдоль неё свободно (запас 2,5 м до расширенного блока), контакт кормой — с доворота ≈ 0,30 рад.
	var ship := Helm.Ship.new()
	ship.solid = GateArch.hits   # без дна: проверяем только твёрдое арки
	ship.pos = _c(30.0, GateArch.floor_y() + 12.0, -16.0)
	ship.yaw = PI / 2.0
	ok(not GateArch.hits(ship.pos, ship.yaw), "постановка: вдоль арки свободно")
	ok(GateArch.hits(ship.pos, ship.yaw - 0.5), "постановка: довернуть на 0,5 рад — корма в опоре")
	ship.in_turn = 1.0   # вправо: yaw убывает, корма идёт к арке (+Z)
	for i in 300:
		ship.update(1.0 / 30.0)
		if GateArch.hits(ship.pos, ship.yaw):
			ok(false, "корма вошла в опору на %.1f с, курс %.2f" % [i / 30.0, ship.yaw])
			return
	ok(ship.yaw > PI / 2.0 - 0.5 and ship.yaw < PI / 2.0 - 0.05, "довернул до опоры и встал: %.2f" % ship.yaw)
	ship.in_turn = -1.0
	for i in 90:
		ship.update(1.0 / 30.0)
	ok(ship.yaw > PI / 2.0, "от опоры поворот идёт: %.2f" % ship.yaw)


func test_without_solid_no_change() -> void:
	var ship := Helm.Ship.new()
	ship.ground = Seabed.height
	ship.pos = _c(45.0, -35.0, 60.0)
	ship.in_thrust = 1.0
	for i in 600:
		ship.update(1.0 / 30.0)
	ok(ship.pos.z < EcoGate.CENTER.y - 20.0, "без solid опора не мешает (прежний ход)")


func test_scene_has_arch_and_helm_solid() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(2)
	ok(main.gate_view != null and main.gate_view.is_inside_tree(), "арка в сцене")
	ok(main.helm.solid.is_valid(), "ход знает арку")
	var gv: GateView = main.gate_view
	eq(gv.get_parent(), main.ocean, "арка под океаном")
	near(gv.model.position.y, GateArch.floor_y(), 0.001, "модель стоит на полу жёлоба")
	near(gv.model.position.x, EcoGate.CENTER.x, 0.001, "в середине террасы по X")
	near(gv.model.position.z, EcoGate.CENTER.y, 0.001, "в середине террасы по Z")
	near(gv.model.rotation.y, 0.0, 0.001, "подход с +Z — как в файле")
	ok(gv.get_node_or_null("Чаши гнёзд") == null, "временных чаш нет — гнёзда на модели")
	for i in 3:
		for mi: MeshInstance3D in gv.lod_meshes(i):
			# #1757, кадр `37`: двусторонняя сетка в луче затеняла сама себя чёрными треугольниками — тело арки светом
			# отмели освещено, но в карту теней прожектора не идёт; тень от света сквозь лёд остаётся.
			eq(mi.layers, OceanView.LAYER_NOBEAM, "%s на слое отмели без тени прожектора" % mi.name)
			var spot: SpotLight3D = main.searchlight.spot
			ok(spot.light_cull_mask & mi.layers != 0, "%s: прожектор освещает" % mi.name)
			ok(spot.shadow_enabled and spot.shadow_caster_mask & mi.layers == 0, "%s: в тень прожектора не идёт" % mi.name)
			ok(main.ocean.sun.light_cull_mask & mi.layers != 0 and main.ocean.sun.shadow_caster_mask & mi.layers != 0,
				"%s: свет сквозь лёд освещает и кладёт её тень" % mi.name)
			ok(main.zap_light.light_cull_mask & mi.layers != 0, "%s: вспышка разряда освещает" % mi.name)
			var r := GateArch.ranges(i, main.gate_view.lite)
			near(mi.visibility_range_begin, maxf(r.x, 0.0), 0.001, "%s: начало LOD" % mi.name)
			near(mi.visibility_range_end, maxf(r.y, 0.0), 0.001, "%s: конец LOD" % mi.name)
			eq(mi.visibility_range_begin_margin + mi.visibility_range_end_margin, 0.0,
				"%s: без гистерезиса — после прыжка камеры в его полосе скрыты оба LOD" % mi.name)
	eq(gv.petals.size(), GateDiag.NESTS.size(), "створка на гнездо")
	for mi: MeshInstance3D in gv.petals + [gv.plate]:
		ok(mi.is_visible_in_tree(), "%s показана" % mi.name)
		eq(mi.layers, OceanView.LAYER_WORLD, "%s на слое отмели" % mi.name)
		ok(main.searchlight.spot.shadow_caster_mask & mi.layers != 0, "%s: односторонняя — тень прожектора бросает" % mi.name)
		near(mi.visibility_range_end, GateArch.DETAIL_END, 0.001, "%s: вдали не рисуется" % mi.name)
		eq(mi.visibility_range_end_margin, 0.0, "%s: без гистерезиса" % mi.name)
	# Створку гнезда купольника поворачивает его подъём, открытую в кампании — знание (#1757).
	main.lore.facts.erase(LayerLore.PETAL07)
	main.eco.dome.petal = 0.0
	main.gate_petal()
	near(gv.petals[EcoDome.NEST].rotation.x, 0.0, 0.001, "створка закрыта")
	main.eco.dome.petal = 0.5
	main.gate_petal()
	near(gv.petal(EcoDome.NEST), 0.5, 0.001, "купольник поднял наполовину — створка наполовину")
	near(gv.petals[EcoDome.NEST].rotation.x, GateArch.PETAL_TURN * 0.5, 0.001, "поворот по своей X")
	main.eco.dome.petal = 0.0
	main.lore.learn(LayerLore.PETAL07)
	main.gate_petal()
	near(gv.petal(EcoDome.NEST), 1.0, 0.001, "открыта в кампании — поднята и без купольника")
	for i in gv.petals.size():
		if i != EcoDome.NEST:
			near(gv.petals[i].rotation.x, 0.0, 0.001, "створка %d закрыта: её никто не открывал" % i)
	var shut: AABB = gv.petals[0].mesh.get_aabb()
	var up: Vector3 = Basis(Vector3.RIGHT, GateArch.PETAL_TURN) * shut.get_center()
	near(up.y - shut.get_center().y, 0.92, 0.1, "открытая створка поднята на ≈ 0,9 м (60°, #1757)")
	ok(up.z > 0.5, "и стоит перед лицом опоры, не в камне")
	main._apply_graphics(Graphics.ECONOMY)
	ok(gv.lite, "«Экономно» дошло до арки")
	for mi: MeshInstance3D in gv.lod_meshes(0):
		ok(not mi.visible, "«Экономно»: LOD0 не рисуется")
	for mi: MeshInstance3D in gv.lod_meshes(1):
		near(mi.visibility_range_begin, 0.0, 0.001, "«Экономно»: LOD1 вблизи")
	main.queue_free()
	await frames(1)


## Отчёт тестера c8b38fa, п. 4: со старта в окне вдали тёмный силуэт арки. Штатный туман давал ей базовый цвет ART-059
## (темнее воды со слоями ART-069 вокруг) — материалы арки пишут FOG слоями воды, как дно, и получают их числа.
func test_arch_fog_uses_water_layers() -> void:
	var sh := FileAccess.get_file_as_string("res://shaders/gate_arch.gdshader")
	ok(sh.contains("water_layers.gdshaderinc") and sh.contains("FOG = water_layers_fog("), "шейдер арки пишет слои в FOG")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(2)
	var gv: GateView = main.gate_view
	var o: OceanView = main.ocean
	var all: Array = gv.model.find_children("*", "MeshInstance3D", true, false)
	eq(gv.mats.size(), 4, "минерал, кабель, полипы и минерал створок — по материалу на все LOD")
	for mi: MeshInstance3D in all:
		var m := mi.get_surface_override_material(0) as ShaderMaterial
		ok(m != null, "%s — свой шейдер, не StandardMaterial3D" % mi.name)
		if m == null:
			continue
		ok(gv.mats.has(m), "%s: материал общий" % mi.name)
		ok(o.layer_mats().has(m), "%s: материал в слоях воды" % mi.name)
		near(float(m.get_shader_parameter("layer_density")), main.env.fog_density, 0.00001, "плотность — как туман сцены")
		var c: Vector3 = m.get_shader_parameter("layer_ice_color")
		near(c.z, WaterLayers.ICE.color.srgb_to_linear().b, 0.0001, "цвета слоёв переданы")
	o.apply_water(main.env, 45.0, Vector3.ZERO, 0.0)
	var mineral := gv.lod_meshes(0)[0] as MeshInstance3D
	for mi: MeshInstance3D in gv.lod_meshes(0):
		if String(mi.name).ends_with("Mineral"):
			mineral = mi
	var m0 := mineral.get_surface_override_material(0) as ShaderMaterial
	if m0:
		ok(m0.get_shader_parameter("albedo_tex") != null, "минерал — с картой цвета модели")
		ok(m0.get_shader_parameter("normal_tex") != null, "и с нормалями")
		near(float(m0.get_shader_parameter("layer_density")), main.env.fog_density, 0.00001, "новая глубина — новый туман")
		near(float(m0.get_shader_parameter("layer_gain")), float(o.seabed_mat.get_shader_parameter("layer_gain")), 0.00001,
			"сила слоёв как у дна")
	eq(o.layer_mats().size(), 7, "дно, лёд, дальняя вода и четыре материала арки — без повторов")
	main.queue_free()
	await frames(1)


## Створки темнее опоры (#1757, проба контраста): свой материал на том же шейдере и картах, тон лица и кромок ниже 1,
## без свечения; тело арки и табличка — прежним цветом карты.
func test_petals_stand_out_from_pier() -> void:
	var gv := GateView.new()
	var body := gv.plate.get_surface_override_material(0) as ShaderMaterial
	ok(gv.petal_mat != null and gv.petal_mat != body, "у створок свой материал, не минерал опоры")
	if gv.petal_mat == null:
		gv.free()
		return
	for mi in gv.petals:
		ok(mi.get_surface_override_material(0) == gv.petal_mat, "%s — материал створок" % mi.name)
	ok(gv.mats.has(gv.petal_mat), "материал створок — в списке: получит слои воды")
	ok(gv.petal_mat.shader == body.shader, "тот же шейдер — новых сборок нет")
	ok(gv.petal_mat.get_shader_parameter("albedo_tex") == body.get_shader_parameter("albedo_tex"), "та же карта минерала")
	near(float(gv.petal_mat.get_shader_parameter("tone")), GateArch.PETAL_TONE, 0.0001, "тон лица")
	near(float(gv.petal_mat.get_shader_parameter("tone_in")), GateArch.PETAL_TONE_IN, 0.0001, "тон кромок и изнанки")
	ok(GateArch.PETAL_TONE < 0.7 and GateArch.PETAL_TONE > 0.3, "лицо заметно темнее опоры, но не чёрное — минерал")
	ok(GateArch.PETAL_TONE_IN < GateArch.PETAL_TONE and GateArch.PETAL_TONE_IN > 0.15, "кромка и изнанка темнее лица: поднятая створка — тёмная полоса")
	near(float(gv.petal_mat.get_shader_parameter("rough")), GateArch.PETAL_ROUGH, 0.0001, "шероховатость — из таблицы")
	ok(body.get_shader_parameter("tone") == null or is_equal_approx(float(body.get_shader_parameter("tone")), 1.0), "опора — цветом карты")
	var glow = gv.petal_mat.get_shader_parameter("glow")
	ok(glow == null or Color(glow.r, glow.g, glow.b).is_equal_approx(Color.BLACK), "без свечения")
	var sh := FileAccess.get_file_as_string("res://shaders/gate_arch.gdshader")
	ok(sh.contains("mix(tone, tone_in, inner)"), "шейдер красит по стороне плиты")
	gv.free()


## Открытая створка — 60° (#1757, ГД и уровни 15.11): при 90° из окна видно ребро плиты (0,12 м), при 60° — её
## площадь, а устье под ней остаётся открытым. Меряем саму плиту: углы её AABB, повёрнутые вокруг оси узла.
func test_open_petal_shows_its_face() -> void:
	near(rad_to_deg(GateArch.PETAL_TURN), -60.0, 0.001, "угол открытой створки в игре")
	var gv := GateView.new()
	var shut: AABB = gv.petals[0].mesh.get_aabb()
	var turn := Basis(Vector3.RIGHT, GateArch.PETAL_TURN)
	var lo := INF
	var hi := -INF
	for i in 8:
		var y: float = (turn * shut.get_endpoint(i)).y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	ok(hi - lo > 0.6, "плита видна площадью, не ребром: по высоте %.2f м" % (hi - lo))
	ok(lo > shut.get_center().y + 0.4, "низ плиты выше середины гнезда — устье открыто: %.2f м" % (lo - shut.get_center().y))
	var hidden := (shut.end.y - lo) / shut.size.y
	ok(hidden < 0.2, "плита закрывает меньше пятой части устья: %.0f %%" % (hidden * 100.0))
	gv.free()


## Угол открытой створки — число вида (#1757, проба 60° против 90°): в игре — `GateArch.PETAL_TURN`, проба снимка
## ставит свой; доля `petal` считается от него же, закрытая створка от угла не зависит.
func test_petal_open_angle_is_view_number() -> void:
	var gv := GateView.new()
	near(gv.turn, GateArch.PETAL_TURN, 0.0001, "в игре — угол из таблицы")
	gv.set_petal(0, 1.0)
	near(gv.petals[0].rotation.x, GateArch.PETAL_TURN, 0.0001, "открыта — на полный угол")
	gv.turn = -deg_to_rad(60.0)
	gv.set_petal(0, 1.0)
	near(rad_to_deg(gv.petals[0].rotation.x), -60.0, 0.001, "проба: открыта на 60°")
	near(gv.petal(0), 1.0, 0.0001, "доля — от своего угла")
	gv.set_petal(0, 0.5)
	near(rad_to_deg(gv.petals[0].rotation.x), -30.0, 0.001, "половина подъёма — половина угла")
	gv.set_petal(0, 0.0)
	near(gv.petals[0].rotation.x, 0.0, 0.0001, "закрыта — на лице опоры")
	near(gv.petals[1].rotation.x, 0.0, 0.0001, "соседние створки не тронуты")
	gv.free()


## Ободковый (френель) свет арки (план графики, этап 3 — силуэт читается в полумраке): кромка по геометрической
## нормали (двусторонняя сетка — |N·V|) в EMISSION, числа из `GateArch.RIM_*`; створки — без ободка (ГД 14.11:
## «без свечения»); «Экономно» — слабее вдвое; пик эмиссии ниже порога bloom (0,9, `Main._build_world`) —
## кромка светится, а не цветёт пятном.
func test_rim_light_edges() -> void:
	var sh := FileAccess.get_file_as_string("res://shaders/gate_arch.gdshader")
	ok(sh.contains("1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)))"), "кромка по геометрической нормали, обе стороны грани")
	ok(sh.contains("rim_color * rim_e * rim_gain"), "ободок добавлен в эмиссию")
	var gv := GateView.new()
	var seen := 0
	for m in gv.mats:
		if m == gv.petal_mat:
			near(float(m.get_shader_parameter("rim_gain")), 0.0, 0.0001, "створки без ободка (ГД 14.11)")
			continue
		seen += 1
		var c: Color = m.get_shader_parameter("rim_color")
		near(c.r, GateArch.RIM_COLOR.r, 0.0001, "цвет ободка из таблицы")
		near(c.g, GateArch.RIM_COLOR.g, 0.0001, "цвет ободка из таблицы")
		near(c.b, GateArch.RIM_COLOR.b, 0.0001, "цвет ободка из таблицы")
		near(float(m.get_shader_parameter("rim_power")), GateArch.RIM_POWER, 0.0001, "теснота кромки из таблицы")
		near(float(m.get_shader_parameter("rim_gain")), GateArch.RIM_GAIN, 0.0001, "сила ободка из таблицы")
	eq(seen, 3, "минерал, кабель и полипы — с ободком (створки — без)")
	var peak := GateArch.RIM_COLOR.get_luminance() * GateArch.RIM_GAIN
	ok(peak < 0.9 and peak > 0.05, "пик ободка %.2f — заметен, но ниже порога bloom" % peak)
	gv.set_lite(true)
	near(float(gv.mats[0].get_shader_parameter("rim_gain")), GateArch.RIM_GAIN * GateArch.RIM_LITE, 0.0001,
		"«Экономно» — ободок слабее")
	near(float(gv.petal_mat.get_shader_parameter("rim_gain")), 0.0, 0.0001, "створки и в «Экономно» без ободка")
	gv.set_lite(false)
	near(float(gv.mats[0].get_shader_parameter("rim_gain")), GateArch.RIM_GAIN, 0.0001, "обратно — полный ободок")
	gv.free()
