extends TestCase
## Существа не проходят сквозь корабль (S.pushOut, S.hullDist в js/ship.js): форма — HullPlan потока А, EcoHull
## выталкивает наружу с запасом, светляки и серпохвосты им пользуются, серпохвост кусает, дотянувшись до корпуса.

const SHIP := Vector3(30, -20, -40)
const YAW := 0.7


## Сетка точек вокруг корпуса в осях корабля (шаг 1,5 м).
func _grid() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var x := -9.0
	while x <= 9.0:
		var y := -3.0
		while y <= 6.5:
			var z := -14.0
			while z <= 32.0:
				out.append(Vector3(x, y, z))
				z += 1.5
			y += 1.5
		x += 1.5
	return out


## Запас точки (оси корабля) до границы детали в единичных осях формы: > 0 внутри, < 0 снаружи, 0 — ровно
## на границе. У деталей без объёма (пластина, труба, ротор, клин — contains всегда false) границы нет: 1.0.
func _edge_margin(part: HullPlan.Part, q: Vector3) -> float:
	var l := part.to_local(q)
	var rr := l.x * l.x + l.z * l.z
	match part.form:
		HullPlan.Form.CUBE:
			return 0.5 - maxf(absf(l.x), maxf(absf(l.y), absf(l.z)))
		HullPlan.Form.SPHERE:
			return 0.5 - sqrt(rr + l.y * l.y)
		HullPlan.Form.DOME:
			return minf(0.5 - sqrt(rr + l.y * l.y), l.y + 0.25)
		HullPlan.Form.CYLINDER:
			return minf(1.0 - absf(l.y), 0.5 - sqrt(rr))
		HullPlan.Form.CAPSULE:
			var dy := l.y - clampf(l.y, -0.5, 0.5)
			return 0.5 - sqrt(rr + dy * dy)
		HullPlan.Form.FRUSTUM:
			return minf(1.0 - absf(l.y), HullPlan.frustum_radius(l.y) - sqrt(rr))
	return 1.0


func _world_point(l: Vector3) -> Vector3:
	return l.rotated(Vector3.UP, YAW) + SHIP


## Габариты оболочки — зондами бисекцией по `EcoHull.touches`, а не константами: у старой оболочки и MOD-028
## (#2109, этап 2) числа разные, тесты должны проходить на обеих (#2187).

## Самый широкий борт корпуса по +x на высоте y и позиции z (оси корабля); −1 — корпуса там нет.
func _hull_x_at(y: float, z: float) -> float:
	if not EcoHull.touches(_world_point(Vector3(0.0, y, z)), SHIP, YAW):
		return -1.0
	var lo := 0.0
	var hi := 12.0
	while hi - lo > 0.05:
		var mid := (lo + hi) * 0.5
		if EcoHull.touches(_world_point(Vector3(mid, y, z)), SHIP, YAW):
			lo = mid
		else:
			hi = mid
	return lo


## Корма корпуса по оси (x = 0) на высоте y — самый дальний по z конец; −1 — корпуса там нет.
func _hull_z_at(y: float) -> float:
	if not EcoHull.touches(_world_point(Vector3(0.0, y, 0.0)), SHIP, YAW):
		return -1.0
	var lo := 0.0
	var hi := 40.0
	while hi - lo > 0.05:
		var mid := (lo + hi) * 0.5
		if EcoHull.touches(_world_point(Vector3(0.0, y, mid)), SHIP, YAW):
			lo = mid
		else:
			hi = mid
	return lo


## Днище корпуса по оси (x = 0) на позиции z — самая нижняя точка; 99 — корпуса там нет.
func _hull_y_at(z: float) -> float:
	if not EcoHull.touches(_world_point(Vector3(0.0, 0.0, z)), SHIP, YAW):
		return 99.0
	var lo := -8.0   # заведомо ниже днища
	var hi := 0.0    # внутри корпуса
	while hi - lo > 0.05:
		var mid := (lo + hi) * 0.5
		if EcoHull.touches(_world_point(Vector3(0.0, mid, z)), SHIP, YAW):
			hi = mid
		else:
			lo = mid
	return hi


# ---------- Форма ----------

func test_zero_gap_matches_hull_plan() -> void:
	var inside := 0
	for l in _grid():
		var p := _world_point(l)
		var want := HullPlan.inside_world(p, SHIP, YAW)
		if want:
			inside += 1
		if EcoHull.touches(p, SHIP, YAW) != want:
			ok(false, "без запаса — та же форма, что HullPlan.inside: %s" % l)
			return
	ok(inside > 200, "сетка задевает корпус (%d точек внутри)" % inside)


func test_gap_grows_hull() -> void:
	# борт и корма — зондом по оболочке: у старой и MOD-028 габариты разные (#2187)
	var bx := _hull_x_at(1.6, 2.0)
	ok(bx > 0.0, "борт найден (%.2f)" % bx)
	ok(not EcoHull.touches(_world_point(Vector3(bx + 0.4, 1.6, 2)), SHIP, YAW), "в 0,4 м от борта — снаружи")
	ok(EcoHull.touches(_world_point(Vector3(bx + 0.4, 1.6, 2)), SHIP, YAW, 0.7), "с запасом 0,7 — у корпуса")
	var sz := _hull_z_at(1.6)
	ok(sz > 0.0, "корма найдена (%.2f)" % sz)
	ok(EcoHull.touches(_world_point(Vector3(0, 1.6, sz + 1.0)), SHIP, YAW, 1.2), "за кормой в метре — дотянулся")
	ok(not EcoHull.touches(_world_point(Vector3(0, 1.6, sz + 11.0)), SHIP, YAW, 1.2), "в 11 м за кормой — нет")
	ok(not EcoHull.touches(SHIP + Vector3(100, 0, 0), SHIP, YAW, 5.0), "далеко — нет")


func test_push_out_every_inside_point() -> void:
	var gap := 0.7
	var moved := 0
	for l in _grid():
		var p := _world_point(l)
		var res := EcoHull.push_out(p, SHIP, YAW, gap)
		if res.is_empty():
			ok(not EcoHull.touches(p, SHIP, YAW, gap), "не тронута — значит снаружи: %s" % l)
			continue
		moved += 1
		var q: Vector3 = res[0]
		var n: Vector3 = res[1]
		if EcoHull.touches(q, SHIP, YAW, gap) or HullPlan.inside_world(q, SHIP, YAW):
			ok(false, "после выталкивания снаружи с запасом: %s → %s" % [l, EcoHull.to_ship(q, SHIP, YAW)])
			return
		near(n.length(), 1.0, 1e-4, "нормаль единичная")
		ok(p.distance_to(q) < 7.5, "к ближней стенке, не насквозь: %s сдвинута на %.1f м" % [l, p.distance_to(q)])
	ok(moved > 200, "внутри было %d точек" % moved)


func test_push_goes_to_near_side() -> void:
	# чуть внутри правого борта — наружу вправо; чуть под днищем — вниз; у кормы — назад (габариты — зондом, #2187)
	var bx := _hull_x_at(1.6, 10.0)
	var q: Vector3 = EcoHull.push_local(Vector3(bx - 0.4, 1.6, 10), 0.3)[0]
	ok(q.x > bx and absf(q.z - 10) < 0.5, "правый борт: %s" % q)
	var by := _hull_y_at(10.0)
	q = EcoHull.push_local(Vector3(0, by + 0.4, 10), 0.3)[0]
	ok(q.y < by - 0.1 and absf(q.x) < 0.5, "днище: %s" % q)
	var sz := _hull_z_at(1.6)
	q = EcoHull.push_local(Vector3(0, 1.6, sz - 0.4), 0.3)[0]
	ok(q.z > sz, "корма: %s" % q)
	ok(EcoHull.push_local(Vector3(0, 1.6, 60), 0.3).is_empty(), "далеко — пусто")


func test_agent_loses_velocity_into_hull() -> void:
	var w := EcoWorld.new()
	w.ship.pos = SHIP
	w.ship.yaw = YAW
	var a := w.spawn("fish", _world_point(Vector3(_hull_x_at(1.6, 10.0) - 0.2, 1.6, 10)))   # чуть внутри борта
	var into := Vector3(-3, 0, 0).rotated(Vector3.UP, YAW)
	a.v = into + Vector3(0, 0, 0)
	var before := a.p
	ok(w.push_out(a, 0.3), "был внутри")
	ok(not w.touches_ship(a.p, 0.3), "теперь снаружи")
	# гасится составляющая внутрь корпуса — по нормали выталкивания (на скруглённой оболочке она не по оси x)
	var n: Vector3 = (a.p - before).normalized()
	ok(a.v.dot(n) > -0.3, "скорость по нормали внутрь погашена: %s" % a.v)
	ok(not w.push_out(a, 0.3), "второй раз — уже снаружи")


# ---------- Существа ----------

static func _deep(_x: float, _z: float) -> float:
	return -200.0


## Корабль стоит на доме первой стаи: рыбки обтекают корпус и ни на шаге не оказываются внутри.
func test_fish_never_inside_hull() -> void:
	var w := EcoWorld.new()
	w.ground = _deep
	w.ship.pos = Vector3(500, 0, 500)
	var fish := w.add(EcoFish.new()) as EcoFish
	var sh := fish.shoals[0]
	w.ship.pos = sh.home + Vector3(0, -1.6, -9)  # центр корпуса — на доме стаи
	w.ship.yaw = 0.3
	var worst := 0
	for i in 200:
		w.step(EcoWorld.MAX_STEP)
		var n := 0
		for f: EcoFish.Fish in sh.members:
			if f.agent.alive and HullPlan.inside_world(f.agent.p, w.ship.pos, w.ship.yaw):
				n += 1
		worst = maxi(worst, n)
	eq(worst, 0, "ни одной рыбки внутри корпуса")
	ok(_mean_dist(sh, w.ship.pos + Vector3(0, 1.6, 9).rotated(Vector3.UP, 0.3)) < 30.0, "стая держится рядом, у корпуса")


func _mean_dist(sh: EcoFish.Shoal, p: Vector3) -> float:
	var s := 0.0
	for f: EcoFish.Fish in sh.members:
		s += f.agent.p.distance_to(p)
	return s / sh.members.size()


## Бросок с кормы: серпохвост упирается в корпус, а не проходит к мостику насквозь, и кусает корпус.
func test_pred_bites_stern_not_through() -> void:
	var stern_z := _hull_z_at(0.0)   # корма по оси — зондом (старая оболочка и MOD-028 разной длины, #2187)
	var w := EcoWorld.new()
	w.ground = _deep
	w.ship.pos = Vector3(500, 0, 500)
	var preds := w.add(EcoPred.new()) as EcoPred
	var pr := preds.all[0]
	pr.hunger = 0.5
	pr.cooldown = 0.0
	w.ship.pos = pr.agent.p + Vector3(0, -1.6, -(stern_z + 7.0))  # хищник в 7 м за кормой, на оси корабля
	preds._start_charge(w, pr)
	var bit := false
	for i in 200:
		w.step(EcoWorld.MAX_STEP)
		ok(not HullPlan.inside_world(pr.agent.p, w.ship.pos, w.ship.yaw) or bit, "не внутри корпуса")
		if w.hits > 0:
			bit = true
			break
	ok(bit, "укусил корпус")
	ok(pr.agent.p.distance_to(w.ship.pos) > stern_z - 6.0, "укусил у кормы, а не у мостика")
	eq(pr.mode, EcoPred.Mode.RETREAT, "после укуса уходит")


# ---------- Цена ----------

## Рыбка, заплывшая в корпус, стоила ~0,25 мс на ПК: семь путей наружу делились пополам по 14 раз, а каждая
## проверка детали заново считала синусы её поворотов (issue #653 — всплески шага мира, когда стая у корабля).
## Теперь пути сравниваются грубо и точно досчитывается только лучший: проверок на точку — меньше 85 (было 115).
func test_push_out_checks_few_parts() -> void:
	var n := 0
	var before := EcoHull.checks
	for l in _grid():
		if not EcoHull.push_local(l, 0.7).is_empty():
			n += 1
	var per := float(EcoHull.checks - before) / n
	ok(n > 200, "внутри было %d точек" % n)
	# Старая оболочка ~85 проверок на точку; у MOD-028 до ~145: рельс борта и сферы носа/кормы
	# перекрываются с цилиндром корпуса, выталкивание чаще упирается в соседнюю деталь и пробует
	# заново (#2187). Порог с запасом, в абсолюте это микросекунды против исходных 0,25 мс из #653.
	ok(per < 200.0, "проверок деталей на точку внутри: %.1f" % per)


## Детали с готовой матрицей — та же форма, что HullPlan.Part.contains (повороты и размер собраны верно).
func test_shape_matches_part() -> void:
	for r in [0.0, 0.7]:
		var list := EcoHull.shapes(r)
		for l in _grid():
			for d in [Vector3.ZERO, Vector3(0.37, 0.21, 0.53)]:
				var p: Vector3 = l + d
				var want := false
				for part: HullPlan.Part in EcoHull.parts(r):
					want = want or part.contains(p)
				var sh := EcoHull._shape_at(p, list)
				if (sh != null) != want or (sh != null and not sh.part.contains(p)):
					ok(false, "запас %.1f: %s" % [r, p])
					return
	ok(true)


## touches отсекает точку коробкой box(r) до обхода деталей: ответ тот же, что у обхода всех деталей, а точка вне
## коробки, но ближе REACH, деталей не проверяет (раньше — до 13 проверок на точку; test_hull_parts_tentacles
## зовёт touches сотни тысяч раз).
func test_touches_box_cut_same_answer() -> void:
	for r in [0.0, 0.7, 2.0]:
		var inside := 0
		var cut := 0
		var edge := 0
		for l in _grid():
			for d in [Vector3.ZERO, Vector3(0.37, 0.21, 0.53)]:
				var q: Vector3 = l + d
				var want := false
				var margin := 1.0
				for part: HullPlan.Part in EcoHull.parts(r):
					want = want or part.contains(q)
					margin = minf(margin, absf(_edge_margin(part, q)))
				if margin < 1e-3:
					# Точка ровно на границе детали (у MOD-028 сетка шагом 1,5 м ложится на плоскости
					# цилиндра корпуса): ответ зависит от микронного шума поворота мир↔корабль,
					# сравнивать нечего (#2187).
					edge += 1
					continue
				var before := EcoHull.checks
				if EcoHull.touches(_world_point(q), SHIP, YAW, r) != want:
					ok(false, "запас %.1f: %s" % [r, q])
					return
				if want:
					inside += 1
				elif q.distance_to(EcoHull.CENTER) <= EcoHull.REACH + r and not EcoHull.box(r).has_point(q):
					cut += 1
					if EcoHull.checks != before:
						ok(false, "вне коробки — без проверки деталей: %s" % q)
						return
		ok(edge < 150, "запас %.1f: пропущено на границах %d точек" % [r, edge])
		ok(inside > 200, "запас %.1f: внутри %d точек" % [r, inside])
		ok(cut > 100, "запас %.1f: отсечено коробкой %d точек" % [r, cut])


## Корабль целиком (`touches_whole`) — основной объём и все выступы: центр каждой детали HullPlan, кроме окон-пластин,
## касается. У старой оболочки есть выступы вне основного объёма (кожух двигателя |x| до 6,7 м там, где кормовой
## переход 3,6 м, рули, манипулятор) — они видны только в «целиком»; у MOD-028 выступов нет (рельс борта — часть
## основного объёма) и «целиком» совпадает с основным объёмом (#2187).
func test_whole_covers_every_part() -> void:
	var ship := Vector3(10, -20, 30)
	var yaw := 0.7
	for part: HullPlan.Part in HullPlan.parts():
		if part.form == HullPlan.Form.PLATE:
			continue
		var p := ship + part.pos.rotated(Vector3.UP, yaw)
		ok(EcoHull.touches_whole(p, ship, yaw), "%s — в корабле целиком" % part.name)
	var extras := 0
	for part: HullPlan.Part in HullPlan.parts():
		if part.piece != HullPlan.Piece.BODY and part.piece != HullPlan.Piece.NOSE and part.piece != HullPlan.Piece.STERN \
				and part.form != HullPlan.Form.PLATE:
			extras += 1
	var diff := 0
	for l in _grid():
		var p := _world_point(l)
		if EcoHull.touches(p, SHIP, YAW) != EcoHull.touches_whole(p, SHIP, YAW):
			diff += 1
	if extras == 0:
		eq(diff, 0, "без выступов «целиком» совпадает с основным объёмом")
	else:
		ok(diff > 0, "выступы корпуса видны в «целиком» (%d точек сетки)" % diff)
