extends TestCase
## Корпус снаружи (HullMesh, HullView): тело — GLB MOD-028 (#2109, этап 1) с материалами модели (CULL_BACK —
## изнутри не виден); процедурные формы HullPlan (краски, плитка, износ) — ядро для этапа 4.


func _faces_out(b: HullMesh.Builder) -> bool:
	for t in b.triangles():
		var a := b.pos[b.idx[t * 3]]
		var c1 := b.pos[b.idx[t * 3 + 1]]
		var c2 := b.pos[b.idx[t * 3 + 2]]
		var n := b.nor[b.idx[t * 3]] + b.nor[b.idx[t * 3 + 1]] + b.nor[b.idx[t * 3 + 2]]
		if (c1 - a).cross(c2 - a).dot(n) > 1e-9:   # по CLAUDE.md (b − a) × (c − a) смотрит внутрь
			return false
	return true


func test_unit_forms_face_out() -> void:
	for f in HullPlan.Form.values():
		var b := HullMesh.unit(f)
		ok(b.triangles() > 0, "форма %d построена" % f)
		ok(_faces_out(b), "форма %d: лицевые стороны наружу" % f)
	# у выпуклых форм нормали смотрят от центра
	for f in [HullPlan.Form.CUBE, HullPlan.Form.SPHERE, HullPlan.Form.CAPSULE, HullPlan.Form.CYLINDER, HullPlan.Form.FRUSTUM]:
		var b := HullMesh.unit(f)
		var good := true
		for i in b.pos.size():
			good = good and (b.pos[i].length() < 1e-6 or b.nor[i].dot(b.pos[i]) > -1e-6)
		ok(good, "форма %d: нормали от центра" % f)


func test_unit_sizes() -> void:
	var cube := HullMesh.unit(HullPlan.Form.CUBE)
	var box := AABB(cube.pos[0], Vector3.ZERO)
	for p in cube.pos:
		box = box.expand(p)
	ok(box.size.is_equal_approx(Vector3.ONE), "куб 1 м")
	var dome := HullMesh.unit(HullPlan.Form.DOME)
	var low := INF
	for p in dome.pos:
		low = minf(low, p.y)
	near(low, -0.25, 1e-4, "купол срезан на y = −0,25")


func test_paints_and_parts() -> void:
	var count := 0
	for part in HullPlan.parts():
		if HullMesh.drawn(part):
			count += 1
	eq(count, 5, "оболочка MOD-028: корпус, рельс, нос, корма и срез кормы (этап 2, #2109)")
	var total := 0
	for paint in HullMesh.paints():
		var b := HullMesh.paint_builder(paint)
		ok(_faces_out(b), "краска %d: собранный меш лицом наружу" % paint)
		total += b.triangles()
	for part in HullPlan.parts():
		if HullMesh.moving(part):
			total += HullMesh.part_builder(part).triangles()
	ok(total < 12000, "корпус легче 12 тыс. треугольников: %d" % total)
	ok(HullMesh.glow(HullPlan.Paint.WINDOW) > 0.0 and HullMesh.glow(HullPlan.Paint.METAL) == 0.0, "окна светятся, металл — нет")


func test_body_mesh_matches_plan() -> void:
	# меш основных объёмов лежит на поверхности форм HullPlan (по ним существа обходят корабль):
	# чуть внутрь от середины треугольника — внутри детали, чуть наружу — снаружи
	for part in HullPlan.parts():
		if not (part.piece in [HullPlan.Piece.BODY, HullPlan.Piece.NOSE, HullPlan.Piece.STERN]):
			continue
		var b := HullMesh.Builder.new()
		b.merge(HullMesh.unit(part.form), part.xform())
		var good := 0
		for t in b.triangles():
			var i := t * 3
			var c := (b.pos[b.idx[i]] + b.pos[b.idx[i + 1]] + b.pos[b.idx[i + 2]]) / 3.0
			var n := (b.nor[b.idx[i]] + b.nor[b.idx[i + 1]] + b.nor[b.idx[i + 2]]).normalized()
			if part.contains(c - n * 0.03) and not part.contains(c + n * 0.3):   # снаружи — с запасом на прогиб хорды
				good += 1
		ok(good > b.triangles() * 0.9, "%s: меш на поверхности формы (%d из %d)" % [part.name, good, b.triangles()])


func test_motion() -> void:
	var m := HullMesh.Motion.new()
	for i in 90:
		m.update(1.0 / 30.0, 1.0, 1.0, 1.0)
	ok(m.spin > 0.9 and m.spin <= 1.0, "роторы раскрутились за тягой: %.2f" % m.spin)
	ok(m.pitch > 24.0, "рули встали на всплытие: %.1f°" % m.pitch)
	ok(m.rotor_angle_of(-1.0) == -m.rotor_angle, "роторы бортов навстречу")
	for i in 150:
		m.update(1.0 / 30.0, 1.0, 0.0, 0.0)
	ok(m.spin < 0.01, "без энергии двигателей роторы встали")
	ok(absf(m.pitch) < 0.5, "рули вернулись")


## AABB одной поверхности меша (для проверки размера эмиссионной линзы).
func _surface_aabb(mesh: Mesh, s: int) -> AABB:
	var vs: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
	var a := AABB(vs[0], Vector3.ZERO)
	for v in vs:
		a = a.expand(v)
	return a


func test_scene_hull() -> void:
	# тело — GLB MOD-028 (#2109, этап 1): порты против контрольной точки глаза модели (kovcheg-7-model.md),
	# роторов и рулей нет (у v3 внутренние каналы), материалы с CULL_BACK — изнутри корпус не виден
	var main: Main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(1)
	var hull := main.hull
	ok(hull != null and hull.get_parent() == main.ship, "корпус едет с кораблём")
	eq(hull.body.name, &"Kovcheg_7", "тело — узел GLB MOD-028")
	ok(hull.body.mesh.resource_path.begins_with(HullView.MODEL), "меш из kovcheg-7-exterior.glb")
	eq(hull.body.layers, OceanView.LAYER_WORLD, "корпус на слое отмели: его освещают лёд и прожектор")
	eq(hull.rotors.size(), 0, "роторов нет — у v3 внутренние каналы движителей")
	eq(hull.rudders.size(), 0, "рулей глубины нет")
	var glb := hull.get_node("Корпус снаружи")
	for mi in glb.find_children("*", "MeshInstance3D", true, false):
		for s in (mi as MeshInstance3D).mesh.get_surface_count():
			var m := (mi as MeshInstance3D).get_surface_override_material(s)
			if m is StandardMaterial3D:
				eq((m as StandardMaterial3D).cull_mode, BaseMaterial3D.CULL_BACK,
					"%s: изнутри корпус не виден" % (mi as MeshInstance3D).name)
	var glass := glb.find_child("Glass_+0_00", true, false) as MeshInstance3D
	ok(glass != null, "центральный порт в сцене")
	var c: Vector3 = main.ship.to_local(glass.global_transform * glass.get_aabb().get_center())
	near(c.x, 0.0, 0.01, "порт на оси корабля")
	near(c.y, 1.33, 0.01, "порт на высоте глаза")
	near(c.z, -13.89, 0.01, "порт на носу модели")
	var eye := Vector3(0.0, 1.33, -11.80)   # контрольная точка глаза пилота модели
	ok(eye.z > c.z, "глаз за стеклом")
	near(eye.z - c.z, 2.09, 0.05, "глаз в 2,1 м за стеклом")
	near(glass.get_aabb().size.x, 1.088, 0.01, "порт Ø1,088")
	var emit := 0
	for s in hull.body.mesh.get_surface_count():
		var m := hull.body.get_surface_override_material(s) as StandardMaterial3D
		if m != null and m.emission_enabled:
			emit += 1
			var a := _surface_aabb(hull.body.mesh, s)
			ok(a.size.length() < 1.0, "эмиссия «%s» — линза-диск, не полоса вдоль киля (ГД 29.11)" % m.resource_name)
	eq(emit, 1, "у тела светится только линза прожектора")
	hull.set_lights(Vector3(0.0, 1.33, -4.85), 0.0, 100.0, 1.0, -1.0)
	ok(not glb.visible, "камера в кресле — корпус скрыт целиком (0 вызовов)")
	hull.set_lights(Vector3(0.0, -3.0, -12.0), 0.0, 100.0, 1.0, -1.0)
	ok(not glb.visible, "камера в килевой зоне модели (вне старой оболочки) — скрыт")
	hull.set_lights(Vector3(36.0, 1.6, 37.0), 0.0, 100.0, 1.0, -1.0)
	ok(glb.visible, "камера снаружи — корпус виден")
	main.queue_free()
	await frames(1)


func test_plating_numbers() -> void:
	# обшивка ART-024: обрастание по локальной высоте (заметки художника), 0 у киля — 1 у верха
	near(HullMesh.local_height(HullMesh.KEEL_Y), 0.0, 1e-6, "киль — h = 0")
	near(HullMesh.local_height(HullMesh.KEEL_Y + HullMesh.HULL_H), 1.0, 1e-6, "верх — h = 1")
	eq(HullMesh.local_height(-50.0), 0.0, "ниже киля h не уходит в минус")
	near(HullMesh.growth(0.0), 0.65, 1e-6, "у киля обрастание 0,65")
	near(HullMesh.growth(HullMesh.GROWTH_TO), 0.0, 1e-6, "с середины корпуса обрастания нет")
	var last := 1.0
	var down := true
	for i in 21:
		var g := HullMesh.growth(i / 20.0)
		down = down and g <= last + 1e-6
		last = g
	ok(down, "обрастание не растёт с высотой")
	ok(HullMesh.growth(HullMesh.local_height(HullPlan.CENTER_Y)) < 0.01, "у окон (ось корабля) — чистый металл")
	ok(HullMesh.plated(HullPlan.Paint.METAL), "металл — под обшивкой")
	for p in [HullPlan.Paint.SEAM, HullPlan.Paint.WINDOW, HullPlan.Paint.LENS, HullPlan.Paint.LOCK]:
		ok(not HullMesh.plated(p), "краска %d — своим цветом" % p)
	for k in ["tsvet", "maska", "obrastanie"]:
		var t: Texture2D = load(HullMesh.PLATE_TEX % k)
		ok(t != null and t.get_width() == 1024, "карта %s 1024²" % k)


func test_scene_plating() -> void:
	# с #2109 (этап 1) тело — GLB MOD-028 с материалами модели, а не обшивка ART-024: поверхности — копии
	# материалов GLB с CULL_BACK, текстуры цвета/нормалей/ORM на месте; плитка вернётся в этапе 4 на материалах модели
	var main: Main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(1)
	var mesh: Mesh = main.hull.body.mesh
	for i in mesh.get_surface_count():
		var m := main.hull.body.get_surface_override_material(i)
		ok(m is StandardMaterial3D, "поверхность %d — материал модели (PBR)" % i)
		var sm := m as StandardMaterial3D
		eq(sm.cull_mode, BaseMaterial3D.CULL_BACK, "поверхность %d: изнутри не видна" % i)
	# обшивка «Material_0» — с картами цвета и нормалей 2048² (приёмка MOD-028), остальные — числовой PBR
	var shell := main.hull.body.get_surface_override_material(0) as StandardMaterial3D
	eq(shell.resource_name, "Material_0")
	ok(shell.albedo_texture != null and shell.normal_texture != null, "обшивка с картами цвета и нормалей")
	main.queue_free()
	await frames(1)


func test_damage_numbers() -> void:
	# следы ART-049: потеря корпуса 0…1, след виден при d > 0 и d ≥ порога (как в шейдере)
	near(HullMesh.wear(100.0), 0.0, 1e-6, "целый корпус — потерь нет")
	near(HullMesh.wear(70.0), 0.3, 1e-6)
	near(HullMesh.wear(0.0), 1.0, 1e-6)
	eq(HullMesh.wear(130.0), 0.0, "сверх 100 % — не в минус")
	ok(not HullMesh.damage_shown(0.0, 0.0), "при целом корпусе нет даже следов с порогом 0")
	ok(HullMesh.damage_shown(0.3, 0.0), "след с порогом 0 — с первых потерь")
	ok(not HullMesh.damage_shown(0.99, 1.0), "последний порог — только при нулевой прочности")
	ok(HullMesh.damage_shown(1.0, 1.0))


## Доля площади плитки под видимыми следами (альфа > 0,1) при прочности `hull`, по картам из textures/hull.
func _damage_area(col: Image, lvl: Image, hull: float) -> float:
	var d := HullMesh.wear(hull)
	var n := 0
	var all := 0
	for y in range(0, 1024, 4):
		for x in range(0, 1024, 4):
			all += 1
			if col.get_pixel(x, y).a > 0.1 and HullMesh.damage_shown(d, lvl.get_pixel(x, y).r):
				n += 1
	return n / float(all)


func test_damage_maps() -> void:
	var ct: Texture2D = load(HullMesh.DAMAGE_TEX % "povrezhdeniya")
	var lt: Texture2D = load(HullMesh.DAMAGE_TEX % "povrezhdeniya-uroven")
	ok(ct != null and ct.get_width() == 1024 and ct.get_height() == 1024, "цвет следов 1024²")
	ok(lt != null and lt.get_width() == 1024 and lt.get_height() == 1024, "порог 1024²")
	var lvl := lt.get_image()
	ok(not lvl.is_compressed(), "порог без потерного сжатия — назначенные пороги целы")
	ok(not lvl.has_mipmaps(), "порог без mipmap — соседние пороги не смешиваются")
	var col := Image.load_from_file(ProjectSettings.globalize_path(HullMesh.DAMAGE_TEX % "povrezhdeniya"))
	ok(col.detect_alpha() != Image.ALPHA_NONE, "у цвета следов есть прозрачность")
	var a100 := _damage_area(col, lvl, 100.0)
	var a70 := _damage_area(col, lvl, 70.0)
	var a40 := _damage_area(col, lvl, 40.0)
	var a15 := _damage_area(col, lvl, 15.0)
	eq(a100, 0.0, "при 100 % следов нет")
	ok(a70 > 0.08 and a70 < a40 and a40 < a15, "следы растут с потерей: %.3f < %.3f < %.3f" % [a70, a40, a15])
	ok(a15 < 0.45, "при 15 %% следы не сплошные — обшивка читается (%.3f)" % a15)


func test_damage_not_tiled() -> void:
	# issue #406: при 30 % по всему борту читалась ровная сетка одинаковых пятен — соседние плитки 2 м
	# должны отличаться, а доля следов на большом куске борта — остаться как у одной плитки
	var col := Image.load_from_file(ProjectSettings.globalize_path(HullMesh.DAMAGE_TEX % "povrezhdeniya"))
	var lvl := Image.load_from_file(ProjectSettings.globalize_path(HullMesh.DAMAGE_TEX % "povrezhdeniya-uroven"))
	var loss := HullMesh.wear(30.0)
	var steps := 48
	for shift in [Vector2(1, 0), Vector2(0, 1), Vector2(3, 2)]:
		var differ := 0
		var marked := 0
		for j in steps:
			for i in steps:
				var uv := Vector2(i, j) / steps
				var a := HullMesh.damage_alpha(col, lvl, uv, loss) > 0.1
				var b := HullMesh.damage_alpha(col, lvl, uv + shift, loss) > 0.1
				if a or b:
					marked += 1
					if a != b:
						differ += 1
		ok(marked > 0 and differ > marked * 0.4,
			"плитка и её сосед %s различаются: %d из %d точек со следами" % [shift, differ, marked])
	var hit := 0.0
	var all := 0
	for j in 96:
		for i in 96:
			all += 1
			if HullMesh.damage_alpha(col, lvl, Vector2(i, j) / 16.0 + Vector2(0.013, 0.021), loss) > 0.1:
				hit += 1.0
	var one := _damage_area(col, lvl, 30.0)
	var big := hit / all
	ok(big > one * 0.7 and big < one * 1.3, "доля следов на борту 6×6 плиток %.3f — как у плитки %.3f" % [big, one])
	ok(HullMesh.damage_gate(Vector2(0.2, 0.3)) >= 0.0 and HullMesh.damage_gate(Vector2(0.2, 0.3)) <= 1.0)


func test_scene_damage_follows_hull() -> void:
	var main: Main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(1)
	var sm: ShaderMaterial = main.hull.body_material(HullPlan.Paint.METAL)
	ok(sm.get_shader_parameter("damage_tex") is Texture2D and sm.get_shader_parameter("damage_lvl") is Texture2D,
		"две карты ART-049 в материале обшивки")
	near(sm.get_shader_parameter("wear"), 0.0, 1e-6, "в начале корпус целый — следов нет")
	near(sm.get_shader_parameter("gate_cell"), HullMesh.DAMAGE_CELL, 1e-6, "шум выбора слоя следов из HullMesh (#406)")
	near(sm.get_shader_parameter("alt_scale"), HullMesh.DAMAGE_ALT_SCALE, 1e-6)
	main.vitals.hull = 40.0
	main.step(1.0 / 30.0)
	near(sm.get_shader_parameter("wear"), HullMesh.wear(main.vitals.hull), 1e-3, "следы по прочности корпуса")
	ok(float(sm.get_shader_parameter("wear")) > 0.55, "при 40 % — потеря около 0,6")
	main.queue_free()
	await frames(1)


func test_relief_math() -> void:
	# рельеф ART-053: нормаль карты в осях плитки и в осях корабля — та же математика, что в шейдере
	var flat := HullMesh.decode_normal(Color(0.5, 0.5, 1.0))
	ok(flat.distance_to(Vector3(0, 0, 1)) < 0.01, "плоский пиксель (128,128,255) — нормаль от поверхности")
	# OpenGL: выше выпуклости (меньше строка) склон смотрит вверх по картинке — g > 0,5; v растёт вниз → y < 0
	ok(HullMesh.decode_normal(Color(0.5, 0.8, 0.9)).y < 0.0, "зелёный вверх — склон к меньшим v")
	ok(HullMesh.decode_normal(Color(0.8, 0.5, 0.9)).x > 0.0, "красный — склон к большим u")
	var sides := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var axis_of := [0, 0, 1, 1, 2, 2]
	for i in sides.size():
		var n: Vector3 = sides[i]
		ok(HullMesh.plane_normal(axis_of[i], n, Vector3(0, 0, 1)).distance_to(n) < 1e-5, "плоская карта не меняет нормаль %s" % n)
	# поверхность x = ±(1 + h(z, y)), h = 0,3·z: нормаль (±1, 0, −0,3) — у обоих бортов склон в одну сторону по z
	var t := Vector3(-0.3, 0, 1).normalized()   # (−dh/du, −dh/dv, 1), u = z, v = y
	for sx in [1.0, -1.0]:
		var want := Vector3(sx, 0, -0.3).normalized()
		ok(HullMesh.plane_normal(0, Vector3(sx, 0, 0), t).distance_to(want) < 1e-4, "борт %+d: нормаль склона" % int(sx))
	# крыша: u = x, v = z; h = 0,5·z → нормаль (0, 1, −0,5)
	ok(HullMesh.plane_normal(1, Vector3(0, 1, 0), Vector3(0, -0.5, 1).normalized())
		.distance_to(Vector3(0, 1, -0.5).normalized()) < 1e-4, "крыша: склон вдоль корабля")
	# второй слой следов: h(u, v) = h'(u'), u' = −v·s — склон по u' становится склоном по v
	var back := HullMesh.alt_back(Vector3(-1, 0, 1).normalized())
	ok(back.x == 0.0 and back.y > 0.0, "повёрнутый слой: склон по u' → по v (как dh/dv = −s·dh'/du')")
	ok(HullMesh.rnm(Vector3(0, 0, 1), t).distance_to(t) < 1e-5, "след на плоской основе — сам след")
	ok(HullMesh.rnm(t, Vector3(0, 0, 1)).distance_to(t) < 1e-5, "плоский след не меняет основу")


func test_relief_maps() -> void:
	for k in ["normali", "sheroh"]:
		var tx: Texture2D = load(HullMesh.PLATE_TEX % k)
		ok(tx != null and tx.get_width() == 1024 and tx.get_height() == 1024, "карта %s 1024²" % k)
	var dn: Texture2D = load(HullMesh.DAMAGE_TEX % "povrezhdeniya-normali")
	ok(dn != null and dn.get_width() == 1024, "нормали следов 1024²")
	# шероховатость в регистр маски швов ART-024: на швах глаже (0,48), на краске ≈ 0,82
	var mask := Image.load_from_file(ProjectSettings.globalize_path(HullMesh.PLATE_TEX % "maska"))
	var rough := Image.load_from_file(ProjectSettings.globalize_path(HullMesh.PLATE_TEX % "sheroh"))
	var seam_r := 0.0
	var seam_n := 0
	var paint_r := 0.0
	var paint_n := 0
	for y in range(0, 1024, 4):
		for x in range(0, 1024, 4):
			var m := mask.get_pixel(x, y).r
			if m > 0.95:
				seam_r += rough.get_pixel(x, y).r
				seam_n += 1
			elif m < 0.05:
				paint_r += rough.get_pixel(x, y).r
				paint_n += 1
	ok(seam_n > 0 and paint_n > 0)
	ok(seam_r / seam_n + 0.15 < paint_r / paint_n, "швы глаже краски: %.2f < %.2f" % [seam_r / seam_n, paint_r / paint_n])
	near(paint_r / paint_n, 0.82, 0.08, "краска ≈ 0,82")
	# нормали следов вне альфы ART-049 — плоские: без следа рельеф не рисует вмятин
	var col := Image.load_from_file(ProjectSettings.globalize_path(HullMesh.DAMAGE_TEX % "povrezhdeniya"))
	var nrm := Image.load_from_file(ProjectSettings.globalize_path(HullMesh.DAMAGE_TEX % "povrezhdeniya-normali"))
	var worst := 0.0
	for y in range(0, 1024, 8):
		for x in range(0, 1024, 8):
			if col.get_pixel(x, y).a == 0.0:
				worst = maxf(worst, 1.0 - HullMesh.decode_normal(nrm.get_pixel(x, y)).normalized().z)
	ok(worst < 0.01, "вне следов нормаль плоская (отклонение %.4f)" % worst)


func test_scene_relief() -> void:
	var main: Main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(1)
	var sm: ShaderMaterial = main.hull.body_material(HullPlan.Paint.METAL)
	ok(sm.get_shader_parameter("normal_tex") is Texture2D and sm.get_shader_parameter("rough_tex") is Texture2D
		and sm.get_shader_parameter("damage_nrm") is Texture2D, "три карты рельефа ART-053 в том же материале")
	ok(sm.get_shader_parameter("relief"), "рельеф включён по умолчанию («Красиво»/«Обычно»)")
	near(sm.get_shader_parameter("normal_depth"), HullMesh.NORMAL_DEPTH, 1e-6)
	near(sm.get_shader_parameter("damage_depth"), HullMesh.DAMAGE_DEPTH, 1e-6)
	main.hull.set_relief(false)
	ok(not sm.get_shader_parameter("relief"), "«Экономно» — рельеф выключен веткой материала")
	main.hull.set_relief(true)
	# материал обшивки создан по требованию теста: с #2109 (этап 1) он не на корпусе — тело GLB MOD-028;
	# проверка «без новых поверхностей» вернётся в этапе 4 (плитка/износ на материалах модели)
