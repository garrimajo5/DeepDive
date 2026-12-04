extends TestCase
## Стеклоуст (initEels, eelUpdate, onZap в js/creatures.js; ART-006): одно логово у трещины 02↔01 (#834), бросок на скребунов и светляков,
## присоска на стекле носа — EcoLink.DRAIN 3,2 ед./с, разряд сбрасывает; в сцене — камни, муть и пятна глаз MultiMesh,
## тело — моделью MOD-025 (EcoEelModel, #2107).

const FLAT := -40.0
const FAR := Vector3(500, -30, 500)
## Своё логово для тестов: устье на 1,1 м над дном.
const SPOT := Vector3(0, FLAT, 0)


static func _flat(_x: float, _z: float) -> float:
	return FLAT


func _notes(w: EcoWorld, note: String) -> Array[EcoBus.Event]:
	var out: Array[EcoBus.Event] = []
	for ev in w.bus.pending:
		if ev.species == EcoEel.ID and ev.note == note:
			out.append(ev)
	return out


## Ровное дно, корабль далеко, одно логово в SPOT; prey — скребуны и светляки (могут быть null).
func _world(g: EcoGrazer = null, f: EcoFish = null, w: EcoWorld = null) -> EcoWorld:
	if w == null:
		w = EcoWorld.new()
		w.ground = _flat
		w.ship.pos = FAR
	w.add(EcoEel.new(g, f, [SPOT] as Array[Vector3]))
	return w


func _eels(w: EcoWorld) -> EcoEel:
	for s in w.systems:
		if s is EcoEel:
			return s
	return null


func _drains(events: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in events:
		if e["type"] == EcoLink.DRAIN:
			out.append(e)
	return out


## Поставить корабль носом к логову (на юг, корпус уходит прочь от логова): нос в 15 м к северу и на 6 м выше устья.
func _ship_near(w: EcoWorld, e: EcoEel.Eel) -> void:
	w.ship.yaw = PI
	w.ship.pos = e.lair + Vector3(0, 6, -15) - EcoEel.FRONT.rotated(Vector3.UP, PI)


## Прогнать мир, пока стеклоуст не присосётся (не дольше limit с).
func _run_until_latched(w: EcoWorld, limit := 60.0) -> bool:
	var eels := _eels(w)
	var t := 0.0
	while t < limit and eels.latched == null:
		w.step(0.1)
		t += 0.1
	return eels.latched != null


# ---------- Расстановка ----------

## Б3 «плавность»: после сброса голова и звенья уже там, где их держит шаг в логове, — раньше на первом шаге голова
## прыгала на 0,3 м (9 м/с), звенья доезжали за SETTLE. Спрятанный стеклоуст качается не быстрее 0,6 м/с.
func test_no_jump_after_reset() -> void:
	var w := _world()
	var e := _eels(w).eels[0]
	var dt := 1.0 / 30.0
	var head := e.agent.p
	var segs := e.segs.duplicate()
	var worst := 0.0
	for i in 30 * 5:
		w.step(dt)
		worst = maxf(worst, e.agent.p.distance_to(head) / dt)
		for k in EcoEel.SEGS:
			worst = maxf(worst, e.segs[k].distance_to(segs[k]) / dt)
		head = e.agent.p
		segs = e.segs.duplicate()
	ok(worst < 0.6, "в логове без рывков: %.2f м/с" % worst)


func test_lair_on_ground() -> void:
	var w := EcoWorld.new()
	w.ground = Seabed.height
	var eels := w.add(EcoEel.new()) as EcoEel
	eq(eels.eels.size(), EcoEel.LAIRS.size(), "по стеклоусту на логово")
	eq(w.count(EcoEel.ID), EcoEel.LAIRS.size(), "стеклоусты в мире")
	for i in EcoEel.LAIRS.size():
		var e := eels.eels[i]
		var xz := EcoEel.LAIRS[i]
		near(e.lair.y, Seabed.height(xz.x, xz.y) + EcoEel.MOUTH_UP, 0.01, "устье %d на 1,1 м над дном" % i)
		near(Vector2(e.lair.x - xz.x, e.lair.z - xz.y).length(), EcoEel.MOUTH_OUT, 0.01, "устье на 0,3 м наружу")
		near(e.out.length(), 1.0, 1e-4, "расщелина смотрит вдоль дна")
		eq(e.out.y, 0.0, "горизонтально")
		eq(e.rocks.size(), 5, "пять камней логова")
		eq(e.mode, EcoEel.Mode.HIDE, "сидит в логове")
		eq(e.segs.size(), EcoEel.SEGS, "14 звеньев")
		ok(e.cd >= 10.0 and e.cd <= 25.0, "первый бросок через 10–25 с")
	var again := EcoWorld.new()
	again.ground = Seabed.height
	var e2 := again.add(EcoEel.new()) as EcoEel
	eq(e2.eels[0].out, eels.eels[0].out, "при том же зерне — то же логово")


# ---------- Слой 1 (#834): один читаемый эпизод у трещины 02↔01 ----------

## Ближайшая точка отрезка 02→01 к xz и доля пути по нему.
static func _on_crack_path(xz: Vector2) -> Vector2:
	var a := LayerMap.xz("02")
	var b := LayerMap.xz("01")
	var t := clampf((xz - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
	return a.lerp(b, t)


func test_single_lair_at_crack_02_01() -> void:
	eq(EcoEel.LAIRS.size(), 1, "одно логово — один читаемый эпизод, не три")
	var xz := EcoEel.LAIRS[0]
	var off := xz.distance_to(_on_crack_path(xz))
	ok(off < 20.0, "логово у трещины на подходе 02↔01: %.1f м от пути" % off)
	ok(xz.distance_to(LayerMap.xz("02")) > 50.0 and xz.distance_to(LayerMap.xz("01")) > 50.0,
		"посреди подхода, а не у самих мест")
	for id: String in ["00", "07", "09", "10", "01"]:
		var d := xz.distance_to(LayerMap.xz(id))
		ok(d >= EcoEel.LAIR_CLEAR, "логово в %.0f м от %s (места сохранения, терминал и серпохвост у цветка)" % [d, id])
	# путь обучения 00→01 мимо логова — дальше броска к стеклу
	var a := LayerMap.xz("00")
	var b := LayerMap.xz("01")
	var t := clampf((xz - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
	ok(xz.distance_to(a.lerp(b, t)) > EcoEel.WARN_R, "путь обучения 00→01 не задевает логово")


## Знак раньше угрозы: корабль идёт к логову носом на 4 м/с — строка про красный глаз приходит, пока нос дальше
## SHIP_R, к стеклу стеклоуст плывёт позже и ближе.
func test_eye_sign_before_threat() -> void:
	var w := _world()
	var eels := _eels(w)
	var e := eels.eels[0]
	e.cd = 0.0
	w.ship.yaw = PI   # нос к +z, логово впереди
	var sign_at := -1.0
	var go_at := -1.0
	for i in 400:
		var d := 90.0 - i * 0.4
		w.ship.pos = e.lair + Vector3(0, 6, -d)
		w.step(0.1)
		var nose := EcoEel.front(w.ship).distance_to(e.lair)
		if sign_at < 0.0 and _texts(w).has(EcoEel.WARN_UNKNOWN):
			sign_at = nose
		if go_at < 0.0 and e.mode == EcoEel.Mode.TO_SHIP:
			go_at = nose
			break
	ok(sign_at > 0.0, "знак пришёл")
	ok(go_at > 0.0, "стеклоуст всё же поплыл к стеклу")
	ok(sign_at > EcoEel.SHIP_R + 10.0, "знак пришёл при носе в %.0f м, дальше броска (28 м)" % sign_at)
	ok(sign_at - go_at >= 15.0, "знак на %.0f м раньше угрозы" % (sign_at - go_at))


## Знак — один раз за заход и не в разгар: в круге — тишина; вышел и вернулся — снова, но не раньше WARN_CD; висит на
## стекле — знака нет.
func test_eye_sign_once_per_visit() -> void:
	var w := _world()
	var e := _eels(w).eels[0]
	e.cd = 999.0   # сидит, к стеклу не плывёт
	var inside := e.lair + Vector3(0, 8, EcoEel.WARN_R - 10.0)
	var outside := e.lair + Vector3(0, 8, EcoEel.WARN_R + 20.0)
	var got := 0
	w.ship.pos = inside
	for i in 50:
		w.step(0.1)
		got += _texts(w).count(EcoEel.WARN_UNKNOWN)
	eq(got, 1, "в круге — одна строка")
	w.ship.pos = outside
	w.step(0.1)
	w.ship.pos = inside
	for i in 50:
		w.step(0.1)
		got += _texts(w).count(EcoEel.WARN_UNKNOWN)
	eq(got, 1, "вернулся сразу — тишина до WARN_CD")
	w.ship.pos = outside
	for i in int(EcoEel.WARN_CD * 10.0):
		w.step(0.1)
	w.ship.pos = inside
	w.step(0.1)
	got += _texts(w).count(EcoEel.WARN_UNKNOWN)
	eq(got, 2, "через WARN_CD — снова")


## Имя вида — только после скана (#1784, поправка владельца 13.11): до скана знак у логова без «стеклоуста»,
## после — с именем; присоска на стекле тоже тянет заряд под описательным именем, пока вид не изучен.
func test_names_only_after_scan() -> void:
	var known := [false]
	var w := _world()
	w.scanned = func(id: String) -> bool: return known[0] and id == EcoEel.ID
	var e := _eels(w).eels[0]
	e.cd = 999.0   # сидит, к стеклу не плывёт
	w.ship.pos = e.lair + Vector3(0, 8, EcoEel.WARN_R - 10.0)
	var before: Array[String] = []
	for i in 5:
		w.step(0.1)
		before.append_array(_texts(w))
	eq(before, [EcoEel.WARN_UNKNOWN] as Array[String], "до скана — знак без имени")
	ok(not EcoEel.WARN_UNKNOWN.to_lower().contains("стеклоуст"), "в строке без имени нет «стеклоуста»")
	ok(EcoEel.WARN_TEXT.contains("стеклоуста"), "строка изученного вида — с именем")
	known[0] = true
	eq(EcoEel.warn_text(w), EcoEel.WARN_TEXT, "после скана — с именем")
	w.ship.pos = e.lair + Vector3(0, 8, EcoEel.WARN_R + 20.0)
	for i in int(EcoEel.WARN_CD * 10.0) + 1:
		w.step(0.1)
	w.take_link()
	w.ship.pos = e.lair + Vector3(0, 8, EcoEel.WARN_R - 10.0)
	w.step(0.1)
	eq(_texts(w), [EcoEel.WARN_TEXT] as Array[String], "новый заход после скана — строка с именем")
	known[0] = false
	var w2 := _world()
	w2.scanned = func(id: String) -> bool: return known[0] and id == EcoEel.ID
	var e2 := _eels(w2).eels[0]
	e2.cd = 0.0
	_ship_near(w2, e2)
	ok(_run_until_latched(w2), "присосался")
	w2.take_link()
	w2.step(0.04)
	var d := _drains(w2.take_link())
	ok(d.size() == 1 and d[0]["by"] == "Прозрачный угорь", "до скана тянет «Прозрачный угорь»")
	known[0] = true
	w2.step(0.04)
	d = _drains(w2.take_link())
	ok(d.size() == 1 and d[0]["by"] == "Стеклоуст", "после скана — «Стеклоуст»")


## Обход есть: корабль идёт от 02 к 01 стороной, на 45 м от пути в сторону от логова, на 28 м глубины — дно ниже, нос
## всё время дальше SHIP_R, стеклоуст сидит в расщелине (бросается только на прямом пути).
func test_detour_past_lair() -> void:
	var w := EcoWorld.new()
	w.ground = Seabed.height
	var eels := w.add(EcoEel.new()) as EcoEel
	var e := eels.eels[0]
	e.cd = 0.0
	var a := LayerMap.xz("02")
	var b := LayerMap.xz("01")
	var lair := Vector2(e.lair.x, e.lair.z)
	var n := (b - a).normalized().orthogonal()
	if (lair - _on_crack_path(lair)).dot(n) > 0.0:
		n = -n   # в сторону от логова
	var dir := (b - a).normalized()
	w.ship.yaw = atan2(-dir.x, -dir.y)
	var closest := INF
	for i in 400:
		var p := a.lerp(b, i / 399.0) + n * 45.0
		var floor_y := Seabed.height(p.x, p.y)
		ok(floor_y < -32.0, "дно на обходе ниже корабля: %.1f м у (%.0f; %.0f)" % [floor_y, p.x, p.y])
		w.ship.pos = Vector3(p.x, -28.0, p.y)
		w.step(0.1)
		closest = minf(closest, EcoEel.front(w.ship).distance_to(e.lair))
		ok(e.mode == EcoEel.Mode.HIDE, "стеклоуст сидит в логове")
	ok(closest > EcoEel.SHIP_R, "нос не ближе %.0f м к логову" % closest)


static func _texts(w: EcoWorld) -> Array[String]:
	var out: Array[String] = []
	for ev in w.take_link():
		if ev.get("type", "") == EcoLink.MESSAGE:
			out.append(str(ev["text"]))
	return out


func test_hidden_body_in_crevice() -> void:
	var w := _world()
	var e := _eels(w).eels[0]
	w.run(2.0)
	eq(e.mode, EcoEel.Mode.HIDE, "корабль далеко, добычи нет — сидит")
	ok(e.agent.p.distance_to(e.lair) < 0.5, "голова у устья")
	for k in range(1, EcoEel.SEGS):
		ok((e.segs[k] - e.agent.p).dot(e.out) < 0.0, "звено %d — в глубине расщелины" % k)
	near(e.face.dot(e.out), 1.0, 1e-4, "смотрит из расщелины")


## Самый большой сдвиг звена и поворот головы за шаг 0,05 с, пока идёт мир (seconds с) или until() не true.
func _max_jump(w: EcoWorld, e: EcoEel.Eel, seconds: float) -> Vector2:
	var most := Vector2.ZERO
	var t := 0.0
	while t < seconds:
		var was := e.segs.duplicate()
		var face := e.face
		w.step(0.05)
		t += 0.05
		for k in EcoEel.SEGS:
			most.x = maxf(most.x, was[k].distance_to(e.segs[k]))
		most.y = maxf(most.y, face.angle_to(e.face))
	return most


func test_returns_into_crevice_smoothly() -> void:
	# Возвращается в логово, тело тянется за головой снаружи устья: в расщелину оно втягивается за SETTLE,
	# а не перескакивает за шаг (раньше хвост прыгал на 11 м, голова — на пол-оборота).
	var w := _world()
	var e := _eels(w).eels[0]
	w.ship.pos = e.lair + Vector3(0, 20, 40)   # корабль смотрит — ближе EcoLod.MID: стеклоуст шагает каждый кадр
	e.mode = EcoEel.Mode.RETURN
	e.cd = 30.0
	e.agent.p = e.lair + e.out * 8.0
	for k in EcoEel.SEGS:
		e.segs[k] = e.agent.p + e.out * (k * EcoEel.SEG_FOLLOW)
	e.face = -e.out
	var most := _max_jump(w, e, 3.0)
	eq(e.mode, EcoEel.Mode.HIDE, "вернулся в логово")
	ok(most.x < 1.6, "звено за шаг сдвинулось не больше 1,6 м (%.2f)" % most.x)
	ok(most.y < EcoEel.FACE_MAX * 0.05 + 1e-3, "голова за шаг повернулась не больше 0,35 рад (%.2f)" % most.y)
	for k in range(1, EcoEel.SEGS):
		ok((e.segs[k] - e.agent.p).dot(e.out) < 0.0, "звено %d — в глубине расщелины" % k)
	near(e.face.dot(e.out), 1.0, 1e-4, "смотрит из расщелины")


func test_latches_smoothly() -> void:
	# На стекло тело ложится за SETTLE, а не прыгает на окно за шаг; по пути — мимо корпуса.
	var w := _world()
	var e := _eels(w).eels[0]
	e.cd = 0.0
	_ship_near(w, e)
	var t := 0.0
	var jump := 0.0   # самый большой сдвиг звена за последний шаг пути к носу и шаг, на котором присосался
	while t < 60.0 and not e.latched():
		var was := e.segs.duplicate()
		w.step(0.05)
		t += 0.05
		jump = 0.0
		for k in EcoEel.SEGS:
			jump = maxf(jump, was[k].distance_to(e.segs[k]))
	ok(e.latched(), "присосался")
	ok(jump < 1.2, "на шаге, где присосался, звенья не прыгнули на стекло (%.2f м)" % jump)
	var most := _max_jump(w, e, EcoEel.SETTLE + 0.2)
	ok(most.x < 1.2, "звено за шаг сдвинулось не больше 1,2 м (%.2f)" % most.x)
	ok(most.y < EcoEel.FACE_MAX * 0.05 + 1e-3, "голова за шаг повернулась не больше 0,35 рад (%.2f)" % most.y)
	for k in EcoEel.SEGS:
		ok(not EcoHull.touches(e.segs[k], w.ship.pos, w.ship.yaw), "звено %d не в корпусе" % k)
		near(e.segs[k].distance_to(EcoEel.latch_point(w.ship, k, w.time)), 0.0, 1e-4, "звено %d на стекле" % k)


func test_turn_face() -> void:
	var f := EcoEel.turn_face(Vector3.FORWARD, Vector3.BACK, 0.05)
	near(Vector3.FORWARD.angle_to(f), EcoEel.FACE_MAX * 0.05, 1e-4, "назад — не быстрее 7 рад/с")
	near(f.y, 0.0, 1e-5, "ровно назад — разворот по горизонтали")
	var g := EcoEel.turn_face(Vector3.FORWARD, Vector3.FORWARD.rotated(Vector3.UP, 0.1), 0.05)
	near(Vector3.FORWARD.angle_to(g), 0.1 * (1.0 - exp(-EcoEel.FACE_FOLLOW * 0.05)), 1e-4, "малый угол — долей")
	eq(EcoEel.turn_face(Vector3.RIGHT, Vector3.RIGHT, 0.05), Vector3.RIGHT, "уже смотрит — так и есть")


# ---------- Охота ----------

func test_strikes_grazer() -> void:
	var w := EcoWorld.new()
	w.ground = _flat
	w.ship.pos = FAR
	var moss := w.add(EcoMoss.new([SPOT + Vector3(4, 0, 0)] as Array[Vector3])) as EcoMoss
	var g := w.add(EcoGrazer.new(moss, 2)) as EcoGrazer
	_world(g, null, w)
	var eels := _eels(w)
	var e := eels.eels[0]
	e.cd = 0.0
	var t := 0.0
	while t < 30.0 and _notes(w, "eelcatch").is_empty():
		w.step(0.1)
		t += 0.1
	var ev := _notes(w, "eelcatch")
	eq(ev.size(), 1, "утащил скребуна")
	if ev.size() == 1:
		ok(ev[0].text().contains("утащил") and ev[0].text().contains("в расщелину"), ev[0].text())
	eq(g.all.filter(func(x): return not x.agent.alive).size(), 1, "одного скребуна нет")
	eq(e.mode, EcoEel.Mode.RETURN, "возвращается в логово")
	near(e.cd, EcoEel.CD_FED, 0.2, "сыт — 25 с")
	w.run(5.0)
	eq(e.mode, EcoEel.Mode.HIDE, "снова в логове")


func test_strikes_fish() -> void:
	var w := EcoWorld.new()
	w.ground = _flat
	w.ship.pos = FAR
	var f := w.add(EcoFish.new()) as EcoFish
	_world(null, f, w)
	var e := _eels(w).eels[0]
	e.cd = 0.0
	var fish := f.all[0]
	var t := 0.0
	while t < 20.0 and e.mode == EcoEel.Mode.HIDE:
		fish.agent.p = e.lair + Vector3(2, 0, 0)
		w.step(0.05)
		t += 0.05
	eq(e.mode, EcoEel.Mode.STRIKE, "светляк ближе 6 м — бросок")
	w.run(3.0)
	eq(_notes(w, "eelcatch").size(), 1, "схватил светляка")
	ok(not fish.agent.alive, "светляк съеден")


func test_strike_gives_up() -> void:
	var w := EcoWorld.new()
	w.ground = _flat
	w.ship.pos = FAR
	var f := w.add(EcoFish.new()) as EcoFish
	_world(null, f, w)
	var e := _eels(w).eels[0]
	var fish := f.all[0]
	e.mode = EcoEel.Mode.STRIKE
	e.prey_fish = fish
	e.timer = EcoEel.STRIKE_TIME
	fish.agent.p = e.lair + Vector3(200, 0, 0)
	for i in 70:
		fish.agent.p = e.lair + Vector3(200, 0, 0)
		w.step(0.05)
	eq(e.mode, EcoEel.Mode.RETURN, "за 3 с не догнал — назад")
	near(e.cd, EcoEel.CD_MISS, 0.5, "пауза 8 с")
	ok(fish.agent.alive, "светляк ушёл")


# ---------- Корабль ----------

func test_latches_on_glass_and_drains() -> void:
	var w := _world()
	var eels := _eels(w)
	var e := eels.eels[0]
	e.cd = 0.0
	_ship_near(w, e)
	ok(_run_until_latched(w), "корабль у логова — присосался")
	eq(e.mode, EcoEel.Mode.LATCHED, "на стекле")
	eq(_notes(w, "latch").size(), 1, "наблюдение «latch»")
	ok(_notes(w, "latch")[0].text().ends_with("присосался к корпусу!"), "строка на приборы")
	w.take_link()
	w.step(0.12)   # три подшага — одно событие
	var d := _drains(w.take_link())
	eq(d.size(), 1, "одно DRAIN за шаг, сколько бы ни было подшагов")
	if d.size() == 1:
		eq(d[0]["by"], "Прозрачный угорь", "кто тянет — без имени, вид не изучен (#1784)")
		near(d[0]["units"], EcoEel.DRAIN, 1e-6, "3,2 ед./с")
	w.run(10.0)
	eq(eels.latched, e, "висит, пока нет разряда")


func test_latched_pose_on_glass() -> void:
	var w := _world()
	var e := _eels(w).eels[0]
	e.cd = 0.0
	_ship_near(w, e)
	ok(_run_until_latched(w), "присосался")
	w.run(EcoEel.SETTLE + 0.1, 0.05)   # тело легло на стекло
	for yaw in [0.0, 1.1, -2.3]:
		w.ship.yaw = yaw
		w.step(0.05)
		var head := EcoHull.to_ship(e.segs[0], w.ship.pos, yaw)
		near(head.z, EcoEel.FRONT.z, 1e-3, "голова у стекла")
		near(head.y, EcoEel.FRONT.y, 1e-3, "на высоте полосы захвата (FRONT.y, #2210)")
		near(head.x, EcoEel.LATCH_X0, 1e-3, "у левой стойки")
		near(e.face.dot(Vector3.BACK.rotated(Vector3.UP, yaw)), 1.0, 1e-4, "пастью в стекло")
		for k in EcoEel.SEGS:
			var l := EcoHull.to_ship(e.segs[k], w.ship.pos, yaw)
			ok(absf(l.x) < 4.5 and l.y > 0.75 and l.y < 2.75, "звено %d на стекле 9 × 2 м" % k)
			ok(l.z < HullPlan.NOSE_CUT, "звено %d снаружи стекла" % k)
			ok(not EcoHull.touches(e.segs[k], w.ship.pos, yaw), "звено %d не в корпусе" % k)


func test_latched_visible_from_port() -> void:
	# #2210: пилот в кресле «у порта» (#2095) должен различать часть тела на стекле, чтобы назвать инженеру
	# причину строки «УТЕЧКА ЭНЕРГИИ»; до правки захват сидел на середине стекла — выше кадра даже при полном
	# подъёме взгляда. Звено видно, если оно не выше верха кадра (SEAT_PORT_PITCH_UP + ½·FOV) и луч от глаза
	# идёт над пультом (MOD-004 вплотную к носовой стене) или мимо него вбок.
	var w := _world()
	var e := _eels(w).eels[0]
	e.cd = 0.0
	_ship_near(w, e)
	ok(_run_until_latched(w), "присосался")
	w.run(EcoEel.SETTLE + 0.1, 0.05)   # тело легло на стекло
	var eye := Vector3(0, Deck.SEAT_EYE, Deck.SEAT_PORT_Z)
	var top: float = Deck.SEAT_PORT_PITCH_UP + deg_to_rad(Deck.FOV) / 2.0   # верх кадра при полном подъёме (+1°)
	var side: float = atan(tan(deg_to_rad(Deck.FOV) / 2.0) * 20.0 / 9.0)   # бок кадра при 20:9 (кадры приёмки)
	var cons_top: float = BridgeProps.CONSOLE_H * BridgeProps.CONSOLE_SY
	var cons_z: float = Deck.NOSE_INNER   # дальняя кромка пульта (у стекла): дальше луч уже за стеклом
	var worst := EcoEel.SEGS
	for phase in 8:   # период волны тела ≈ 2,9 с: 8 × 0,35 с покрывают его
		w.run(0.35, 0.05)
		var seen := 0
		for k in EcoEel.SEGS:
			var d := EcoHull.to_ship(e.segs[k], w.ship.pos, w.ship.yaw) - eye
			if atan2(d.y, Vector2(d.x, d.z).length()) > top:
				continue   # выше верха кадра
			if absf(atan2(d.x, -d.z)) > side:
				continue   # за боком кадра
			var t := (cons_z - eye.z) / d.z
			if absf(d.x * t) > 1.3 or eye.y + d.y * t > cons_top:   # мимо пульта вбок или над ним
				seen += 1
		worst = mini(worst, seen)
	ok(worst >= 3, "из кресла «у порта» видно звеньев тела и в худшей фазе волны: %d из %d (обычно 4–5)" % [
		worst, EcoEel.SEGS])
	# Снаружи критерий ГД тоже держится: кольцо присоски (радиус кромки по GLB × расплюска RING_FLAT × такт
	# RING_PULSE) целиком на стекле 0,8…2,7 м (BridgePlan).
	var rim := 0.0
	for s in 2:
		for v: Vector3 in EcoEelModel.verts[s]:
			if v.z > -EcoEelModel.SUCK_Z:
				rim = maxf(rim, Vector2(v.x, v.y).length())
	var ring: float = rim * EelView.RING_FLAT.y * (1.0 + EelView.RING_PULSE)
	ok(EcoEel.FRONT.y - ring >= BridgePlan.WINDOW_BOTTOM,
		"низ кольца присоски %.2f м — на стекле (от %.1f м)" % [EcoEel.FRONT.y - ring, BridgePlan.WINDOW_BOTTOM])
	ok(EcoEel.FRONT.y + ring <= BridgePlan.WINDOW_TOP,
		"верх кольца присоски %.2f м — на стекле (до %.1f м)" % [EcoEel.FRONT.y + ring, BridgePlan.WINDOW_TOP])


func test_zap_shakes_off() -> void:
	var w := _world()
	var eels := _eels(w)
	var e := eels.eels[0]
	e.cd = 0.0
	_ship_near(w, e)
	ok(_run_until_latched(w), "присосался")
	w.take_link()
	w.ship.zap = true
	w.ship.zap_radius = 5.0
	w.step(0.05)
	w.ship.zap = false
	ok(eels.latched == null, "разряд сбросил")
	eq(e.mode, EcoEel.Mode.FLEE, "бежит в логово")
	eq(_notes(w, "zap").size(), 1, "наблюдение «zap»")
	ok(_notes(w, "zap")[0].text().begins_with("Разряд сбросил"), _notes(w, "zap")[0].text())
	eq(_drains(w.take_link()).size(), 0, "заряд больше не тянет")
	w.run(30.0)
	eq(e.mode, EcoEel.Mode.HIDE, "вернулся в логово")
	ok(eels.latched == null, "40 с не выходит, хоть корабль рядом")


func test_zap_without_eel_is_quiet() -> void:
	var w := _world()
	w.ship.zap = true
	w.step(0.05)
	eq(_notes(w, "zap").size(), 0, "сбрасывать некого — молчит")


func test_ship_far_no_latch() -> void:
	var w := _world()
	var e := _eels(w).eels[0]
	e.cd = 0.0
	w.ship.yaw = PI
	w.ship.pos = e.lair + Vector3(0, 0, -40) - EcoEel.FRONT.rotated(Vector3.UP, PI)
	w.run(60.0, 0.1)
	eq(e.mode, EcoEel.Mode.HIDE, "нос дальше 28 м — не выходит")


func test_gives_up_when_ship_leaves() -> void:
	var w := _world()
	var e := _eels(w).eels[0]
	e.mode = EcoEel.Mode.TO_SHIP
	e.timer = EcoEel.TO_SHIP_TIME
	w.ship.pos = FAR
	w.run(6.5, 0.1)
	ok(e.mode == EcoEel.Mode.RETURN or e.mode == EcoEel.Mode.HIDE, "за 6 с не догнал — назад")
	ok(_eels(w).latched == null, "не присосался")


func test_goes_around_hull_from_behind() -> void:
	# Логово за кормой: путь к носу — сбоку корпуса, ни голова, ни звенья не проходят сквозь него.
	var w := _world()
	var e := _eels(w).eels[0]
	w.ship.yaw = 0.0
	w.ship.pos = e.lair - Vector3(0, HullPlan.CENTER_Y, 36)
	e.mode = EcoEel.Mode.TO_SHIP
	e.timer = 30.0
	var inside := 0
	var t := 0.0
	while t < 20.0 and not e.latched():
		w.step(0.05)
		t += 0.05
		for k in EcoEel.SEGS:
			if EcoHull.touches(e.segs[k], w.ship.pos, w.ship.yaw):
				inside += 1
	ok(e.latched(), "добрался до носа за %.1f с" % t)
	eq(inside, 0, "тело не проходило сквозь корпус")


func test_detour_beside_hull() -> void:
	var ship := Vector3(10, -20, 30)
	var behind := ship + Vector3(1, 1.6, 45)
	var nose := ship + EcoEel.FRONT
	var p := EcoHull.detour(behind, nose, ship, 0.0, 0.3)
	eq(p, nose, "дальше 40 м — прямо к цели")
	behind = ship + Vector3(1, 1.6, 32)
	p = EcoHull.detour(behind, nose, ship, 0.0, 0.3)
	ok(p != nose, "путь сквозь корпус — обход")
	near(p.x - ship.x, EcoHull.DETOUR_SIDE + 0.3, 1e-4, "сбоку по правому борту")
	near(p.z - ship.z, 26.0, 1e-4, "на 6 м вперёд")
	var front_side := ship + Vector3(0, 1.75, -20)
	eq(EcoHull.detour(front_side, nose, ship, 0.0, 0.3), nose, "спереди путь чистый")


func test_targets_for_sonar_and_scanner() -> void:
	var w := EcoWorld.new()
	w.ground = Seabed.height
	w.add(EcoEel.new())
	var t := w.scan_targets()
	eq(t.size(), EcoEel.LAIRS.size(), "стеклоуст виден в логове")
	ok(t[0]["sonar"] and not t[0]["hidden"], "видны сонару и сканеру и в логове")
	eq(t[0]["r"], 1.3, "размер цели 1,3 м")


func test_same_seed_same_story() -> void:
	var runs: Array = []
	for n in 2:
		var w := EcoWorld.new()
		w.ground = Seabed.height
		var moss := w.add(EcoMoss.new()) as EcoMoss
		var g := w.add(EcoGrazer.new(moss)) as EcoGrazer
		var f := w.add(EcoFish.new()) as EcoFish
		var eels := w.add(EcoEel.new(g, f)) as EcoEel
		w.ship.yaw = PI
		w.ship.pos = eels.eels[0].lair + Vector3(0, 5, -12) - EcoEel.FRONT.rotated(Vector3.UP, PI)
		# Стеклоуст выходит из логова к ~18 с и к ~19 с присасывается (TO_SHIP → LATCHED): 22 с хватает всей истории,
		# прежние 40 с — ещё 21 с на присоске без нового (#1350, CI 3,1 с).
		w.run(22.0, 0.1)
		eq(eels.eels[0].mode, EcoEel.Mode.LATCHED, "история случилась: стеклоуст вышел и присосался")
		var s := []
		for e in eels.eels:
			s.append([e.mode, e.agent.p])
		for a in w.agents:
			s.append(a.p)
		runs.append(s)
	eq(runs[0], runs[1], "мир повторяется — стеклоуст, рыбы и скребуны")


# ---------- Сцена ----------

## Сцена: камни логов, муть и пятна глаз — MultiMesh; тело — модель MOD-025 по MeshInstance3D на стеклоуста
## (#2107): голова на точке мира, на стекле присоска расплющена и пасть прижата к стеклу снаружи.
func test_view_scene_nodes() -> void:
	var w := _world()
	var eels := _eels(w)
	var view := EelView.new(eels)
	tree.root.add_child(view)
	var mm := 0
	for c in view.get_children():
		if c is MultiMeshInstance3D:
			mm += 1
			eq((c as MultiMeshInstance3D).layers, OceanView.LAYER_WORLD, "%s — на слое отмели" % c.name)
	eq(mm, 3, "камни, муть и глаза вдали (#849, #970)")
	eq(view.bodies.size(), eels.eels.size(), "по телу-модели на стеклоуста")
	eq(view.bodies[0].mesh.get_surface_count(), 2, "ткани и оболочка")
	eq(view.bodies[0].layers, OceanView.LAYER_WORLD, "тело — на слое отмели")
	view.sync(w.time)
	ok(not view.glints.visible, "без корабля глаз вдали не рисуется — лишнего вызова нет")
	eq(view.rocks.multimesh.instance_count, 5, "пять камней логова")
	var e := eels.eels[0]
	near(view.bodies[0].transform.origin.distance_to(e.segs[0]), 0.0, 1e-4, "голова на месте")
	eq(view.flat_of(0), Vector2.ONE, "в логове присоска круглая")
	e.cd = 0.0
	_ship_near(w, e)
	ok(_run_until_latched(w), "присосался")
	w.run(EcoEel.SETTLE + 0.1, 0.05)   # тело легло на стекло
	view.sync(w.time)
	ok(view.flat_of(0).x > 1.2, "на стекле присоска расплющена")
	var rim: Vector3 = view.bodies[0].transform * EcoEelModel.deform(Vector3.ZERO, view.chains[0],
		view.flat_of(0), view.breath_of(0))
	var l := EcoHull.to_ship(rim, w.ship.pos, w.ship.yaw)
	ok(l.z < HullPlan.NOSE_CUT and l.z > HullPlan.NOSE_CUT - 0.2, "пасть прижата к стеклу снаружи")
	view.queue_free()
	await frames(1)


## «Дыхание» (Б3): в логове голова-присоска шире и выше в такт (длина та же, глаза едут с головой), на ходу
## не дышит, на стекле сосёт сильнее и кольцо присоски пульсирует; у двух стеклоустов ритм и фаза разные.
func test_view_head_breathes_in_lair() -> void:
	var lo := INF
	var hi := -INF
	for s in 80:
		var k := EelView.breath_k(0, s * 0.1, 0.0, 0.0)
		lo = minf(lo, k)
		hi = maxf(hi, k)
	ok(hi > 0.95 and lo < -0.95, "в логове дышит во весь размах")
	var hs := EelView.head_scale(1.0)
	near(hs.x, 1.0 + EcoEelModel.BREATH_W, 1e-6, "вдох — шире")
	near(hs.y, 1.0 + EcoEelModel.BREATH_H, 1e-6, "и выше")
	near(hs.z, 1.0, 1e-6, "длина та же — пасть на месте")
	for s in 40:
		near(EelView.breath_k(0, s * 0.1, 1.0, 0.0), 0.0, 1e-6, "на ходу не дышит")
		var a := absf(EelView.breath_k(0, s * 0.1, 0.0, 0.0))
		near(absf(EelView.breath_k(0, s * 0.1, 0.0, 1.0)), a * EelView.SUCK, 1e-5, "на стекле сосёт сильнее")
	near(EelView.breath_k(0, 1.3, 0.5, 0.0), EelView.breath_k(0, 1.3, 0.0, 0.0) * 0.5, 1e-5,
		"на полпути к ходу — полразмаха, без скачка")
	eq(EelView.ring_pulse(1.0, 0.0), Vector3.ONE, "вне стекла кольцо не пульсирует")
	near(EelView.ring_pulse(1.0, 1.0).x, 1.0 + EelView.RING_PULSE, 1e-6, "на стекле кольцо в такт шире")
	ok(absf(EelView.breath_k(0, 2.0, 0.0, 0.0) - EelView.breath_k(1, 2.0, 0.0, 0.0)) > 0.05, "у каждого своя фаза")
	# В сцене: доля вдоха идёт в uniform шейдера, голова модели раздувается и опадает, хвост не дышит.
	var w := _world()
	var eels := _eels(w)
	var view := EelView.new(eels)
	tree.root.add_child(view)
	var head_v := Vector3(0.2, 0.0, -0.31)   # бок головы на уровне глаз (notes MOD-025)
	var tail_v := Vector3(0.1, 0.0, -4.5)
	var widths: Array[float] = []
	for s in 41:
		var t := s * 0.1
		view.sync(t)
		near(view.breath_of(0), EelView.breath_k(0, t, view.wag_k[0], view.ring_k[0]), 1e-4,
			"uniform вдоха — по формуле")
		var d := EcoEelModel.deform(head_v, view.chains[0], view.flat_of(0), view.breath_of(0))
		var d0 := EcoEelModel.deform(head_v, view.chains[0], Vector2.ONE, 0.0)
		widths.append(Vector2(d.x, d.y).length() / maxf(1e-6, Vector2(d0.x, d0.y).length()))
		var tail := EcoEelModel.deform(tail_v, view.chains[0], view.flat_of(0), view.breath_of(0))
		var tail0 := EcoEelModel.deform(tail_v, view.chains[0], Vector2.ONE, 0.0)
		near(tail.distance_to(tail0), 0.0, 1e-4, "хвост не дышит")
	ok(widths.max() > 1.02 and widths.min() < 0.98, "голова в сцене раздувается и опадает: %.3f…%.3f" % [
		widths.min(), widths.max()])
	view.queue_free()
	await frames(1)


## Глаз вдали (#970): глаза модели (EcoEelModel.EYES) с 45 м меньше пикселя — поверх них пятно постоянного
## углового размера, только пока корабль в полосе знака (не вблизи — там глаз виден сам, не дальше GLINT_OFF).
func test_eye_glint_by_distance() -> void:
	eq(EcoEel.glint(5.0).y, 0.0, "вблизи пятна нет")
	near(EcoEel.glint(45.0).y, 1.0, 1e-6, "с 45 м (шаг 32k) — в полную силу")
	near(EcoEel.glint(45.0).x / 45.0, EcoEel.glint(30.0).x / 30.0, 1e-6, "угловой размер постоянный")
	ok(EcoEel.glint(45.0).x >= 0.5, "с 45 м радиус %.2f м — пятно в окне видно" % EcoEel.glint(45.0).x)
	ok(EcoEel.glint(EcoEel.WARN_R).y > 0.5, "у края знака (55 м) пятно ещё видно")
	eq(EcoEel.glint(EcoEel.GLINT_OFF + 1.0).y, 0.0, "далеко — гаснет")


func test_view_eye_glint() -> void:
	var w := _world()
	var eels := _eels(w)
	var view := EelView.new(eels)
	tree.root.add_child(view)
	var e := eels.eels[0]
	w.ship.pos = e.lair + Vector3(0, 6, -45)
	view.sync(w.time, w.ship)
	ok(view.glints.visible, "корабль в 45 м — пятна глаз в сцене")
	var g := EelView.transform_at(view.glint_buffer, 0, EelView.CSTRIDE)
	var head := e.segs[0]
	ok(g.origin.distance_to(head) < 1.0, "пятно у головы, %.2f м" % g.origin.distance_to(head))
	var eye := view.eye_at(e, 0)
	near(eye.distance_to(w.ship.pos) - g.origin.distance_to(w.ship.pos), EelView.GLINT_LIFT, 1e-3,
		"на GLINT_LIFT ближе к кораблю, чем глаз")
	ok(g.basis.get_scale().x > 0.9, "пятно крупное: %.2f м" % g.basis.get_scale().x)
	var red := view.glint_buffer[EelView.STRIDE]
	ok(red > 1.0, "красный с запасом на туман воды: %.1f" % red)
	ok(red > view.glint_buffer[EelView.STRIDE + 1] * 4.0, "пятно красное")
	near(view.glint_buffer[EelView.STRIDE + 3], EelView.GLINT_ALPHA, 1e-4, "непрозрачное")
	w.ship.pos = e.lair + Vector3(0, 6, -150)
	view.sync(w.time, w.ship)
	ok(not view.glints.visible, "корабль далеко — узел скрыт")
	w.ship.pos = e.lair + Vector3(0, 3, -6)
	view.sync(w.time, w.ship)
	ok(not view.glints.visible, "корабль рядом — глаз виден сам, пятна нет")
	view.queue_free()
	await frames(1)


func test_eco_view_has_eels() -> void:
	var view := EcoView.new()
	tree.root.add_child(view)
	view.ground = Seabed.height
	ok(view.eels != null and view.eels.eels.size() == 1, "стеклоуст у трещины 02↔01 в живом мире")
	ok(view.eel_view != null and view.eel_view.get_parent() == view, "и в сцене")
	view.queue_free()
	await frames(1)


## Б6: на «Экономно» тело — та же модель (5 754 треугольника одной особи в бюджете обоих уровней; прозрачная
## оболочка — одна поверхность вместо прежних 13 перекрывающихся сфер), уровень запоминается, сброс мира его
## не теряет, назад — тот же меш.
func test_view_lite_same_model() -> void:
	var view := EcoView.new()
	view.ground = Seabed.height
	tree.root.add_child(view)
	await frames(1)
	var ev := view.eel_view
	var mesh := ev.bodies[0].mesh
	var children := ev.get_child_count()
	view.set_lite(true)
	ok(ev.lite, "стеклоусты — на «Экономно»")
	eq(ev.bodies[0].mesh, mesh, "меш тот же — модель на обоих уровнях")
	eq(ev.get_child_count(), children, "вызовов столько же")
	ok(not view.lite_views().has(ev), "второго варианта меша нет — вид не в сборке заранее (#1798)")
	var ship := EcoLink.ShipState.new()
	ship.pos = view.eels.eels[0].segs[0] + Vector3(0, 3, 10)
	view.step(0.05, ship)
	near(ev.bodies[0].transform.origin.distance_to(view.eels.eels[0].segs[0]), 0.0, 1e-4,
		"голова на месте")
	view.ground = Seabed.height   # сброс мира — вид пересобирается
	ev = view.eel_view
	ok(ev.lite and ev.bodies[0].mesh == mesh, "сброс мира — снова «Экономно», модель та же")
	view.set_lite(false)
	ok(not ev.lite, "назад — «Обычно»")
	eq(ev.bodies[0].mesh, mesh, "меш всё тот же")
	view.queue_free()
	await frames(1)


## Плавность (grafika-plan-eco, Б3): виляние набирается за WAG_RISE, а не включается сразу. Раньше в первый кадр хода
## хвост (звено 13) прыгал вбок до 0,65 м.
func test_wag_ramps_in_and_out() -> void:
	var w := _world()
	var eels := _eels(w)
	var view := EelView.new(eels)
	tree.root.add_child(view)
	var e := eels.eels[0]
	var k := EcoEel.SEGS - 1
	# время, где волна на хвосте в полном размахе: sin(10t − 0,9k) = 1
	var t0 := (PI / 2.0 + 0.9 * k) / 10.0 + TAU
	e.mode = EcoEel.Mode.HIDE
	view.sync(t0)
	near(_tail_off(view, e), 0.0, 1e-4, "в логове хвост не виляет")
	e.mode = EcoEel.Mode.STRIKE
	var dt := 1.0 / 30.0
	var t := t0
	var prev := 0.0
	var worst := 0.0
	for i in 60:
		t += dt
		view.sync(t)
		var amp := EelView.wag_amp(view.wag_k[0])
		near(_tail_off(view, e), absf(sin(t * 10.0 - k * 0.9)) * EelView.WAG * k * amp, 1e-3, "хвост по доле виляния")
		worst = maxf(worst, amp - prev)
		prev = amp
		if i == 0:
			ok(_tail_off(view, e) < 0.02, "первый кадр хода — хвост почти на месте: %.3f м" % _tail_off(view, e))
	ok(worst < 0.11, "размах растёт плавно: доля %.3f за кадр" % worst)
	near(view.wag_k[0], 1.0, 1e-6, "за 2 с — полное виляние")
	e.mode = EcoEel.Mode.LATCHED
	t += dt
	view.sync(t)
	ok(view.wag_k[0] > 0.9, "лёг на стекло — виляние гаснет, а не обрывается: %.2f" % view.wag_k[0])
	for i in 16:
		t += dt
		view.sync(t)
	near(view.wag_k[0], 0.0, 1e-6, "за WAG_RISE погасло")
	view.sync(t + 5.0)
	near(view.wag_k[0], 0.0, 1e-6, "после паузы — без прыжка, на месте")
	view.sync(0.0)
	near(view.wag_k[0], 0.0, 1e-6, "время назад — сразу к цели")
	near(EelView.wag_amp(0.5), 0.5, 1e-6, "середина — половина размаха")


## Сдвиг вбок звена хвоста от его места в мире — по цепи хребта, которую вид отдал шейдеру.
func _tail_off(view: EelView, e: EcoEel.Eel) -> float:
	return view.wag_off(e, EcoEel.SEGS - 1)


func test_ring_flattens_smoothly() -> void:
	# Б3: присоска ложится на стекло и собирается за RING_RISE, а не за кадр (раньше — сразу RING_FLAT)
	var w := _world()
	var eels := _eels(w)
	var view := EelView.new(eels)
	tree.root.add_child(view)
	var e := eels.eels[0]
	e.mode = EcoEel.Mode.STRIKE
	view.sync(1.0)
	near(view.ring_k[0], 0.0, 1e-6, "на ходу присоска круглая")
	e.mode = EcoEel.Mode.LATCHED
	var dt := 1.0 / 30.0
	var t := 1.0
	var prev := _ring_width(view)
	var worst := 0.0
	for i in 30:
		t += dt
		view.sync(t)
		var wd := _ring_width(view)
		worst = maxf(worst, absf(wd - prev))
		prev = wd
		if i == 0:
			ok(view.ring_k[0] < 0.2, "первый кадр на стекле — ещё почти круглая: %.2f" % view.ring_k[0])
	near(view.ring_k[0], 1.0, 1e-6, "за RING_RISE расплющилась")
	var pulse := EelView.ring_pulse(EelView.breath_k(0, t, view.wag_k[0], view.ring_k[0]), view.ring_k[0]).x
	near(_ring_width(view), EelView.RING_FLAT.x * pulse, 1e-3, "ширина — RING_FLAT (и такт присоски)")
	e.mode = EcoEel.Mode.FLEE
	for i in 30:
		t += dt
		view.sync(t)
		var wd := _ring_width(view)
		worst = maxf(worst, absf(wd - prev))
		prev = wd
	near(view.ring_k[0], 0.0, 1e-6, "отпустил — собралась")
	# 0,35 ширины за 0,4 с мягко — не больше ≈ 0,35 · 1,5 · dt / 0,4 за кадр (раньше 0,35 за кадр)
	ok(worst < 0.35 * 1.5 * dt / EelView.RING_RISE + 1e-3, "ширина без скачка: %.3f за кадр" % worst)
	view.queue_free()


## Ширина присоски первого стеклоуста (1 — круглая) по uniform, отданному шейдеру.
func _ring_width(view: EelView) -> float:
	return view.flat_of(0).x
