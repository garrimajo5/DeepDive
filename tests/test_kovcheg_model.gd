extends TestCase
## Корпус и интерьер «Ковчега-7» MOD-028 (приёмка в PR #2165, заказ #2154; концепт ART-085 v3 —
## `docs/concept-art/kovcheg-7.md`): габарит X 10 × Y 9 × Z 28,001 м ±5 %, pivot — центр корпуса, нос −Z;
## три порта с рамами (центр Ø1,1 м x=0, боковые Ø0,8 м x=±1,15; y=1,33); палуба y=0; посты и перегородки
## по координатам notes.md; бюджет «героя» — корпус ≤ 40 тыс., интерьер ≤ 20 тыс. треуг.;
## светятся только стёкла портов (#F6DEAC × 0,30) и линза рабочего прожектора (#E9F7FF);
## манипуляторы — цепочка Arm_Base → Arm_Upper → Arm_Lower → Arm_Wrist у каждого борта;
## подвижные узлы (ползунки, рукоятки, люки, крышка шлюза) — отдельными нодами.
## Встройка в сцену (замена процедурного корпуса `HullPlan`) — #2109, отдельная задача.

const EXTERIOR := "res://models/kovcheg-7-exterior.glb"
const INTERIOR := "res://models/kovcheg-7-interior.glb"


func _model(path: String) -> Node3D:
	return (load(path) as PackedScene).instantiate()


func _meshes(n: Node) -> Array:
	return n.find_children("*", "MeshInstance3D", true, false)


func _tris(mi: MeshInstance3D) -> int:
	var t := 0
	for s in mi.mesh.get_surface_count():
		var a: Array = mi.mesh.surface_get_arrays(s)
		var idx = a[Mesh.ARRAY_INDEX]
		t += (idx as PackedInt32Array).size() / 3 if idx != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t


func test_exterior_size_and_pivot() -> void:
	var n := _model(EXTERIOR)
	var body := n.get_node("Kovcheg_7") as MeshInstance3D
	if not ok(body != null, "узел корпуса Kovcheg_7"):
		n.free()
		return
	var box: AABB = body.transform * body.mesh.get_aabb()
	near(box.size.x, 10.0, 0.5, "ширина 10 м")
	near(box.size.y, 9.0, 0.45, "высота 9 м")
	near(box.size.z, 28.0, 1.4, "длина 28 м")
	near(box.get_center().x, 0.0, 0.25, "pivot — центр по X")
	near(box.get_center().y, 0.0, 0.25, "pivot — центр по Y")
	near(box.get_center().z, 0.0, 0.5, "pivot — центр по Z")
	n.free()


## Порты: центральный Ø1,1 м на оси, боковые Ø0,8 м; все на y=1,33, носовая оболочка (z < −13).
func test_ports() -> void:
	var n := _model(EXTERIOR)
	var glass := n.find_children("Glass_*", "MeshInstance3D", true, false)
	eq(glass.size(), 3, "три стекла портов")
	var xs := {}
	for g in glass:
		var box: AABB = g.transform * g.mesh.get_aabb()
		var c := box.get_center()
		xs[roundi(c.x * 100.0)] = box.size.x
		near(c.y, 1.33, 0.05, "%s: высота порта 1,33" % g.name)
		ok(c.z < -13.0, "%s: порт на носу (z %.2f < −13)" % [g.name, c.z])
		near(box.size.x, box.size.y, 0.01, "%s: порт круглый (диск в плоскости XY)" % g.name)
	ok(xs.has(0), "центральный порт x=0")
	near(xs.get(0, 0.0), 1.10, 0.12, "центральный Ø1,1 м")
	for sx in [-115, 115]:
		ok(xs.has(sx), "боковой порт x=%+.2f" % (sx / 100.0))
		near(xs.get(sx, 0.0), 0.80, 0.10, "боковой Ø0,8 м")
	n.free()


func test_budget() -> void:
	var ext := _model(EXTERIOR)
	var t := 0
	for mi in _meshes(ext):
		t += _tris(mi)
	ok(t <= 40000, "корпус: %d ≤ 40 000 треуг. (бюджет «героя»)" % t)
	ext.free()
	var inter := _model(INTERIOR)
	t = 0
	for mi in _meshes(inter):
		t += _tris(mi)
	ok(t <= 20000, "интерьер: %d ≤ 20 000 треуг." % t)
	inter.free()


## Эмиссия: в GLB линейные #F6DEAC × 0,30 и #E9F7FF; импорт Godot хранит их в sRGB:
## (0,276; 0,219; 0,124) → (0,562; 0,505; 0,387) и (0,815; 0,930; 1,0) → (0,914; 0,969; 1,0).
func test_emission() -> void:
	var n := _model(EXTERIOR)
	var glowing := []
	for mi in _meshes(n):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat != null and mat.emission_enabled and not glowing.has(mat):
				glowing.append(mat)
	eq(glowing.size(), 2, "светятся ровно два материала (стёкла портов и линза прожектора)")
	var warm := Color(0.562, 0.505, 0.387)
	var lens := Color(0.914, 0.969, 1.0)
	for mat in glowing:
		var e: Color = mat.emission
		var to_warm := Vector3(e.r - warm.r, e.g - warm.g, e.b - warm.b).length()
		var to_lens := Vector3(e.r - lens.r, e.g - lens.g, e.b - lens.b).length()
		ok(min(to_warm, to_lens) < 0.03,
			"%s: эмиссия #F6DEAC×0,30 или #E9F7FF (%.3f; %.3f; %.3f)" % [mat.resource_name, e.r, e.g, e.b])
	n.free()
	var inter := _model(INTERIOR)
	for mi in _meshes(inter):
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			ok(not mat.emission_enabled, "интерьер без эмиссии (%s)" % mi.name)
	inter.free()


## Манипуляторы: основание на корпусе (±2,02; −2,02; −10,80), цепочка Base → Upper → Lower → Wrist.
func test_arms_hierarchy() -> void:
	var n := _model(EXTERIOR)
	for side in ["L", "R"]:
		var base := n.find_child("Arm_Base_" + side, true, false) as Node3D
		if not ok(base != null, "основание манипулятора " + side):
			continue
		var sx := 1.0 if side == "R" else -1.0
		near(base.position.x, sx * 2.02, 0.05, "%s: плечо x" % base.name)
		near(base.position.y, -2.02, 0.05, "%s: плечо y" % base.name)
		near(base.position.z, -10.80, 0.05, "%s: плечо z (ниша под носом)" % base.name)
		var up := base.get_node_or_null("Arm_Upper_" + side)
		var low := up.get_node_or_null("Arm_Lower_" + side) if up != null else null
		var wrist := low.get_node_or_null("Arm_Wrist_" + side) if low != null else null
		ok(up != null and low != null and wrist != null,
			"%s: цепочка Base → Upper → Lower → Wrist" % base.name)
	n.free()


## Палуба y=0 и посты по плану 03: пилот (ось x=0, кресло z=−11,4, консоль z=−12,03),
## инженер и биолог (x=∓2,1, z=−7,7), стол сонара Ø1,3 м у z=−5,2; перегородки z=−3/+2/+7 с люками.
func test_deck_and_posts() -> void:
	var n := _model(INTERIOR)
	var deck := n.get_node("Deck_Y0") as MeshInstance3D
	if ok(deck != null, "узел палубы Deck_Y0"):
		var box: AABB = deck.transform * deck.mesh.get_aabb()
		near(box.position.y + box.size.y, 0.0, 0.02, "верх палубы — y=0")
	var posts := {
		"Pilot_Seat": Vector3(0.0, 0.53, -11.4),
		"Pilot_Console": Vector3(0.0, 0.58, -12.03),
		"Engineering_Seat": Vector3(-2.10, 0.53, -7.70),
		"Engineering_Console": Vector3(-1.66, 0.58, -8.14),
		"Biology_Seat": Vector3(2.10, 0.53, -7.70),
		"Biology_Console": Vector3(1.66, 0.58, -8.14),
		"Sonar_Table_D130": Vector3(0.0, 0.46, -5.20),
	}
	for name in posts:
		var mi := n.get_node_or_null(name) as MeshInstance3D
		if not ok(mi != null, "узел %s" % name):
			continue
		var c: Vector3 = (mi.transform * mi.mesh.get_aabb()).get_center()
		near(c.x, posts[name].x, 0.15, "%s: x" % name)
		near(c.y, posts[name].y, 0.15, "%s: y" % name)
		near(c.z, posts[name].z, 0.15, "%s: z" % name)
	var table := n.get_node("Sonar_Table_D130") as MeshInstance3D
	if table != null:
		var tb: AABB = table.transform * table.mesh.get_aabb()
		near(tb.size.x, 1.30, 0.06, "стол сонара Ø1,3 м")
		near(tb.size.y, 0.91, 0.06, "высота стола 0,91 м")
	for z in [-3, 2, 7]:
		ok(n.get_node_or_null("Bulkhead_%+d" % z) != null, "перегородка z=%+d" % z)
		ok(n.get_node_or_null("Hatch_%+d" % z) != null, "люк z=%+d отдельной нодой" % z)
	n.free()


## Подвижные узлы интерьера — отдельными нодами (заказ: рукоятки, ползунки, люки, крышка шлюза).
func test_moving_nodes_separate() -> void:
	var n := _model(INTERIOR)
	for name in ["Pilot_Slider_L", "Pilot_Slider_R", "Engineering_Slider_L", "Engineering_Slider_R",
			"Biology_Slider_L", "Biology_Slider_R", "Bottom airlock lid"]:
		ok(n.get_node_or_null(name) != null, "узел %s" % name)
	var seat := n.get_node_or_null("Pilot_Seat")
	if ok(seat != null, "кресло пилота"):
		ok(seat.get_node_or_null("Pilot_Grip_L") != null and seat.get_node_or_null("Pilot_Grip_R") != null,
			"рукоятки — дети кресла пилота")
	n.free()
