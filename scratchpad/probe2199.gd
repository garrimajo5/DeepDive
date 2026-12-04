extends SceneTree
## Зонд #2199: габариты оболочки (точные, без огрубления _box_of) и проверка выводимых констант
## ray/remora/veil на текущем чекауте. Прогон на main и на ветке feat/a-2109-obolochka-2.

class T:
	static var x := _make()
	static func _make() -> float:
		return 42.0


func _y_range(form: int) -> Vector2:
	match form:
		HullPlan.Form.CUBE, HullPlan.Form.SPHERE:
			return Vector2(-0.5, 0.5)
		HullPlan.Form.DOME:
			return Vector2(-0.25, 0.5)
	return Vector2(-1.0, 1.0)


func _exact_box() -> AABB:
	var out := AABB()
	var first := true
	for part: HullPlan.Part in HullPlan.parts():
		if part.piece != HullPlan.Piece.BODY and part.piece != HullPlan.Piece.NOSE and part.piece != HullPlan.Piece.STERN:
			continue
		var yr := _y_range(part.form)
		var pbox := AABB()
		var pf := true
		for k in 8:
			var u := Vector3(0.5 if k & 1 else -0.5, yr.y if k & 2 else yr.x, 0.5 if k & 4 else -0.5)
			var l: Vector3 = part.pos + part.rotate(u * part.size)
			if pf:
				pbox = AABB(l, Vector3.ZERO)
				pf = false
			else:
				pbox = pbox.expand(l)
		prints("  часть '%s' форма %d: %s .. %s" % [part.name, part.form, _v(pbox.position), _v(pbox.end)])
		if first:
			out = pbox
			first = false
		else:
			out = out.merge(pbox)
	return out


func _v(v: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [v.x, v.y, v.z]


## Половина ширины эллипса раздвигания с предлагаемыми параметрами.
func _ell(l: Vector3, A: float, B: float, Z0: float, Z1: float, NOSE: float, STERN: float) -> float:
	var c := 1.0
	if l.z < Z0:
		c = 1.0 - (Z0 - l.z) / NOSE
	elif l.z > Z1:
		c = 1.0 - (l.z - Z1) / STERN
	var y := (l.y - HullPlan.CENTER_Y) / B
	if c <= 0.0 or y * y >= 1.0:
		return 0.0
	return A * c * sqrt(1.0 - y * y)


func _snap(a: Vector3) -> Vector3:
	var axis := Vector3(0.0, HullPlan.CENTER_Y, a.z)
	var tries := 0
	while not HullPlan.inside(axis) and tries < 200:
		axis.z += 0.5 * signf((HullPlan.NOSE_CUT + HullPlan.STERN_END) * 0.5 - axis.z)
		tries += 1
	if not HullPlan.inside(axis):
		return Vector3(999, 999, 999)
	var dir := a - axis
	if dir.length_squared() < 1e-9:
		return Vector3(998, 998, 998)
	dir = dir.normalized()
	var lo := axis
	var hi := a
	if HullPlan.inside(a):  # якорь внутри — идём наружу от оси
		lo = a
		hi = a + dir * 4.0
	for i in 32:
		var mid := (lo + hi) * 0.5
		if HullPlan.inside(mid):
			lo = mid
		else:
			hi = mid
	return hi + dir * 0.08


func _init() -> void:
	prints("static var с вызовом функции: OK,", T.x)
	prints("CENTER_Y", HullPlan.CENTER_Y, "NOSE_W", HullPlan.NOSE_W, "NOSE_H", HullPlan.NOSE_H,
		"BODY_W", HullPlan.BODY_W, "BODY_H", HullPlan.BODY_H, "NOSE_CUT", HullPlan.NOSE_CUT, "STERN_END", HullPlan.STERN_END)
	prints("EcoHull.box(0) сейчас:", _v(EcoHull.box(0.0).position), "..", _v(EcoHull.box(0.0).end))
	var b := _exact_box()
	prints("точная коробка:", _v(b.position), "..", _v(b.end))
	var hh: float = maxf(HullPlan.NOSE_H, HullPlan.BODY_H) / 2.0
	prints("ray: SHIP_TOP =", HullPlan.CENTER_Y + hh, " SHIP_BOTTOM =", HullPlan.CENTER_Y - hh)
	var A: float = maxf(absf(b.position.x), absf(b.end.x)) + 0.6
	var B: float = maxf(HullPlan.CENTER_Y - b.position.y, b.end.y - HullPlan.CENTER_Y) + 0.7
	var Z0: float = HullPlan.NOSE_CUT + 3.2
	var Z1: float = HullPlan.STERN_END - 0.249 * (HullPlan.STERN_END - HullPlan.NOSE_CUT)
	prints("veil: A =", A, " B =", B, " Z0 =", Z0, " Z1 =", Z1)
	# покрытие: каждая точка корпуса — внутри эллипса (|x| <= half)
	var bad := 0
	var inside_n := 0
	var z := b.position.z - 0.05
	while z <= b.end.z + 0.05:
		var y := b.position.y - 0.05
		while y <= b.end.y + 0.05:
			var x := 0.0
			while x <= A + 0.1:
				var l := Vector3(x, y, z)
				if HullPlan.inside(l):
					inside_n += 1
					if _ell(l, A, B, Z0, Z1, 20.0, 16.0) < x - 1e-9:
						bad += 1
						if bad < 8:
							prints("  ДЫРА эллипса:", _v(l))
				x += 0.2
			y += 0.2
		z += 0.2
	prints("эллипс: точек корпуса", inside_n, ", дыр", bad)
	# remora: якоря и привязка
	var CY := HullPlan.CENTER_Y
	var anchors: Array[Vector3] = [
		Vector3(-3.3, CY - 0.75, HullPlan.NOSE_CUT - 0.05), Vector3(3.4, CY - 0.75, HullPlan.NOSE_CUT - 0.05),
		Vector3(-2.5, CY + HullPlan.BODY_H / 2.0 + 0.06, -3.0), Vector3(2.5, CY + HullPlan.BODY_H / 2.0 + 0.06, -3.6),
		Vector3(0.0, CY + HullPlan.BODY_H / 2.0 + 0.09, 2.0), Vector3(-(HullPlan.BODY_W / 2.0 + 0.21), CY, -0.9),
		Vector3(HullPlan.BODY_W / 2.0 + 0.49, CY, -3.2), Vector3(0.0, CY + HullPlan.BODY_H / 2.0 + 0.09, HullPlan.STERN_END * 0.41),
		Vector3(-6.03, CY - 1.15, HullPlan.STERN_END * 0.603), Vector3(6.03, CY - 1.15, HullPlan.STERN_END * 0.572)]
	var fails := 0
	for a in anchors:
		var s := _snap(a)
		var out_ok := not HullPlan.inside(s)
		# ближе 0,2 к обшивке: точка на 0,08 снаружи по построению; проверим откатом
		var back := s - (s - Vector3(0.0, CY, s.z)).normalized() * 0.19
		var near_ok := HullPlan.inside(back)
		if not out_ok or not near_ok:
			fails += 1
		prints("  якорь", _v(a), "-> место", _v(s), " снаружи:", out_ok, " у обшивки:", near_ok)
	prints("remora: неудач", fails)
	quit()
