extends TestCase
## Огнёвки (initStations, stationsUpdate, predUpdate в js/creatures.js; бестиарий): рачки на станциях чистки,
## облепляют хищника на чистке, кормятся на веернике пустой станции; у станции хищник бросает охоту (truce),
## корабль у станции в укрытии (shelter); в сцене — один MultiMesh.

const FLAT := -40.0
const FAR := Vector3(500, -30, 500)


static func _flat(_x: float, _z: float) -> float:
	return FLAT


## Мир: светляки, серпохвосты, станции на tops, огнёвки (веерники — по fan_spots, пусто — без веерников).
func _world(tops: Array[Vector3], fan_spots: Array[Vector2] = []) -> EcoWorld:
	var w := EcoWorld.new()
	w.ground = _flat
	w.ship.pos = FAR
	var fish := w.add(EcoFish.new()) as EcoFish
	var ps := w.add(EcoPred.new(fish)) as EcoPred
	ps.alert = 0.0  # бросок сразу: здесь чутьё и бросок; «замер» #1498 — test_eco_pred_zamer
	var lc := w.add(EcoLeech.new(ps, null, tops)) as EcoLeech
	var fans: EcoFan = null
	if not fan_spots.is_empty():
		var cur := w.add(EcoCurrent.new()) as EcoCurrent
		fans = w.add(EcoFan.new(cur, fan_spots)) as EcoFan
	w.add(EcoOgnevka.new(lc, fans))
	return w


func _sys(w: EcoWorld, kind: Variant) -> EcoSystem:
	for s in w.systems:
		if is_instance_of(s, kind):
			return s
	return null


func _notes(w: EcoWorld, species: String, note: String) -> Array[EcoBus.Event]:
	var out: Array[EcoBus.Event] = []
	for ev in w.bus.pending:
		if ev.species == species and ev.note == note:
			out.append(ev)
	return out


func _run(w: EcoWorld, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		w.step(EcoWorld.MAX_STEP)
		t += EcoWorld.MAX_STEP


## Все серпохвосты сыты и здоровы — не мешают проверке.
func _calm(ps: EcoPred) -> void:
	for pr in ps.all:
		pr.hunger = 0.0
		pr.leech = false
		pr.leech_cd = 1e6


# ---------- Рачки на станции ----------

func test_ten_shrimp_per_station() -> void:
	var tops: Array[Vector3] = [Vector3(0, -36, 0), Vector3(80, -36, 0)]
	var w := _world(tops)
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	eq(og.shrimp.size(), 20, "по 10 огнёвок на станцию")
	_calm(_sys(w, EcoPred) as EcoPred)
	_run(w, 3.0)
	for s in og.shrimp:
		ok(s.p.distance_to(tops[s.station]) < 2.0, "кружат над вершиной: %.2f м" % s.p.distance_to(tops[s.station]))
		near(s.dir.length(), 1.0, 1e-4)
	w.reset()
	eq(og.shrimp.size(), 20, "сброс мира — те же рачки")
	ok(og.shrimp[0].p.distance_to(tops[0]) < 2.0, "снова над вершиной")


## Б3 «плавность»: после сброса рачок уже там, куда его ведёт шаг (круг над вершиной, веерник); раньше все стояли
## в вершине и на первом шаге прыгали к веернику до 1,5 м за кадр (44 м/с).
func test_no_jump_after_reset() -> void:
	var top := Vector3(0, -40 + EcoLeech.TOP, 0)
	var tops: Array[Vector3] = [top]
	var fan_spots: Array[Vector2] = [Vector2(7, 0)]
	var w := _world(tops, fan_spots)
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	_calm(_sys(w, EcoPred) as EcoPred)
	var dt := 1.0 / 30.0
	var was: Array[Vector3] = []
	for s in og.shrimp:
		was.append(s.p)
	var worst := 0.0
	for i in 30 * 3:
		w.step(dt)
		for k in og.shrimp.size():
			worst = maxf(worst, og.shrimp[k].p.distance_to(was[k]) / dt)
			was[k] = og.shrimp[k].p
	ok(worst < 6.0, "рачки без рывков после сброса: %.2f м/с" % worst)


## Корабль на высоте дна + 3 м (`Helm.Ship.CLEARANCE`) проходит над огнецветом с вершиной 4,2 м: рачки не кружат
## внутри корпуса (светились в отсеках и на мостике), а держатся снаружи обшивки — и сразу после сброса, и на ходу;
## корабль ушёл — стая возвращается к вершине.
func test_shrimp_stay_outside_hull() -> void:
	var top := Vector3(0, FLAT + EcoLeech.TOP, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	_calm(_sys(w, EcoPred) as EcoPred)
	var dt := 1.0 / 30.0
	# корабль стоит над станцией: вершина — у самого днища
	w.ship.pos = Vector3(0, FLAT + Helm.Ship.CLEARANCE, -9)
	w.ship.yaw = 0.0
	ok(w.touches_ship(top), "проверка честная: вершина огнецвета внутри корпуса")
	w.reset()
	for s in og.shrimp:
		ok(not w.touches_ship(s.p), "после сброса рачок снаружи корпуса")
	var inside := 0
	var was: Array[Vector3] = []
	for s in og.shrimp:
		was.append(s.p)
	var worst := 0.0
	# стоит 2 с, затем проходит над станцией на 6 м/с (нос в −Z)
	for i in 30 * 6:
		if i >= 60:
			w.ship.pos += Vector3(0, 0, -6.0 * dt)
		w.step(dt)
		for k in og.shrimp.size():
			if w.touches_ship(og.shrimp[k].p):
				inside += 1
			worst = maxf(worst, og.shrimp[k].p.distance_to(was[k]) / dt)
			was[k] = og.shrimp[k].p
	eq(inside, 0, "рачки ни на шаге не внутри корпуса")
	ok(worst < 15.0, "обшивка толкает без рывков: %.1f м/с" % worst)
	_run(w, 6.0)
	var far := 0.0
	for s in og.shrimp:
		far = maxf(far, s.p.distance_to(top))
	ok(far < 2.5, "корабль ушёл — стая снова над вершиной: %.2f м" % far)


## Б3: хищник встал на чистку в 8 м от вершины — стая плывёт к нему не быстрее DART (раньше доля lerp давала
## 26 м/с за шаг — нашла `test_eco_reset_jumps`), но всё равно облепляет его за пару секунд.
func test_no_dart_to_pred_on_cleaning() -> void:
	var top := Vector3(0, -36, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var ps := _sys(w, EcoPred) as EcoPred
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	_calm(ps)
	_run(w, 1.0)
	var pr := ps.all[0]
	pr.leech = true
	pr.hunger = 0.2
	pr.agent.p = top + Vector3(8, 0, 0)
	var dt := EcoWorld.MAX_STEP
	var was: Array[Vector3] = []
	for s in og.shrimp:
		was.append(s.p)
	var worst := 0.0
	var t := 0.0
	while t < 4.0:
		w.step(dt)
		t += dt
		for k in og.shrimp.size():
			worst = maxf(worst, og.shrimp[k].p.distance_to(was[k]) / dt)
			was[k] = og.shrimp[k].p
	eq((_sys(w, EcoLeech) as EcoLeech).stations[0].busy, pr.index, "хищник на чистке")
	# рачок шагает через шаг мира: за свой шаг (2 dt) — не дальше DART · 2 dt
	ok(worst <= EcoOgnevka.DART * 2.0 + 1e-3, "к хищнику без рывка: %.2f м/с за шаг мира" % worst)
	for s in og.shrimp:
		ok(s.p.distance_to(pr.agent.p) < 1.8, "облепили: %.2f м" % s.p.distance_to(pr.agent.p))


func test_swim_capped() -> void:
	var v := EcoOgnevka.swim(Vector3.ZERO, Vector3.ZERO, Vector3(10, 0, 0), 0.1)
	near(v.x, EcoOgnevka.ACCEL * 0.1, 1e-5, "с места — не быстрее ACCEL")
	v = EcoOgnevka.swim(Vector3.ZERO, Vector3(EcoOgnevka.DART, 0, 0), Vector3(10, 0, 0), 0.1)
	near(v.x, EcoOgnevka.DART, 1e-5, "далеко — не быстрее DART")
	v = EcoOgnevka.swim(Vector3.ZERO, Vector3(1.5, 0, 0), Vector3(0.5, 0, 0), 0.1)
	near(v.x, 0.5 * EcoOgnevka.FOLLOW, 1e-5, "близко — ход по остатку")


## Б3: хищник встал на чистку — стая трогается к нему и встаёт у него без рывка: ход меняется не быстрее ACCEL.
## Раньше ход прыгал с 0,7 до 4 м/с за шаг рачка (58 м/с², нашёл обход мира по ускорениям у старта 00).
func test_no_jerk_to_pred_on_cleaning() -> void:
	var top := Vector3(0, -36, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var ps := _sys(w, EcoPred) as EcoPred
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	_calm(ps)
	_run(w, 2.0)
	var pr := ps.all[0]
	pr.leech = true
	pr.hunger = 0.2
	pr.agent.p = top + Vector3(8, 0, 0)
	var dt := EcoWorld.MAX_STEP
	var pos: Array[Vector3] = []
	var vel: Array[Vector3] = []
	for s in og.shrimp:
		pos.append(s.p)
		vel.append(Vector3.INF)
	var worst := 0.0
	var fastest := 0.0
	# рачок шагает через шаг мира: ход и ускорение — по его шагу (2 dt)
	for i in int(4.0 / dt / 2.0):
		w.step(dt)
		w.step(dt)
		for k in og.shrimp.size():
			var v := (og.shrimp[k].p - pos[k]) / (dt * 2.0)
			if vel[k].is_finite():
				worst = maxf(worst, (v - vel[k]).length() / (dt * 2.0))
			fastest = maxf(fastest, v.length())
			vel[k] = v
			pos[k] = og.shrimp[k].p
	ok(fastest > EcoOgnevka.DART * 0.9, "к хищнику плывут полным ходом: %.2f м/с" % fastest)
	ok(worst <= EcoOgnevka.ACCEL + 0.5, "ход меняется плавно: %.1f м/с² (не больше %.0f)" % [worst, EcoOgnevka.ACCEL])
	for s in og.shrimp:
		ok(s.p.distance_to(pr.agent.p) < 1.8, "облепили: %.2f м" % s.p.distance_to(pr.agent.p))


## Б3: нос рачка догоняет ход, а не прыгает за шаг; почти стоит — держит курс (раньше щёлкал на касательную).
func test_nose_turns_smoothly() -> void:
	var top := Vector3(0, -36, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	_calm(_sys(w, EcoPred) as EcoPred)
	for s in og.shrimp:
		near(s.dir.length(), 1.0, 1e-4, "курс задан с начала")
		near(s.dir.y, 0.0, 1e-4, "первый курс — по кругу над вершиной")
	_run(w, 3.0)
	var was: Array[Vector3] = []
	var pos: Array[Vector3] = []
	for s in og.shrimp:
		s.dir = -s.dir  # развернули носом против хода
		was.append(s.dir)
		pos.append(s.p)
	w.step(EcoWorld.MAX_STEP)
	w.step(EcoWorld.MAX_STEP)
	var cap := EcoOgnevka.LOOK_MAX * EcoWorld.MAX_STEP * 2.0 + 1e-3
	for k in og.shrimp.size():
		var s := og.shrimp[k]
		ok(s.dir.angle_to(was[k]) <= cap, "за шаг рачка нос повернул на %.2f рад (не больше %.2f)" % [s.dir.angle_to(was[k]), cap])
		near(s.dir.length(), 1.0, 1e-4)
	_run(w, 1.5)
	for k in og.shrimp.size():
		var s := og.shrimp[k]
		var p0 := s.p
		w.step(EcoWorld.MAX_STEP)
		w.step(EcoWorld.MAX_STEP)
		var mv := s.p - p0
		if mv.length() > 1e-3:
			ok(s.dir.angle_to(mv) < 0.35, "через 1,5 с нос по ходу: %.2f рад" % s.dir.angle_to(mv))
	var d := Vector3(0, 0, -1)
	var st := EcoOgnevka.Shrimp.new()
	st.dir = d
	EcoOgnevka.steer(st, Vector3.ZERO, 0.1)
	eq(st.dir, d, "хода нет и не поворачивал — курс тот же")
	EcoOgnevka.steer(st, Vector3(0, 0, 1), 0.1)
	near(st.dir.angle_to(d), EcoOgnevka.TURN_ACCEL * 0.1 * 0.1, 1e-4,
		"навстречу с места — поворот набирается, а не сразу LOOK_MAX")
	for i in 40:
		EcoOgnevka.steer(st, Vector3(0, 0, 1), 0.1)
		ok(st.spin.length() <= EcoOgnevka.LOOK_MAX + 1e-4, "не быстрее LOOK_MAX: %.2f" % st.spin.length())
	ok(st.dir.angle_to(Vector3(0, 0, 1)) < 0.05, "развернулся по ходу: %.2f рад" % st.dir.angle_to(Vector3(0, 0, 1)))


## Б3 (#1400): скорость поворота носа набирается и гаснет не быстрее TURN_ACCEL — смена цели (хищник встал на
## чистку) не срывает нос с места на LOOK_MAX за шаг (tools/jerk.gd near=50: было 58–68 рад/с²).
func test_nose_turn_has_inertia() -> void:
	var top := Vector3(0, -36, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var ps := _sys(w, EcoPred) as EcoPred
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	_calm(ps)
	_run(w, 3.0)
	var pr := ps.all[0]
	pr.leech = true
	pr.hunger = 0.2
	pr.agent.p = top + Vector3(6, 0, 0)
	var spins: Array[Vector3] = []
	var dirs: Array[Vector3] = []
	for s in og.shrimp:
		spins.append(s.spin)
		dirs.append(s.dir)
	var sdt := EcoWorld.MAX_STEP * 2.0
	var worst := 0.0
	var turned := 0.0
	for n in 90:
		w.step(EcoWorld.MAX_STEP)
		w.step(EcoWorld.MAX_STEP)
		for k in og.shrimp.size():
			var s := og.shrimp[k]
			worst = maxf(worst, (s.spin - spins[k]).length() / sdt)
			var sp := s.spin.length()
			var ahead: Vector3 = dirs[k] if sp < 1e-6 else dirs[k].rotated(s.spin / sp, sp * sdt)
			ok(s.dir.distance_to(ahead) < 1e-3, "нос идёт ровно со скоростью spin: %.4f" % s.dir.distance_to(ahead))
			turned = maxf(turned, s.spin.length())
			spins[k] = s.spin
			dirs[k] = s.dir
	ok(worst <= EcoOgnevka.TURN_ACCEL + 1e-3, "угловое ускорение %.1f рад/с² (не больше %.0f)" % [worst, EcoOgnevka.TURN_ACCEL])
	ok(turned > 2.0, "рачки поворачивают: до %.1f рад/с" % turned)
	for sh in og.shrimp:
		ok(absf(sh.dir.y) < 0.85, "не кувыркается носом отвесно: dir.y %.2f" % sh.dir.y)


## Разворот назад — вокруг вертикали (рачок не кувыркается носом через низ); почти стоит — нос не крутит.
func test_reverse_turns_level() -> void:
	var st := EcoOgnevka.Shrimp.new()
	st.dir = Vector3(0, -0.3, -1).normalized()
	var low := 0.0
	for i in 30:
		EcoOgnevka.steer(st, Vector3(0, -0.03, 1) * 0.2, 0.1)
		low = minf(low, st.dir.y)
	ok(low > -0.6, "в развороте нос не ниже: %.2f" % low)
	ok(st.dir.angle_to(Vector3(0, -0.03, 1).normalized()) < 0.1, "развернулся: %.2f" % st.dir.angle_to(Vector3(0, -0.03, 1).normalized()))
	var still := EcoOgnevka.Shrimp.new()
	still.dir = Vector3(1, 0, 0)
	var going := EcoOgnevka.Shrimp.new()
	going.dir = Vector3(1, 0, 0)
	for i in 3:
		EcoOgnevka.steer(still, Vector3(-1, 0, 0) * 0.001, 0.1)
		EcoOgnevka.steer(going, Vector3(-1, 0, 0) * 0.1, 0.1)
	ok(still.spin.length() < going.spin.length() * 0.2,
		"ход 1 см/с — нос почти не трогается: %.2f рад/с (на ходу %.2f)" % [still.spin.length(), going.spin.length()])


func test_shrimp_swarm_pred_on_cleaning() -> void:
	var top := Vector3(0, -36, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var ps := _sys(w, EcoPred) as EcoPred
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	_calm(ps)
	var pr := ps.all[0]
	pr.leech = true
	pr.hunger = 0.2
	pr.agent.p = top + Vector3(1, 0, 0)
	_run(w, 2.0)
	eq(pr.mode, EcoPred.Mode.CLEAN, "заражённый на чистке")
	eq((_sys(w, EcoLeech) as EcoLeech).stations[0].busy, pr.index)
	for s in og.shrimp:
		ok(s.p.distance_to(pr.agent.p) < 1.8, "огнёвки облепили хищника: %.2f м" % s.p.distance_to(pr.agent.p))


func test_half_feed_on_fan_of_idle_station() -> void:
	var top := Vector3(0, -40 + EcoLeech.TOP, 0)
	var tops: Array[Vector3] = [top]
	var fan_spots: Array[Vector2] = [Vector2(7, 0)]
	var w := _world(tops, fan_spots)
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	var fans := _sys(w, EcoFan) as EcoFan
	_calm(_sys(w, EcoPred) as EcoPred)
	ok(og.fan_at((_sys(w, EcoLeech) as EcoLeech).stations[0]) == fans.fans[0], "веерник у подножия огнецвета — станции")
	_run(w, 3.0)
	for k in og.shrimp.size():
		var s := og.shrimp[k]
		if k % 2 == 1:
			ok(s.p.distance_to(fans.fans[0].top) < 2.0, "нечётные кормятся на веернике")
		else:
			ok(s.p.distance_to(top) < 2.0, "чётные над вершиной")


func test_fan_note_when_ship_near_idle_station() -> void:
	var top := Vector3(0, -40 + EcoLeech.TOP, 0)
	var tops: Array[Vector3] = [top]
	var fan_spots: Array[Vector2] = [Vector2(7, 0)]
	var w := _world(tops, fan_spots)
	_calm(_sys(w, EcoPred) as EcoPred)
	w.ship.pos = Vector3(30, -30, 0)
	_run(w, 1.0)
	var ev := _notes(w, "fan", "ognevka")
	eq(ev.size(), 1, "корабль у пустой станции — огнёвки на веернике")
	ok(ev[0].text().contains("кружевном веере"), ev[0].text())
	ok(ev[0].text().begins_with("Рачки-чистильщики"), ev[0].text())
	ok(ev[0].is_observation(), "заметка веерника «огнёвки кормятся»")
	_run(w, 60.0)
	eq(_notes(w, "fan", "ognevka").size(), 1, "не чаще раза в 120 с")
	w.scanned = func(id: String) -> bool: return id == "fan" or id == "ognevka"
	ok(ev[0].text().begins_with("Огнёвки кормятся на веернике"), ev[0].text())


# ---------- Перемирие ----------

func test_truce_drops_hunt_near_station() -> void:
	var top := Vector3(0, -36, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var ps := _sys(w, EcoPred) as EcoPred
	var fish := _sys(w, EcoFish) as EcoFish
	_calm(ps)
	var pr := ps.all[0]
	var f := fish.all[0]
	f.agent.p = top + Vector3(3, 0, 0)
	pr.agent.p = top + Vector3(30, 0, 0)
	pr.prey = f
	pr.mode = EcoPred.Mode.HUNT
	pr.agent.timer = 12.0
	w.step(EcoWorld.MAX_STEP)
	eq(pr.mode, EcoPred.Mode.PATROL, "светляк у станции — охота брошена")
	eq(pr.prey, null)
	var ev := _notes(w, "ognevka", "truce")
	eq(ev.size(), 1)
	ok(ev[0].text().contains("бросил охоту у станции чистки"), ev[0].text())
	ok(ev[0].is_observation(), "заметка «у станции не охотится»")
	near(pr.truce_cd, EcoOgnevka.TRUCE_CD, 0.1)
	pr.prey = f
	pr.mode = EcoPred.Mode.HUNT
	pr.agent.timer = 12.0
	w.step(EcoWorld.MAX_STEP)
	eq(pr.mode, EcoPred.Mode.PATROL)
	eq(_notes(w, "ognevka", "truce").size(), 1, "сообщение не чаще раза в 40 с")


func test_fish_near_station_not_chosen() -> void:
	var top := Vector3(0, -36, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var ps := _sys(w, EcoPred) as EcoPred
	var fish := _sys(w, EcoFish) as EcoFish
	var skip := ps._hidden_fish()
	ok(skip.is_valid())
	var f := fish.all[0]
	f.agent.p = top + Vector3(5, 0, 0)
	ok(skip.call(f), "у станции светляка не трогают (nearStation)")
	f.agent.p = top + Vector3(20, 0, 0)
	ok(not skip.call(f), "дальше 14 м — добыча")


# ---------- Укрытие корабля ----------

func test_ship_sheltered_at_station() -> void:
	var top := Vector3(0, -36, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var ps := _sys(w, EcoPred) as EcoPred
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	_calm(ps)
	w.ship.pos = top + Vector3(10, 0, 0)
	ok(ps.ship_sheltered(w), "корабль ближе 18 м к вершине — в укрытии")
	ok(og.shelter(top + Vector3(17.9, 0, 0)) != null)
	ok(og.shelter(top + Vector3(18.1, 0, 0)) == null)
	var pr := ps.all[0]
	pr.agent.p = w.ship.pos + Vector3(20, 0, 0)
	pr.hunger = 0.7
	pr.cooldown = 0.0
	w.ship.light_on = true
	w.step(EcoWorld.MAX_STEP)
	ok(pr.mode != EcoPred.Mode.CHARGE, "в укрытии на корабль не бросается")
	ok(pr.cooldown >= EcoOgnevka.SHELTER_PAUSE - 0.1, "пауза 8 с: %.2f" % pr.cooldown)
	var ev := _notes(w, "ognevka", "shelter")
	eq(ev.size(), 1)
	ok(ev[0].text().contains("не трогает корабль у станции чистки"), ev[0].text())
	ok(ev[0].is_observation(), "заметка «корабль может переждать у станции»")

	w.ship.pos = top + Vector3(60, 0, 0)
	pr.agent.p = w.ship.pos + Vector3(20, 0, 0)
	pr.cooldown = 0.0
	pr.mode = EcoPred.Mode.PATROL
	w.step(EcoWorld.MAX_STEP)
	eq(pr.mode, EcoPred.Mode.CHARGE, "вне укрытия — бросок, как раньше")


func test_charge_turns_away_from_shelter() -> void:
	var top := Vector3(0, -36, 0)
	var tops: Array[Vector3] = [top]
	var w := _world(tops)
	var ps := _sys(w, EcoPred) as EcoPred
	_calm(ps)
	var pr := ps.all[0]
	pr.agent.p = top + Vector3(40, 0, 0)
	pr.hunger = 0.7
	pr.cooldown = 0.0
	w.ship.light_on = true
	w.ship.pos = top + Vector3(60, 0, 0)
	w.step(EcoWorld.MAX_STEP)
	eq(pr.mode, EcoPred.Mode.CHARGE, "корабль ещё не у станции — бросок")
	w.ship.pos = top + Vector3(5, 0, 0)
	w.step(EcoWorld.MAX_STEP)
	eq(pr.mode, EcoPred.Mode.RETREAT, "корабль у станции — отвернул")
	ok(pr.cooldown >= EcoOgnevka.TURN_AWAY_PAUSE - 0.1, "15 с не нападает")
	near(pr.agent.timer, EcoOgnevka.TURN_AWAY_TIME, 0.1)
	ok(pr.agent.goal.y <= EcoPred.GOAL_CEILING)
	var ev := _notes(w, "ognevka", "shelter")
	eq(ev.size(), 1)
	ok(ev[0].text().contains("отвернул"), ev[0].text())
	eq(w.hits, 0, "корпус цел")


func test_no_ognevka_no_shelter() -> void:
	var w := EcoWorld.new()
	w.ground = _flat
	var ps := w.add(EcoPred.new()) as EcoPred
	ps.alert = 0.0  # бросок сразу: здесь чутьё и бросок; «замер» #1498 — test_eco_pred_zamer
	w.add(EcoLeech.new(ps, null, [Vector3(0, -36, 0)] as Array[Vector3]))
	w.ship.pos = Vector3(5, -36, 0)
	ok(not ps.ship_sheltered(w), "без огнёвок укрытия нет")


# ---------- Сканер и сцена ----------

func test_scanner_sees_stations_not_sonar() -> void:
	var tops: Array[Vector3] = [Vector3(0, -36, 0), Vector3(80, -36, 0)]
	var w := _world(tops)
	var found: Array[Dictionary] = []
	for t in w.scan_targets():
		if t.species == "ognevka":
			found.append(t)
	eq(found.size(), 2, "станция — цель сканера")
	eq(found[0].pos, tops[0])
	near(found[0].r, EcoOgnevka.SCAN_R, 1e-6)
	ok(not found[0].sonar, "сонар огнёвок не видит")


func test_view_one_multimesh() -> void:
	var tops: Array[Vector3] = [Vector3(0, -36, 0), Vector3(80, -36, 0), Vector3(0, -36, 80)]
	var w := _world(tops)
	var og := _sys(w, EcoOgnevka) as EcoOgnevka
	_run(w, 1.0)
	var v := OgnevkaView.new(og)
	tree.root.add_child(v)
	await frames(1)
	eq(v.mesh.multimesh.instance_count, 30, "все огнёвки — один MultiMesh")
	eq(v.mesh.layers, OceanView.LAYER_WORLD)
	eq(v.placed.size(), 30)
	near(v.placed[3].origin.distance_to(og.shrimp[3].p), 0.0, 1e-5)
	var axis := v.placed[3].basis.z.normalized()
	near(absf(axis.dot(og.shrimp[3].dir)), 1.0, 1e-3, "нос модели — по ходу")
	v.queue_free()
	await frames(1)


func test_eco_view_has_ognevka() -> void:
	var ev := EcoView.new()
	tree.root.add_child(ev)
	await frames(1)
	ok(ev.ognevka != null)
	eq(ev.ognevka.leeches, ev.leeches)
	eq(ev.preds.ognevka, ev.ognevka)
	eq(ev.ognevka.shrimp.size(), ev.leeches.stations.size() * EcoOgnevka.PER_STATION)
	ev.step(0.1, EcoLink.ShipState.new())
	ok(ev.ognevka_view.placed.size() > 0)
	ev.queue_free()
	await frames(1)


## Место рачка из буфера вида (строки transform 3 × 4).
static func _at(buf: PackedFloat32Array, slot: int) -> Vector3:
	var o := slot * OgnevkaView.STRIDE
	return Vector3(buf[o + 3], buf[o + 7], buf[o + 11])


func test_view_lite_draws_half_per_station() -> void:
	var view := EcoView.new()
	view.ground = Seabed.height
	tree.root.add_child(view)
	await frames(1)
	var ov := view.ognevka_view
	var n := view.leeches.stations.size()
	var all := n * EcoOgnevka.PER_STATION
	ok(n > 0, "станции есть")
	eq(ov.drawn(), all, "на «Обычно» — все рачки")
	view.set_lite(true)
	ok(ov.lite, "огнёвки — на «Экономно»")
	eq(ov.drawn(), all / 2, "половина рачков")
	var seen := {}
	for i in all:
		var s := OgnevkaView.slot(i, n, true)
		seen[s] = true
		eq(s < ov.drawn(), OgnevkaView.lite_shown(i % EcoOgnevka.PER_STATION), "видно только показанное (%d)" % i)
	eq(seen.size(), all, "места в буфере не повторяются")
	var even := 0
	var odd := 0
	for k in EcoOgnevka.PER_STATION:
		if OgnevkaView.lite_shown(k):
			even += 1 if k % 2 == 0 else 0
			odd += 1 if k % 2 == 1 else 0
	ok(even > 0 and odd > 0, "видны и рачки у вершины (чётные), и кормящиеся на веернике (нечётные)")
	for k in 4:
		view.step(EcoWorld.MAX_STEP, EcoLink.ShipState.new())
	var i := EcoOgnevka.PER_STATION + 2   # вторая станция, показанный рачок
	near(_at(ov._buffer, OgnevkaView.slot(i, n, true)).distance_to(view.ognevka.shrimp[i].p), 0.0, 1e-4,
		"видимый рачок — на своём месте буфера")
	view.ground = Seabed.height   # сброс мира — виды пересобираются
	ok(view.ognevka_view.lite and view.ognevka_view.drawn() == all / 2, "сброс мира — снова «Экономно»")
	view.set_lite(false)
	ov = view.ognevka_view
	eq(ov.drawn(), all, "назад — все")
	i = EcoOgnevka.PER_STATION + 3
	near(_at(ov._buffer, i).distance_to(view.ognevka.shrimp[i].p), 0.0, 1e-4, "буфер снова по номеру")
	view.queue_free()
	await frames(1)


func test_view_shrimp_stroke() -> void:
	# гребок: толчок быстро, распрямление плавно, без скачков; висящий гребёт слабее бросающегося
	var ph := 1.3
	var top := 0.0
	var low := 1.0
	var prev := OgnevkaView.stroke(0.0, ph, EcoOgnevka.DART)
	var jump := 0.0
	var rise := 0
	var fall := 0
	for i in range(1, 2000):
		var c := OgnevkaView.stroke(i * 0.001, ph, EcoOgnevka.DART)
		jump = maxf(jump, absf(c - prev))
		if c > prev:
			rise += 1
		elif c < prev:
			fall += 1
		prev = c
		top = maxf(top, c)
		low = minf(low, c)
	near(top, 1.0, 0.01, "бросок — во весь размах")
	near(low, 0.0, 0.01, "между гребками распрямлён")
	ok(jump < 0.02, "без скачков за 1 мс (%.3f)" % jump)
	ok(rise * 2 < fall, "толчок быстрее распрямления (%d против %d)" % [rise, fall])
	var still := 0.0
	for i in 2000:
		still = maxf(still, OgnevkaView.stroke(i * 0.001, ph, 0.0))
	near(still, OgnevkaView.STROKE_STILL, 0.01, "висящий гребёт на долю размаха")
	ok(OgnevkaView.stroke(0.4, 0.2, 1.0) != OgnevkaView.stroke(0.4, 2.9, 1.0), "у рачков своя фаза")


func test_view_model_stroke_in_shader() -> void:
	# #2198: тело — модель MOD-031, гребок переехал в вершинный шейдер по времени мира (uniform sway_t,
	# размах в INSTANCE_CUSTOM.x); place() — чистая ориентация и размер, от времени не зависит
	var s := EcoOgnevka.Shrimp.new()
	s.dir = Vector3(0, 0, -1)
	s.v = Vector3(0, 0, -EcoOgnevka.DART)
	s.phase = 0.7
	var x := OgnevkaView.place(s, 0.3)
	near(x.basis.z.length(), 1.0, 1e-5, "длина тела — без гребка в расстановке")
	near(x.basis.x.length(), 1.0, 1e-5, "ширина — без гребка")
	near(x.basis.z.normalized().dot(s.dir), 1.0, 1e-4, "нос — по ходу")
	near(x.basis.y.normalized().dot(Vector3.UP), 1.0, 1e-4, "спина — вверх")
	near(OgnevkaView.place(s, 0.8).basis.determinant(), x.basis.determinant(), 1e-6, "поза не зависит от t")
	var code := OgnevkaView.shader_code()
	ok(code.contains("sway_t") and code.contains("INSTANCE_CUSTOM.x"), "гребок — в шейдере по времени мира")
	ok(code.contains("%.5f" % OgnevkaView.STROKE_SHORT) and code.contains("%.5f" % OgnevkaView.STROKE_RATE),
		"числа гребка — из OgnevkaView")
	ok(code.contains("eco_bio"), "свечение пятен — через eco_bio")
	ok(code.contains("ANT_BL") and code.contains("%.5f" % EcoOgnevkaModel.ANT_TIP_L.z), "усики — по разметке MOD-031")
	eq(OgnevkaView.build().get_surface_count(), 1, "меш — одна поверхность модели")


func test_eco_view_strokes_by_world_time() -> void:
	var ev := EcoView.new()
	tree.root.add_child(ev)
	await frames(1)
	var ship := EcoLink.ShipState.new()
	ev.step(0.1, ship)
	ev.step(0.1, ship)
	var i := ev.ognevka.moved_half()  # шагнувшие в этом шаге переписаны с временем мира
	var s := ev.ognevka.shrimp[i]
	var n := ev.leeches.stations.size()
	var o := OgnevkaView.slot(i, n, ev.ognevka_view.lite) * OgnevkaView.STRIDE
	near(ev.ognevka_view._buffer[o + 16], OgnevkaView.stroke_amp(s.v.length()), 1e-5, "размах гребка — от хода")
	near(ev.ognevka_view._buffer[o + 17], fposmod(s.phase / TAU, 1.0), 1e-5, "фаза гребка — из мира")
	var mat := ev.ognevka_view.mesh.multimesh.mesh.surface_get_material(0) as ShaderMaterial
	near(float(mat.get_shader_parameter("sway_t")), EcoShaders.sway_time, 1e-4, "шейдер гребёт по времени мира")
	near(ev.ognevka_view.placed[i].basis.z.length(), OgnevkaView.shrimp_scale(i), 1e-5,
		"расстановка — чистый размер (гребок — в шейдере)")
	ev.queue_free()
	await frames(1)
