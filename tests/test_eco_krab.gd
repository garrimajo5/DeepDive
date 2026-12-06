extends TestCase
## Кольчужник (initKelp — нора, crabUpdate в js/creatures.js): нора у второй рощи ленточника, голодный краб
## раскалывает ближнего шипоежа и вплетает иглы в панцирь, у норы охраняет её от корабля и щиплет корпус.

const FLAT := -40.0
const FAR := Vector3(500, -30, 500)
const SPOTS: Array[Vector3] = [Vector3(-60, FLAT, 0), Vector3(0, FLAT, 0)]


static func _flat(_x: float, _z: float) -> float:
	return FLAT


func _notes(w: EcoWorld, species: String, note: String) -> Array[EcoBus.Event]:
	var out: Array[EcoBus.Event] = []
	for ev in w.bus.pending:
		if ev.species == species and ev.note == note:
			out.append(ev)
	return out


## Ровное дно, корабль далеко, две рощи в SPOTS и кольчужник.
func _world() -> EcoWorld:
	var w := EcoWorld.new()
	w.ground = _flat
	w.ship.pos = FAR
	var k := w.add(EcoKelp.new(null, SPOTS)) as EcoKelp
	w.add(EcoKrab.new(k))
	return w


func _kelp(w: EcoWorld) -> EcoKelp:
	return w.systems[0] as EcoKelp


func _krab(w: EcoWorld) -> EcoKrab:
	return w.systems[1] as EcoKrab


# ---------- Нора ----------

func test_den_at_second_grove_edge() -> void:
	var w := _world()
	var cr := _krab(w).crab
	ok(cr != null, "краб есть")
	var c := _kelp(w).groves[1].center
	near(Vector2(cr.den.x - c.x, cr.den.z - c.z).length(), EcoKelp.KELP_R + EcoKrab.DEN_PAD, 1e-4, "у края второй рощи")
	ok(cr.out.dot(EcoKrab.OUT.normalized()) > 0.999, "нора смотрит наружу")
	near(cr.den.y, FLAT, 1e-5, "на дне")
	ok(cr.pos == cr.den, "сидит в норе")
	eq(cr.state, EcoKrab.State.DEN)
	eq(cr.spines, EcoKrab.SPINES_START, "три иглы с начала")


func test_no_groves_no_crab() -> void:
	var w := EcoWorld.new()
	w.ground = _flat
	var k := w.add(EcoKelp.new()) as EcoKelp
	var kr := w.add(EcoKrab.new(k)) as EcoKrab
	ok(kr.crab == null, "без рощ краба нет")
	w.run(1.0)
	var out: Array[Dictionary] = []
	kr.targets(w, out)
	eq(out.size(), 0)


# ---------- Охота ----------

func test_fed_crab_stays_home() -> void:
	var w := _world()
	w.run(15.0)
	var cr := _krab(w).crab
	eq(cr.state, EcoKrab.State.DEN, "сытый сидит в норе")
	ok(cr.pos.distance_to(cr.den) < 1e-4)
	eq(_kelp(w).alive_count(), 2 * EcoKelp.URCH_N, "ежи целы")


func test_hungry_crab_cracks_nearest_urchin() -> void:
	var w := _world()
	var k := _kelp(w)
	var cr := _krab(w).crab
	cr.hunger = 1.05
	w.step(0.05)
	eq(cr.state, EcoKrab.State.HUNT, "голодный вышел на охоту")
	var prey := k.urchins[cr.target]
	for u in k.urchins:
		if u.alive and u != prey:
			ok(u.pos.distance_to(cr.den) >= prey.pos.distance_to(cr.den) - 0.05, "ближний к норе ёж")
	ok(prey.grove == 1, "ёж своей рощи")
	var t := 0.0
	while cr.state != EcoKrab.State.HOME and t < 60.0:
		w.step(0.05)
		t += 0.05
	ok(not prey.alive, "ёж расколот")
	ok(prey.respawn >= EcoKrab.RESPAWN_MIN - 1.0 and prey.respawn <= EcoKrab.RESPAWN_MAX, "появится через 80…120 с")
	eq(cr.spines, EcoKrab.SPINES_START + EcoKrab.SPINES_PER_MEAL, "две иглы в панцирь")
	near(cr.hunger, 0.0, 0.01, "сыт")
	eq(_notes(w, EcoKrab.ID, "hunt").size(), 1, "наблюдение «hunt»")
	var armor := _notes(w, EcoKrab.ID, "armor")
	eq(armor.size(), 1, "наблюдение «armor»")
	ok(armor[0].text().begins_with("Донный краб вплетает иглы морского ежа"), armor[0].text())
	w.run(15.0)
	eq(cr.state, EcoKrab.State.DEN, "вернулся в нору")
	ok(Vector2(cr.pos.x - cr.den.x, cr.pos.z - cr.den.z).length() < EcoKrab.HOME_DIST)


## Поворот по дну (EcoAgent.turn_flat): навстречу — разворот с ограниченной скоростью, а не через нулевой курс.
func test_turn_flat_reverses_without_zero() -> void:
	var f := Vector3.FORWARD
	var d := EcoAgent.turn_flat(f, Vector3.BACK, 0.05, 4.0, 2.5)
	near(d.length(), 1.0, 1e-5, "курс не обнулился")
	near(f.angle_to(d), 2.5 * 0.05, 1e-4, "навстречу — не быстрее 2,5 рад/с")
	var e := EcoAgent.turn_flat(f, Vector3.LEFT, 0.05, 4.0, 2.5)
	ok(e.x < 0.0, "влево — через лево")
	near(f.angle_to(e), 0.125, 1e-4, "доля угла 4/с меньше предела — предел")
	var small := EcoAgent.turn_flat(f, Vector3(-0.1, 0.0, -1.0), 0.05, 4.0, 2.5)
	near(f.angle_to(small), Vector3.FORWARD.angle_to(Vector3(-0.1, 0, -1)) * 0.2, 1e-4, "малый угол — доля 4/с")
	ok(EcoAgent.turn_flat(f, Vector3.ZERO, 0.05, 4.0, 2.5) == f, "нулевая цель — курс тот же")
	near(EcoAgent.turn_flat(f, Vector3(0, 5, -1), 0.05, 4.0, 2.5).y, 0.0, 1e-6, "без вертикали")


## Весь путь за ежом и домой — тело доворачивает не быстрее TURN_MAX (раньше lerp курса щёлкал носом
## на развороте от расколотого ежа к норе), в норе — снова лицом наружу.
func test_crab_turns_smoothly_and_faces_out_at_home() -> void:
	var w := _world()
	var cr := _krab(w).crab
	cr.hunger = 1.05
	var dt := 0.05
	var worst := 0.0
	var t := 0.0
	var prev := cr.dir
	var saw_home := false
	while t < 70.0:
		w.step(dt)
		t += dt
		near(cr.dir.length(), 1.0, 1e-4, "курс не нулевой")
		worst = maxf(worst, prev.angle_to(cr.dir))
		prev = cr.dir
		saw_home = saw_home or cr.state == EcoKrab.State.HOME
		if saw_home and cr.state == EcoKrab.State.DEN and t > 5.0:
			break
	ok(saw_home, "сходил за ежом и домой")
	ok(worst <= EcoKrab.TURN_MAX * dt + 1e-4, "поворот за шаг %.3f ≤ %.3f" % [worst, EcoKrab.TURN_MAX * dt])
	w.run(3.0)
	ok(cr.dir.dot(cr.out) > 0.99, "в норе лицом наружу")


## Ход по дну (Б3): скорость меняется не быстрее ACCEL (напуганный — RUN_ACCEL) — трогается из норы, встаёт у ежа
## и в норе, разворачивается от ежа бегом без рывка; раньше 0 → 0,9 м/с за шаг, а при испуге — 0,9 туда → 2 обратно.
func test_crab_speeds_up_and_stops_smoothly() -> void:
	var w := _world()
	var kr := _krab(w)
	var cr := kr.crab
	cr.hunger = 1.05
	var dt := 0.05
	var prev := cr.pos
	var v_prev := Vector3.ZERO
	var worst := 0.0
	var top := 0.0
	var scared := false
	var saw_crack := false
	var crack_v := INF
	var t := 0.0
	while t < 80.0:
		if not scared and cr.state == EcoKrab.State.HUNT and t > 4.0:
			kr.scare(6.0)   # разворот посреди охоты
			scared = true
		w.step(dt)
		t += dt
		var v := Vector3(cr.pos.x - prev.x, 0.0, cr.pos.z - prev.z) / dt
		prev = cr.pos
		var lim := EcoKrab.RUN_ACCEL if cr.scared > 0.0 else EcoKrab.ACCEL
		worst = maxf(worst, (v - v_prev).length() / dt / lim)
		top = maxf(top, v.length())
		v_prev = v
		if cr.state == EcoKrab.State.CRACK and not saw_crack:
			saw_crack = true
			crack_v = v.length()
		if saw_crack and cr.state == EcoKrab.State.DEN:
			break
	ok(scared, "испуг посреди охоты")
	ok(saw_crack, "после испуга вышел снова и расколол ежа")
	eq(cr.state, EcoKrab.State.DEN, "вернулся в нору")
	ok(worst <= 1.0 + 1e-3, "ускорение не больше предела: %.2f предела" % worst)
	ok(top > EcoKrab.SCARED_SPEED * 0.95, "бегом — почти 2 м/с: %.2f" % top)
	ok(crack_v < 0.3, "к ежу подходит медленно: %.2f м/с" % crack_v)
	w.run(1.0)
	near(cr.vel.length(), 0.0, 1e-4, "в норе стоит")
	ok(not cr.moving, "не идёт")


func test_want_speed_brakes_to_creep() -> void:
	near(EcoKrab.want_speed(0.9, 10.0), 0.9, 1e-6, "далеко — полный ход")
	near(EcoKrab.want_speed(0.9, 0.12), sqrt(2.0 * EcoKrab.BRAKE * 0.12), 1e-6, "близко — тормозит")
	near(EcoKrab.want_speed(0.9, 0.0), EcoKrab.CREEP, 1e-6, "на месте — доползает")
	near(EcoKrab.want_speed(0.9, -1.0), EcoKrab.CREEP, 1e-6, "перешёл — тоже")


func test_crack_takes_three_seconds() -> void:
	var w := _world()
	var k := _kelp(w)
	var cr := _krab(w).crab
	var u := k.urchins[EcoKelp.URCH_N]
	cr.pos = u.pos
	cr.target = u.index
	cr.state = EcoKrab.State.HUNT
	cr.timer = 60.0
	w.step(0.02)
	eq(cr.state, EcoKrab.State.CRACK)
	w.run(2.5)
	ok(u.alive, "ещё раскалывает")
	ok(cr.raise > 0.2, "клешни работают")
	w.run(0.6)
	ok(not u.alive, "расколол за 3 с")


func test_spines_capped() -> void:
	var w := _world()
	var k := _kelp(w)
	var cr := _krab(w).crab
	cr.spines = EcoKrab.SPINE_MAX - 1
	var u := k.urchins[EcoKelp.URCH_N + 1]
	cr.pos = u.pos
	cr.target = u.index
	cr.state = EcoKrab.State.CRACK
	cr.timer = 0.01
	w.step(0.05)
	eq(cr.spines, EcoKrab.SPINE_MAX, "не больше 10 игл")


func test_urchins_beyond_reach_ignored() -> void:
	var w := _world()
	var k := _kelp(w)
	var cr := _krab(w).crab
	for u in k.urchins:
		if u.pos.distance_to(cr.den) < EcoKrab.HUNT_R:
			k.kill(u, 1000.0)
	cr.hunger = 1.2
	w.step(0.05)
	eq(cr.state, EcoKrab.State.DEN, "дальних ежей не ищет")


func test_crab_keeps_its_grove_dense() -> void:
	# за 10 минут голодный краб съедает ежей у норы — без них ленты рощи объедают меньше
	var a := _world()
	var b := EcoWorld.new()
	b.ground = _flat
	b.ship.pos = FAR
	b.add(EcoKelp.new(null, SPOTS))
	a.run(600.0)
	b.run(600.0)
	ok(_kelp(a).alive_count() < _kelp(b).alive_count(), "краб раскалывал ежей")
	ok(_kelp(a).groves[1].cover > _kelp(b).groves[1].cover, "роща у норы гуще: %.2f > %.2f" % [_kelp(a).groves[1].cover, _kelp(b).groves[1].cover])


# ---------- Охрана норы ----------

func test_guard_and_pinch_ship_near_den() -> void:
	var w := _world()
	var cr := _krab(w).crab
	w.ship.pos = cr.den + Vector3(0, 4, 0)
	w.step(0.05)
	eq(cr.state, EcoKrab.State.GUARD, "охраняет нору")
	eq(_notes(w, EcoKrab.ID, "guard").size(), 2, "поднял клешни и зажал корпус")
	var link := w.take_link()
	var hits := 0
	for e in link:
		if e["type"] == EcoLink.HIT:
			hits += 1
			near(float(e["damage"]), EcoKrab.PINCH_DAMAGE, 1e-6)
			eq(e["by"], "Донный краб")
	eq(hits, 1, "щипок")
	w.run(8.5)
	var later := 0
	for e in w.take_link():
		if e["type"] == EcoLink.HIT:
			later += 1
	eq(later, 1, "щипок раз в 8 с")
	near(cr.raise, 1.0, 0.01, "клешни подняты")
	ok(cr.dir.dot(Vector3(w.ship.pos.x - cr.pos.x, 0, w.ship.pos.z - cr.pos.z).normalized()) > 0.9 \
		or Vector2(w.ship.pos.x - cr.pos.x, w.ship.pos.z - cr.pos.z).length() < 0.2, "смотрит на корабль")


func test_guard_without_pinch_between_7_and_12_m() -> void:
	var w := _world()
	var cr := _krab(w).crab
	w.ship.pos = cr.den + Vector3(10, 0, 0)
	w.run(5.0)
	eq(cr.state, EcoKrab.State.GUARD)
	eq(w.hits, 0, "дальше 7 м не щиплет")
	w.ship.pos = cr.den + Vector3(13, 0, 0)
	w.run(1.0)
	eq(cr.state, EcoKrab.State.GUARD, "до 14 м ещё охраняет")
	w.ship.pos = FAR
	w.step(0.05)
	eq(cr.state, EcoKrab.State.HOME, "корабль ушёл — домой")
	w.run(2.0)
	eq(cr.state, EcoKrab.State.DEN)


func test_ship_breaks_hunt_but_not_crack() -> void:
	var w := _world()
	var k := _kelp(w)
	var cr := _krab(w).crab
	cr.hunger = 1.2
	w.step(0.05)
	eq(cr.state, EcoKrab.State.HUNT)
	w.ship.pos = cr.den + Vector3(0, 5, 0)
	w.step(0.05)
	eq(cr.state, EcoKrab.State.GUARD, "охота брошена")
	eq(cr.target, -1)
	w.ship.pos = FAR
	var u := k.urchins[EcoKelp.URCH_N + 2]
	cr.pos = u.pos
	cr.target = u.index
	cr.state = EcoKrab.State.CRACK
	cr.timer = 1.0
	w.ship.pos = cr.den + Vector3(0, 5, 0)
	w.step(0.05)
	eq(cr.state, EcoKrab.State.CRACK, "раскалывает и при корабле")


# ---------- Испуг (скальник) ----------

func test_scared_crab_runs_home_and_skips_hunt() -> void:
	var w := _world()
	var kr := _krab(w)
	var cr := kr.crab
	cr.hunger = 1.2
	w.step(0.05)
	eq(cr.state, EcoKrab.State.HUNT)
	w.run(3.0)
	var away := Vector2(cr.pos.x - cr.den.x, cr.pos.z - cr.den.z).length()
	kr.scare(10.0)
	eq(cr.state, EcoKrab.State.HOME, "бросил охоту")
	w.run(1.0)   # разворот через остановку (RUN_ACCEL), потом бегом
	var now := Vector2(cr.pos.x - cr.den.x, cr.pos.z - cr.den.z).length()
	ok(now < away - 0.8 or now < EcoKrab.HOME_DIST, "удирает бегом: %.2f → %.2f" % [away, now])
	w.run(5.0)
	eq(cr.state, EcoKrab.State.DEN)
	w.run(1.0)
	eq(cr.state, EcoKrab.State.DEN, "напуганный не выходит")
	w.run(5.0)
	eq(cr.state, EcoKrab.State.HUNT, "испуг прошёл — снова охота")


# ---------- Сонар, сканер, детерминизм ----------

func test_target_for_sonar_and_scanner() -> void:
	var w := _world()
	var out: Array[Dictionary] = []
	_krab(w).targets(w, out)
	eq(out.size(), 1)
	eq(out[0]["species"], EcoKrab.ID)
	near(float(out[0]["r"]), 0.9, 1e-6)
	ok(out[0]["sonar"] and not out[0]["hidden"])


func test_same_seed_same_story() -> void:
	var a := _world()
	var b := _world()
	_krab(a).crab.hunger = 1.2
	_krab(b).crab.hunger = 1.2
	a.run(40.0)
	b.run(40.0)
	ok(_krab(a).crab.pos.is_equal_approx(_krab(b).crab.pos), "один и тот же путь")
	for i in _kelp(a).urchins.size():
		near(_kelp(a).urchins[i].respawn, _kelp(b).urchins[i].respawn, 1e-5)


func test_reset_returns_crab_home() -> void:
	var w := _world()
	var cr := _krab(w).crab
	cr.hunger = 1.2
	w.run(20.0)
	w.reset()
	cr = _krab(w).crab
	eq(cr.state, EcoKrab.State.DEN)
	eq(cr.spines, EcoKrab.SPINES_START)
	ok(cr.pos == cr.den)


# ---------- Сцена ----------

func test_view_four_draws_spines_follow_meals() -> void:
	var w := _world()
	var kr := _krab(w)
	var v := KrabView.new(kr)
	tree.root.add_child(v)
	await frames(1)
	ok(v.visible)
	eq(v.den.layers, OceanView.LAYER_WORLD)
	eq(v.shell.layers, OceanView.LAYER_WORLD)
	eq(v.spine_nodes.size(), EcoKrab.SPINE_MAX, "десять игл-узлов модели")
	eq(v.spine_nodes[0].layers, OceanView.LAYER_WORLD)
	eq(v.shown_spines, EcoKrab.SPINES_START, "три иглы")
	ok(not v.spine_nodes[EcoKrab.SPINES_START].visible, "лишние скрыты")
	ok(v.body.global_position.is_equal_approx(kr.crab.pos), "тело на месте краба")
	var sc0 := v.spine_nodes[0].scale
	v.sync(1.0)
	eq(v.spine_nodes[0].scale, sc0, "без перемен иглы не трогаются")
	kr.crab.spines = 7
	kr.dirty = true
	kr.crab.raise = 1.0
	v.sync(2.0)
	eq(v.shown_spines, 7)
	ok(v.spine_nodes[6].visible and v.spine_nodes[6].scale.x > 0.5, "новая игла видна")
	near(v.claws_l.rotation.x, -0.9, 1e-5, "клешня Л поднята")
	near(v.claws_r.rotation.x, -0.9, 1e-5, "клешня П поднята")
	v.queue_free()
	await frames(1)


## Вплетённая игла вырастает из панциря за SPINE_RISE, а не появляется за кадр (раньше кончик прыгал на 0,3 м).
func test_view_new_spine_grows_smoothly() -> void:
	var w := _world()
	var kr := _krab(w)
	var v := KrabView.new(kr)
	tree.root.add_child(v)
	await frames(1)
	var n := EcoKrab.SPINES_START
	var tip := Vector3(0, (EcoKrabModel.spine_meshes[n] as ArrayMesh).get_aabb().end.y, 0)
	kr.crab.spines = n + EcoKrab.SPINES_PER_MEAL
	kr.dirty = true
	var dt := 1.0 / 30.0
	var t := 0.0
	var last: Vector3 = v.spine_nodes[n].position + v.spine_nodes[n].scale * tip
	var worst := 0.0
	for i in int(KrabView.SPINE_RISE / dt) + 3:
		t += dt
		v.sync(t)
		var p: Vector3 = v.spine_nodes[n].position + v.spine_nodes[n].scale * tip
		worst = maxf(worst, p.distance_to(last))
		last = p
	ok(worst < 0.03, "кончик новой иглы за шаг %.3f м < 0,03" % worst)
	near(v.spine_k[n], 1.0, 1e-6, "выросла во всю длину")
	ok(last.is_equal_approx(v.spine_nodes[n].position + tip), "кончик на месте целой иглы")
	var sc := v.spine_nodes[n].scale
	v.sync(t + 1.0)
	eq(v.spine_nodes[n].scale, sc, "выросла — больше не меняется")
	kr.crab.spines = n
	v.sync(t + 0.5)
	v.sync(t + 0.1)
	eq(v.spine_k[n], 0.0, "время назад — сразу к цели")
	v.queue_free()
	await frames(1)


func test_hop_follows_speed() -> void:
	var t := PI / 2.0 / KrabView.HOP_RATE   # |sin| = 1
	near(KrabView.hop(t, 0.0), 0.0, 1e-9, "стоит — не подпрыгивает")
	ok(KrabView.hop(t, EcoKrab.CREEP) < 0.002, "ползком 5 см/с — подскок меньше 2 мм: %.4f" % KrabView.hop(t, EcoKrab.CREEP))
	near(KrabView.hop(t, KrabView.HOP_FULL), KrabView.HOP, 1e-6, "на ходу к норе — во весь размах")
	near(KrabView.hop(t, EcoKrab.SCARED_SPEED), KrabView.HOP, 1e-6, "бегом — не выше")


## Краб подходит ползком и встаёт: тело не опускается скачком (раньше на 5 см/с — полный подскок 3 см и сброс за кадр).
func test_view_hop_settles_without_jump() -> void:
	var w := _world()
	var kr := _krab(w)
	var cr := kr.crab
	var v := KrabView.new(kr)
	tree.root.add_child(v)
	await frames(1)
	var dt := 1.0 / 30.0
	var t := 0.0
	var speed := KrabView.HOP_FULL
	var last := INF
	var worst := 0.0
	var top := 0.0
	var stop := PI / 2.0 / KrabView.HOP_RATE + PI / KrabView.HOP_RATE * 12.0   # встаёт на гребне подскока
	while t < stop + 1.0:
		if t < 1.0:
			speed = KrabView.HOP_FULL
		elif t < stop:
			speed = move_toward(speed, EcoKrab.CREEP, EcoKrab.BRAKE * dt)
		else:
			speed = 0.0
		cr.vel = Vector3(speed, 0, 0)
		cr.moving = cr.vel.length_squared() > 1e-4
		v.sync(t)
		var y := v.body.position.y - cr.pos.y
		if last != INF:
			worst = maxf(worst, absf(y - last))
		top = maxf(top, y)
		last = y
		t += dt
	ok(top > KrabView.HOP * 0.9, "на ходу подпрыгивает: %.3f м" % top)
	ok(worst < 0.009, "за кадр тело сдвигается не больше 9 мм: %.4f" % worst)
	near(last, 0.0, 1e-9, "встал — на дне")
	v.queue_free()
	await frames(1)


func test_view_without_crab_hidden() -> void:
	var w := EcoWorld.new()
	var kr := w.add(EcoKrab.new(w.add(EcoKelp.new()) as EcoKelp)) as EcoKrab
	var v := KrabView.new(kr)
	tree.root.add_child(v)
	await frames(1)
	ok(not v.visible)
	v.sync(1.0)
	v.queue_free()
	await frames(1)


func test_meshes_face_outward() -> void:
	# обход по часовой снаружи: (b − a) × (c − a) смотрит внутрь, нормаль грани — наружу.
	# Нора процедурная — строго 0. У мешей модели MOD-027 нормали вершин усреднённые (кромки и стыки ног,
	# ~6,5 % граней тела расходятся с геометрией грани): порог ловит целиком вывернутый меш (битый импорт).
	var den := KrabView.build_den()
	var arr := den.surface_get_arrays(0)
	var raw = arr[Mesh.ARRAY_INDEX]
	eq(_inward(arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], raw if raw != null else PackedInt32Array()), 0,
			"нора: все грани наружу")
	var meshes: Array[ArrayMesh] = [EcoKrabModel.claw_mesh["Claw_L"], EcoKrabModel.claw_mesh["Claw_R"]]
	for k in EcoKrab.SPINE_MAX:
		meshes.append(EcoKrabModel.spine_meshes[k])
	for m in meshes:
		var arr2 := m.surface_get_arrays(0)
		var bad := _inward(arr2[Mesh.ARRAY_VERTEX], arr2[Mesh.ARRAY_NORMAL], arr2[Mesh.ARRAY_INDEX])
		var tris: int = (arr2[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		ok(bad * 2 < tris, "граней внутрь меньше половины: %d из %d" % [bad, tris])
	# тело модели — по массивам EcoKrabModel (поверхности: хитин, воротник)
	for s in 2:
		var bad := _inward(EcoKrabModel.rest[s], EcoKrabModel.norms[s], EcoKrabModel.tris[s])
		var tris: int = EcoKrabModel.tris[s].size() / 3
		ok(bad * 2 < tris, "тело: граней внутрь меньше половины у поверхности %d: %d из %d" % [s, bad, tris])


## Сколько граней смотрит внутрь: нормаль первой вершины против вектора (b − a) × (c − a); обход — по индексам,
## если они есть (меши модели), иначе подряд (нора из SurfaceTool).
static func _inward(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> int:
	var bad := 0
	var count := idx.size() if idx.size() > 0 else v.size()
	for i in range(0, count, 3):
		var a := idx[i] if idx.size() > 0 else i
		var b := idx[i + 1] if idx.size() > 0 else i + 1
		var c := idx[i + 2] if idx.size() > 0 else i + 2
		if (v[b] - v[a]).cross(v[c] - v[a]).dot(n[a]) > 0.0:
			bad += 1
	return bad


func test_eco_view_has_krab() -> void:
	var view := EcoView.new()
	tree.root.add_child(view)
	view.ground = Seabed.height
	var cr := view.krab.crab
	ok(cr != null, "краб у второй рощи")
	ok(view.krab.kelp == view.kelp)
	var c := view.kelp.groves[1].center
	near(Vector2(cr.den.x - c.x, cr.den.z - c.z).length(), EcoKelp.KELP_R + EcoKrab.DEN_PAD, 1e-3)
	near(cr.den.y, Seabed.height(cr.den.x, cr.den.z), 1e-3, "нора на дне")
	ok(view.krab_view != null and view.krab_view.get_parent() == view)
	var ship := EcoLink.ShipState.new()
	ship.pos = Helm.Ship.START
	view.step(0.1, ship)
	view.queue_free()
	await frames(1)


# ---------- «Экономно» (Б6) ----------

## «Экономно» (Б6): модель MOD-027 одна на оба уровня — 3 498 треугольников с норой и клешнями в бюджете даже
## «Экономно» (как гротовик и стеклоуст, #2107); set_lite хранит флаг (сброс мира уровень не теряет), меши,
## вызовы и материалы не меняются.
func test_view_lite_same_mesh_same_materials() -> void:
	var w := _world()
	var kr := _krab(w)
	var v := KrabView.new(kr)
	tree.root.add_child(v)
	await frames(1)
	var full := v.tris()
	eq(full, 3498, "нора + тело + клешни модели MOD-027")
	var mats := [v.den.mesh.surface_get_material(0), v.shell.mesh.surface_get_material(0),
		v.claws_l.mesh.surface_get_material(0)]
	v.set_lite(true)
	ok(v.lite, "краб — на «Экономно»")
	eq(v.tris(), full, "модель одна на оба уровня — треугольники те же")
	ok(v.den.mesh.surface_get_material(0) == mats[0], "нора та же")
	ok(v.shell.mesh.surface_get_material(0) == mats[1], "материал панциря тот же (свечение)")
	ok(v.claws_l.mesh.surface_get_material(0) == mats[2], "материал клешней тот же")
	eq(v.shell.mesh.get_surface_count(), 2, "тело — два вызова (хитин и воротник)")
	ok(v.claws_l.get_parent() == v.body and v.claws_r.get_parent() == v.body, "клешни — на теле")
	ok(v.spine_nodes[0].get_parent().get_parent() == v.body, "иглы — на теле")
	v.set_lite(false)
	eq(v.tris(), full, "назад — та же модель")
	v.queue_free()
	await frames(1)


func test_lite_kept_after_world_reset() -> void:
	var ev := EcoView.new()
	ev.ground = Seabed.height
	ev.set_lite(true)
	ok(ev.krab_view.lite, "уровень дошёл до краба")
	var t := ev.krab_view.tris()
	ev.ground = Seabed.height
	ok(ev.krab_view.lite, "после сброса мира — по-прежнему «Экономно»")
	eq(ev.krab_view.tris(), t, "и модель та же")
	ev.set_lite(false)
	ev.free()


## Б3: ноги шагают двумя тройками вразнобой, размах — по доле хода; стоит — ноги на месте.
func test_legs_step_in_tripods() -> void:
	var t := 0.3
	for i in 6:
		eq(KrabView.leg_step(i, t, 0.0), Vector2.ZERO, "стоит — нога %d на месте" % i)
	var a := KrabView.leg_step(0, t, KrabView.HOP_FULL)
	for i in [2, 4]:
		near(KrabView.leg_step(i, t, KrabView.HOP_FULL).x, a.x, 1e-6, "нога %d — в тройке с первой" % i)
	for i in [1, 3, 5]:
		near(KrabView.leg_step(i, t, KrabView.HOP_FULL).x, -a.x, 1e-6, "нога %d — в другой тройке" % i)
	ok(absf(KrabView.leg_step(0, t, EcoKrab.CREEP).x) < absf(a.x) * 0.05, "ползком — шаг мельче")
	# вперёд к носу (+Z) — с обоих бортов
	for i in [0, 3]:
		var foot := Vector3(-1.0 if i < 3 else 1.0, 0, 0)
		ok((Basis(Vector3.UP, KrabView.leg_yaw(i, 1.0)) * foot).z > 0.0, "нога %d вперёд — к носу" % i)


## Б3 (модель MOD-027, #2186): ноги шагает шейдер по разметке EcoKrabModel — меш не пересобирается, движение
## считает EcoKrabModel.posed (формулы шейдера). На ходу стопа выносится без рывков, встав — нога в покое.
func test_view_legs_walk_and_settle() -> void:
	var w := _world()
	var kr := _krab(w)
	var cr := kr.crab
	var v := KrabView.new(kr)
	tree.root.add_child(v)
	await frames(1)
	# стопа ноги 3 (передняя правого борта): самая низкая вершина с полным весом ноги
	var leg_i := -1
	for i in EcoKrabModel.rest[EcoKrabModel.SURF_BODY].size():
		if int(EcoKrabModel.legs[i].z + 0.5) == 3 and EcoKrabModel.legs[i].y > 0.9:
			if leg_i < 0 or EcoKrabModel.rest[EcoKrabModel.SURF_BODY][i].y < EcoKrabModel.rest[EcoKrabModel.SURF_BODY][leg_i].y:
				leg_i = i
	ok(leg_i >= 0, "у ноги 3 есть вершина стопы")
	var rest_p: Vector3 = EcoKrabModel.rest[EcoKrabModel.SURF_BODY][leg_i]
	var dt := 1.0 / 30.0
	var t := 0.0
	var last := Vector3.ZERO
	var worst := 0.0
	var moved := 0.0
	cr.vel = Vector3(KrabView.HOP_FULL, 0, 0)
	while t < 2.0:
		v.sync(t)
		var p := EcoKrabModel.posed(leg_i, v.pose_phase, v.pose_stride, KrabView.LEG_SWING, KrabView.LEG_LIFT)
		moved = maxf(moved, p.distance_to(rest_p))
		if t > 0.0:
			worst = maxf(worst, p.distance_to(last))
		last = p
		t += dt
	ok(moved > 0.1, "на ходу стопа выносится: %.3f м" % moved)
	ok(worst < 0.06, "за кадр стопа сдвигается не больше 6 см: %.3f" % worst)
	ok(v.shell.mesh.surface_get_material(0) != null, "материал тела на месте")
	cr.vel = Vector3.ZERO
	v.sync(t)
	var still := EcoKrabModel.posed(leg_i, v.pose_phase, v.pose_stride, KrabView.LEG_SWING, KrabView.LEG_LIFT)
	near(still.distance_to(rest_p), 0.0, 1e-5, "встал — нога в покое")
	var mesh0 := v.shell.mesh
	v.sync(t + 0.5)
	ok(v.shell.mesh == mesh0, "стоит — меш не пересобирается")
	v.queue_free()
	await frames(1)


## Дыхание панциря (Б3): высота и ширина ходят за BREATH_T, длина та же; затаился — HELD размаха.
func test_shell_breathes_held_when_scared() -> void:
	var top := 0.0
	var low := INF
	var held := 0.0
	for i in 200:
		var t := i * KrabView.BREATH_T / 200.0
		var s := KrabView.breath(1.0, t)
		top = maxf(top, s.y)
		low = minf(low, s.y)
		near(s.z, 1.0, 1e-9, "длина та же")
		near(s.x - 1.0, (s.y - 1.0) * KrabView.BREATH_W / KrabView.BREATH_H, 1e-6, "шире вместе с высотой")
		held = maxf(held, KrabView.breath(0.0, t).y)
	near(top, 1.0 + KrabView.BREATH_H, 1e-3, "вдох — выше на BREATH_H")
	near(low, 1.0 - KrabView.BREATH_H, 1e-3, "выдох — ниже")
	near(held, 1.0 + KrabView.BREATH_H * KrabView.HELD, 1e-3, "затаился — HELD размаха")
	eq(KrabView.breath(1.0, 3.0), KrabView.breath(1.0, 3.0), "по времени мира — у гостя то же")


## В сцене: панцирь дышит (масштаб узла тела поверх SCALE), напуганный затаивается плавно, без скачка размера.
func test_view_breathes_and_holds_smoothly() -> void:
	var w := _world()
	var kr := _krab(w)
	var cr := kr.crab
	var v := KrabView.new(kr)
	tree.root.add_child(v)
	await frames(1)
	var dt := 1.0 / 30.0
	var t := 0.0
	var hi := 0.0
	var lo := INF
	var worst := 0.0
	var last := -1.0
	while t < KrabView.BREATH_T:
		v.sync(t)
		var b := v.body.transform.basis
		var h := b.y.length() / KrabView.SCALE
		near(b.z.length(), KrabView.SCALE, 1e-5, "длина тела та же")
		hi = maxf(hi, h)
		lo = minf(lo, h)
		t += dt
	ok(hi - lo > KrabView.BREATH_H * 1.8, "спокойный дышит во весь размах: %.4f" % (hi - lo))
	cr.scared = 10.0
	hi = 0.0
	lo = INF
	var stop := t + KrabView.CALM_T + KrabView.BREATH_T
	while t < stop:
		v.sync(t)
		var h := v.body.transform.basis.y.length() / KrabView.SCALE
		if last >= 0.0:
			worst = maxf(worst, absf(h - last))
		last = h
		if t > stop - KrabView.BREATH_T:
			hi = maxf(hi, h)
			lo = minf(lo, h)
		t += dt
	near(v.calm, 0.0, 1e-6, "затаился")
	ok(hi - lo < KrabView.BREATH_H * 2.0 * KrabView.HELD + 1e-3, "затаился — дыхание мельче: %.4f" % (hi - lo))
	ok(worst < 0.003, "размер за кадр не прыгает: %.4f" % worst)
	v.queue_free()
	await frames(1)
