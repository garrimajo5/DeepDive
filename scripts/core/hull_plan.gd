class_name HullPlan
## «Ковчег-7» — логическая оболочка под модель MOD-028 (#2109, этап 2): видимый корпус — GLB 10 × 9 × 28 м
## (палуба y = 0, нос в −Z), процедурные детали ART-001 больше не рисуются и не нужны (этап 1, PR #2181).
## Оболочка из 4 деталей покрывает габарит модели с запасом ~0,1 м; сечения — по замерам зонда по треугольникам
## GLB (комментарий этапа 1 в #2109): x ±5,0, y ±4,5, z −14,09…+13,91; полное сечение на z −11…+7, нос
## сходится к −14,1, корма — к +13,9 со срезом x ±1,9.
## Без узлов: форму корпуса читает и поток Б (существа не проходят сквозь корабль — inside()).
##
## Формы в единичных величинах: куб 1 м; шар Ø1; цилиндр, капсула, усечённый конус и труба Ø1 высотой 2 по оси y;
## купол — шар Ø1, срезанный плоскостью y = −0,25; ротор — диск Ø1 толщиной 1 с пятью лопастями;
## клин — брусок 1 м, толстый у −z и острый у +z; пластина — квадрат 1 м в плоскости xy лицом в +z.

enum Form { CUBE, SPHERE, CYLINDER, CAPSULE, DOME, FRUSTUM, TUBE, ROTOR, WEDGE, PLATE }
enum Paint { METAL, SEAM, WINDOW, LENS, LOCK }
enum Piece { BODY, NOSE, STERN, GLASS, LAB_WINDOW, SHROUD, ROTOR, MOUNT, RUDDER, STABILIZER, SEARCHLIGHT, MANIPULATOR, AIRLOCK, COVER }

const COLORS := {
	Paint.METAL: Color("8C806B"),
	Paint.SEAM: Color("514D43"),
	Paint.WINDOW: Color("F6DEAC"),
	Paint.LENS: Color("E9F7FF"),
	Paint.LOCK: Color("9AD9E8"),
}

const CENTER_Y := 0.0
## Габарит модели MOD-028 (приёмка): нос и корма в осях корабля.
const MODEL_NOSE := -14.09
const MODEL_STERN := 13.91
## Основной объём: цилиндр с эллиптическим сечением 9,5 × 9,2 м от z = −11 до +7. Плюс рельс борта: брусок
## 10,1 × 2,5 м (выступ модели до x ±5,0 в полосе y −1,22…1,12, z −9,5…6,5 — замер по вершинам GLB).
const BODY_W := 9.5
const BODY_H := 9.2
const BODY_Z := -2.0
const BODY_HALF := 9.0
const RAIL_W := 10.1
const RAIL_H := 2.5
const RAIL_Z := -1.5
const RAIL_HALF := 8.0
## Носовая оболочка: эллипсоид 9,0 × 9,0 м, полудлина 3,3, центр z = −11 (кончик −14,3).
const NOSE_W := 9.0
const NOSE_H := 9.0
const NOSE_L := 3.3
const NOSE_Z := -11.0
## Кормовая оболочка: эллипсоид 9,3 × 9,2 м, полудлина 6,95, центр z = +7; срез кормы — цилиндр до +13,91.
const STERN_W := 9.3
const STERN_H := 9.2
const STERN_L := 6.95
const STERN_Z := 7.0
const STERN_TIP_Z := 12.955
const STERN_TIP_HALF := 0.955
const STERN_TIP_W := 3.9
const STERN_TIP_H := 5.9
## Срез носа интерьера — плоскость панорамного окна мостика: у неё держатся эффекты у стекла
## (мотыльки `EcoMoth`, угорь `EcoEel.FRONT`). Вариант А встречи 01.12 (#2109): стекло переехало
## к порту модели MOD-028 (0; 1,33; −13,891) вместе с оболочкой; интерьер переезжает следом.
const NOSE_CUT := -13.89
const STERN_END := MODEL_STERN
## Нижний шлюз трюма (ART-010) — интерьерная фича (проём в полу трюма, лебёдка `Samples`): видимой детали
## снаружи модели нет; переезд под оболочку модели — вместе с интерьером в этапе 3 (#2109).
const AIRLOCK_Z := 22.0
const AIRLOCK_Y := -1.15
const AIRLOCK_R := 1.1
const AIRLOCK_THICK := 0.2


## Деталь: форма, краска, центр, масштаб и поворот (градусы: сначала z, потом x, потом y — как в Unity-версии).
class Part:
	var name: String
	var piece: int
	var form: int
	var paint: int
	var pos: Vector3
	var size: Vector3
	var rot: Vector3

	func _init(n: String, nd: int, f: int, p: int, at: Vector3, s: Vector3, r: Vector3 = Vector3.ZERO) -> void:
		name = n
		piece = nd
		form = f
		paint = p
		pos = at
		size = s
		rot = r

	static func _rot(a: float, b: float, deg: float) -> Vector2:
		if deg == 0.0:
			return Vector2(a, b)
		var r := deg_to_rad(deg)
		return Vector2(a * cos(r) - b * sin(r), a * sin(r) + b * cos(r))

	## Повернуть вектор из осей детали в оси корабля.
	func rotate(v: Vector3) -> Vector3:
		var q := _rot(v.x, v.y, rot.z)
		v.x = q.x; v.y = q.y
		q = _rot(v.y, v.z, rot.x)
		v.y = q.x; v.z = q.y
		q = _rot(v.z, v.x, rot.y)
		v.z = q.x; v.x = q.y
		return v

	## Обратный поворот: из осей корабля в оси детали.
	func unrotate(v: Vector3) -> Vector3:
		var q := _rot(v.z, v.x, -rot.y)
		v.z = q.x; v.x = q.y
		q = _rot(v.y, v.z, -rot.x)
		v.y = q.x; v.z = q.y
		q = _rot(v.x, v.y, -rot.z)
		v.x = q.x; v.y = q.y
		return v

	## Преобразование единичной формы в оси корабля (для меша).
	func xform() -> Transform3D:
		var b := Basis(rotate(Vector3.RIGHT) * size.x, rotate(Vector3.UP) * size.y, rotate(Vector3.BACK) * size.z)
		return Transform3D(b, pos)

	## Точка в осях корабля → в единичных осях формы.
	func to_local(p: Vector3) -> Vector3:
		return unrotate(p - pos) / size

	## Внутри ли точка (оси корабля) сплошной детали. Для пластины, трубы, ротора и клина — всегда нет.
	func contains(p: Vector3) -> bool:
		var l := to_local(p)
		var rr := l.x * l.x + l.z * l.z
		match form:
			Form.CUBE:
				return absf(l.x) <= 0.5 and absf(l.y) <= 0.5 and absf(l.z) <= 0.5
			Form.SPHERE:
				return rr + l.y * l.y <= 0.25
			Form.DOME:
				return l.y >= -0.25 and rr + l.y * l.y <= 0.25
			Form.CYLINDER:
				return absf(l.y) <= 1.0 and rr <= 0.25
			Form.CAPSULE:
				var dy := l.y - clampf(l.y, -0.5, 0.5)
				return rr + dy * dy <= 0.25
			Form.FRUSTUM:
				if absf(l.y) > 1.0:
					return false
				var r := HullPlan.frustum_radius(l.y)
				return rr <= r * r
		return false


## Радиус усечённого конуса на высоте ly: 0,5 внизу (y = −1), 0,25 вверху (y = 1).
static func frustum_radius(ly: float) -> float:
	return 0.5 - 0.125 * (ly + 1.0)


static var _parts: Array[Part] = []


static func parts() -> Array[Part]:
	if _parts.is_empty():
		_parts = _build()
	return _parts


static func _build() -> Array[Part]:
	var p: Array[Part] = []
	var add := func(n: String, nd: int, f: int, pt: int, at: Vector3, s: Vector3, r: Vector3 = Vector3.ZERO) -> void:
		p.append(Part.new(n, nd, f, pt, at, s, r))
	var M := Paint.METAL
	# поворот (90, 0, 0) кладёт ось y формы вдоль +Z корабля; масштаб цилиндра: (ширина, полдлины, высота)
	add.call("Корпус", Piece.BODY, Form.CYLINDER, M, Vector3(0, CENTER_Y, BODY_Z), Vector3(BODY_W, BODY_HALF, BODY_H), Vector3(90, 0, 0))
	# рельс борта — брусок вдоль середины корпуса (выступ модели до x ±5,0)
	add.call("Рельс борта", Piece.BODY, Form.CUBE, M, Vector3(0, CENTER_Y - 0.05, RAIL_Z), Vector3(RAIL_W, RAIL_H, RAIL_HALF * 2.0))
	# нос и корма — эллипсоиды (шар Ø1 на полный размер по осям)
	add.call("Носовая оболочка", Piece.NOSE, Form.SPHERE, M, Vector3(0, CENTER_Y, NOSE_Z), Vector3(NOSE_W, NOSE_H, NOSE_L * 2.0))
	add.call("Кормовая оболочка", Piece.STERN, Form.SPHERE, M, Vector3(0, CENTER_Y, STERN_Z), Vector3(STERN_W, STERN_H, STERN_L * 2.0))
	add.call("Срез кормы", Piece.STERN, Form.CYLINDER, M, Vector3(0, CENTER_Y, STERN_TIP_Z), Vector3(STERN_TIP_W, STERN_TIP_HALF, STERN_TIP_H), Vector3(90, 0, 0))
	return p


## Внутри ли точка (оси корабля) основного объёма: корпус, носовая или кормовая оболочка.
static func inside(p: Vector3) -> bool:
	for part in parts():
		if (part.piece == Piece.BODY or part.piece == Piece.NOSE or part.piece == Piece.STERN) and part.contains(p):
			return true
	return false


## Внутри ли точка мира корпуса корабля, стоящего в ship_pos с курсом yaw (для существ: не заплывать в корабль).
static func inside_world(p: Vector3, ship_pos: Vector3, yaw: float) -> bool:
	return inside((p - ship_pos).rotated(Vector3.UP, -yaw))


## Светится ли краска сама: окна, линза, метка шлюза. Металл эмиссией не красим.
static func glows(paint: int) -> bool:
	return paint == Paint.WINDOW or paint == Paint.LENS or paint == Paint.LOCK
