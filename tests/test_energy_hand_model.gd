extends TestCase
## Правая рука первого лица у пульта энергии MOD-029 (приёмка в PR #2176, заказ #2172; цепочка #727).
## Доработка принятой модели экипажа MOD-012 без расхода Meshy: 1064 треуг. (пара ≤ 10 тыс. по заказу),
## 0,88 × 0,78 × 0,52 м, pivot в точке хвата (при установке совмещается с `CrewHands.energy`),
## карты цвет/нормали/ORM 2048², эмиссии нет (руки внутри отсека), скелета и клипов нет (придут с ANIM-003).
## Проверки критериев кадра E (силуэт, таблица, соседние рукоятки, зазоры) — замеры приёмки,
## комментарий в #2172 и `docs/concept-art/energy-hand-model.md`.

const HAND := "res://models/energy-hand-r.glb"


func _model() -> Node3D:
	return (load(HAND) as PackedScene).instantiate()


func test_mesh_and_budget() -> void:
	var n := _model()
	var meshes := n.find_children("*", "MeshInstance3D", true, false)
	eq(meshes.size(), 1, "один меш")
	var t := 0
	for mi in meshes:
		for s in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(s)
			var idx = a[Mesh.ARRAY_INDEX]
			t += (idx as PackedInt32Array).size() / 3 if idx != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	ok(t <= 5000, "%d треуг. на одну руку (пара ≤ 10 тыс. по заказу #2172)" % t)
	near(float(t), 1064.0, 200.0, "заявленные 1064 треуг.")
	n.free()


func test_size_and_pivot() -> void:
	var n := _model()
	var mi := n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var box: AABB = mi.transform * mi.mesh.get_aabb()
	near(box.size.x, 0.882, 0.09, "длина по X ≈ 0,88 м")
	near(box.size.y, 0.775, 0.08, "высота по Y ≈ 0,78 м")
	near(box.size.z, 0.521, 0.06, "ширина по Z ≈ 0,52 м")
	ok(box.abs().has_point(Vector3.ZERO), "pivot (точка хвата) внутри оболочки")
	ok(box.position.y < -0.5, "рукав уходит вниз за кадр (нижний край %.2f)" % box.position.y)
	n.free()


func test_no_skeleton_no_animation_no_emission() -> void:
	var n := _model()
	eq(n.find_children("*", "Skeleton3D", true, false).size(), 0, "скелета нет (придёт с клипами ANIM-003)")
	eq(n.find_children("*", "AnimationPlayer", true, false).size(), 0, "анимаций нет")
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			ok(not mat.emission_enabled, "эмиссии нет (руки внутри отсека)")
	n.free()


func test_textures_extracted_2048() -> void:
	for suffix in ["color", "normal", "orm"]:
		var f := "energy-hand-r_energy-hand-%s.jpg" % suffix
		ok(FileAccess.file_exists("res://models/" + f), "текстура извлечена рядом с GLB: " + f)
	# размеры карт — замер приёмки по GLB: 2048×2048 каждая; сжатие для видеокарты ловит test_texture_import
