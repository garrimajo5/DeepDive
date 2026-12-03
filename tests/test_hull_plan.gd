extends TestCase
## Логическая оболочка корпуса под модель MOD-028 (#2109, этап 2): 4 детали покрывают габарит модели 10 × 9 × 28 м
## (сечения — замер зонда по треугольникам GLB, комментарий этапа 1 в #2109). Процедурные детали ART-001
## (двигатели, рули, манипулятор, стёкла-пластины) сняты: у v3 движители — внутренние каналы, манипуляторы модели
## упрятаны под нос (внутри оболочки). Проверка «отсеки внутри корпуса» убрана до этапа 3: интерьер (z до 24)
## выходит за оболочку модели и переедет к её портам в этапе 3.


func _of(piece: int) -> Array:
	return HullPlan.parts().filter(func(p: HullPlan.Part) -> bool: return p.piece == piece)


func test_shell_of_four_parts() -> void:
	eq(HullPlan.parts().size(), 5, "5 деталей оболочки")
	eq(_of(HullPlan.Piece.BODY).size(), 2, "корпус и рельс борта")
	eq(_of(HullPlan.Piece.NOSE).size(), 1, "нос")
	eq(_of(HullPlan.Piece.STERN).size(), 2, "корма и её срез")


## Оболочка покрывает сечения модели (z, полуось x, верх, низ — из замера этапа 1): точки в 1,5 % от границы
## внутри; с запасом 0,25 м снаружи — вне (стыки деталей не проверяю: там покрывает соседняя).
func test_covers_model_sections() -> void:
	var secs := [
		[-13.0, 3.34, 2.77, -1.21], [-11.0, 4.49, 3.92, -4.49], [-6.0, 4.72, 4.50, -4.49],
		[2.0, 4.68, 4.11, -4.28], [7.0, 4.60, 3.53, -4.50], [12.0, 1.90, 2.91, -2.85], [13.5, 1.90, 2.10, -2.13],
	]
	for s: Array in secs:
		var z: float = s[0]
		ok(HullPlan.inside(Vector3(s[1] * 0.985, 0.0, z)), "борт x %.2f при z %.1f внутри" % [s[1], z])
		ok(HullPlan.inside(Vector3(-s[1] * 0.985, 0.0, z)), "левый борт при z %.1f внутри" % z)
		ok(HullPlan.inside(Vector3(0.0, s[2] * 0.985, z)), "верх %.2f при z %.1f внутри" % [s[2], z])
		ok(HullPlan.inside(Vector3(0.0, s[3] * 0.985, z)), "низ %.2f при z %.1f внутри" % [s[3], z])


func test_shell_tight_to_model() -> void:
	ok(HullPlan.inside(Vector3(0, 0, -14.0)), "кончик носа внутри")
	ok(not HullPlan.inside(Vector3(0, 0, -14.35)), "за носом вода")
	ok(HullPlan.inside(Vector3(0, 0, 13.8)), "срез кормы внутри")
	ok(not HullPlan.inside(Vector3(0, 0, 14.05)), "за кормой вода")
	ok(HullPlan.inside(Vector3(0, -4.5, -2)), "киль внутри")
	ok(not HullPlan.inside(Vector3(0, -4.7, -2)), "под килем вода")
	ok(HullPlan.inside(Vector3(0, 4.5, -2)), "верх корпуса внутри")
	ok(not HullPlan.inside(Vector3(0, 4.7, -2)), "над корпусом вода")
	ok(HullPlan.inside(Vector3(4.7, 0, -2)), "борт внутри")
	ok(not HullPlan.inside(Vector3(4.85, 2.0, -2)), "над рельсом — вода")
	ok(HullPlan.inside(Vector3(5.0, 1.0, -2)), "рельс борта внутри")
	ok(not HullPlan.inside(Vector3(5.15, 0, -2)), "за бортом вода")
	ok(HullPlan.inside(Vector3(0, 0, -13.0)), "точка у стекла носа — в оболочке")


func test_rotate_unrotate() -> void:
	for p in HullPlan.parts():
		for v in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0.3, -0.5, 0.8)]:
			var r: Vector3 = p.rotate(v)
			near(r.length(), v.length(), 1e-5, "%s: поворот без растяжения" % p.name)
			ok(p.unrotate(r).distance_to(v) < 1e-5, "%s: обратный поворот" % p.name)
	# (90, 0, 0): ось y формы — вдоль +Z корабля
	var body: HullPlan.Part = _of(HullPlan.Piece.BODY)[0]
	ok(body.rotate(Vector3.UP).distance_to(Vector3(0, 0, 1)) < 1e-5, "цилиндр корпуса лежит вдоль корабля")
	ok(body.xform().basis.y.normalized().distance_to(Vector3(0, 0, 1)) < 1e-5, "xform поворачивает так же")


func test_symmetric() -> void:
	for p in HullPlan.parts():
		if absf(p.pos.x) < 1e-3:
			continue
		var pair := HullPlan.parts().any(func(q): return q.piece == p.piece and absf(q.pos.x + p.pos.x) < 1e-3 and absf(q.pos.y - p.pos.y) < 1e-3 and absf(q.pos.z - p.pos.z) < 1e-3)
		ok(pair, "%s: есть пара на другом борту" % p.name)


func test_inside_world_follows_ship() -> void:
	var ship := Vector3(100, -30, 50)
	ok(HullPlan.inside_world(ship + Vector3(0, 0, 5), ship, 0.0), "кормовая часть по курсу 0")
	ok(not HullPlan.inside_world(ship + Vector3(0, 0, 20), ship, PI / 2), "повернули влево на 90° — там уже вода")
	ok(HullPlan.inside_world(ship + Vector3(12, 0, 0), ship, PI / 2), "а корма теперь на востоке")


func test_palette() -> void:
	eq(HullPlan.COLORS[HullPlan.Paint.METAL], Color("8C806B"), "металл")
	ok(not HullPlan.glows(HullPlan.Paint.METAL) and HullPlan.glows(HullPlan.Paint.WINDOW) and HullPlan.glows(HullPlan.Paint.LENS), "светятся окна и линза")
