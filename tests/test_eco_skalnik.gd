extends TestCase
## Скальник (initSkalnik, skUpdate в js/creatures.js): живой камень у норы кольчужника — невидим сонару и сканеру,
## в луче меняет цвет, гоняет краба с бедным панцирем, отступает от брони, разглядывает тихий тёмный корабль.

const FLAT := -40.0
const FAR := Vector3(500, -30, 500)
const SPOTS: Array[Vector3] = [Vector3(-60, FLAT, 0), Vector3(0, FLAT, 0)]


static func _flat(_x: float, _z: float) -> float:
	return FLAT


func _notes(w: EcoWorld, note: String) -> Array[EcoBus.Event]:
	var out: Array[EcoBus.Event] = []
	for ev in w.bus.pending:
		if ev.species == EcoSkalnik.ID and ev.note == note:
			out.append(ev)
	return out


## Ровное дно, корабль далеко, две рощи, кольчужник и скальник.
func _world() -> EcoWorld:
	var w := EcoWorld.new()
	w.ground = _flat
	w.ship.pos = FAR
	var k := w.add(EcoKelp.new(null, SPOTS)) as EcoKelp
	var kr := w.add(EcoKrab.new(k)) as EcoKrab
	w.add(EcoSkalnik.new(kr))
	return w


func _krab(w: EcoWorld) -> EcoKrab:
	return w.systems[1] as EcoKrab


func _sk(w: EcoWorld) -> EcoSkalnik:
	return w.systems[2] as EcoSkalnik


## Корабль стоит в dist м от дома скальника со стороны от норы, носом к дому.
func _ship_facing_home(w: EcoWorld, dist: float) -> void:
	var sk := _sk(w).octo
	var side := Vector3(sk.home.x - _krab(w).crab.den.x, 0, sk.home.z - _krab(w).crab.den.z).normalized()
	w.ship.pos = sk.home + side * dist + Vector3(0, 3, 0)
	w.ship.yaw = atan2(side.x, side.z)
	w.ship.speed = 0.0
	w.ship.light_on = false


# ---------- Место и маскировка ----------

func test_home_beside_crab_den() -> void:
	var w := _world()
	var sk := _sk(w).octo
	var cr := _krab(w).crab
	ok(sk != null)
	near(Vector2(sk.home.x - cr.den.x, sk.home.z - cr.den.z).length(), EcoSkalnik.SIDE, 1e-4, "в 7 м от норы")
	near(Vector3(sk.home.x - cr.den.x, 0, sk.home.z - cr.den.z).dot(cr.out), 0.0, 1e-4, "сбоку от выхода")
	near(sk.home.y, FLAT, 1e-5, "на дне")
	eq(sk.state, EcoSkalnik.State.ROCK)
	near(sk.camo, 1.0, 1e-6)


func test_no_crab_no_octo() -> void:
	var w := EcoWorld.new()
	var kr := w.add(EcoKrab.new(w.add(EcoKelp.new()) as EcoKelp)) as EcoKrab
	var s := w.add(EcoSkalnik.new(kr)) as EcoSkalnik
	ok(s.octo == null)
	w.run(1.0)
	var out: Array[Dictionary] = []
	s.targets(w, out)
	eq(out.size(), 0)


func test_rock_hidden_from_sonar_and_scanner() -> void:
	var w := _world()
	var sk := _sk(w).octo
	w.ship.pos = sk.home + Vector3(0, 20, 30)
	w.ship.speed = 3.0
	w.ship.sonar_ping = true
	w.ship.sonar_range = 200.0
	w.ship.scan_range = 80.0
	w.step(0.05)
	for ev in w.take_link():
		ok(ev.get("species", "") != EcoSkalnik.ID, "камень не виден: %s" % ev)
	sk.reveal = 5.0
	w.run(2.0)
	ok(sk.camo < 0.5, "кожа видна: %.2f" % sk.camo)
	w.step(0.05)
	var seen := false
	for ev in w.take_link():
		if ev.get("species", "") == EcoSkalnik.ID:
			seen = ev["sonar"] and ev["scan"]
	ok(seen, "без маскировки — и на сонаре, и в прицеле")


func test_beam_reveals_with_message_once() -> void:
	var w := _world()
	var s := _sk(w)
	var sk := s.octo
	var cr := _krab(w).crab
	# корабль над камнем со стороны от норы, прожектор включён — ищем место, где луч на камне
	var side := Vector3(sk.home.x - cr.den.x, 0, sk.home.z - cr.den.z).normalized()
	w.ship.yaw = atan2(side.x, side.z)
	w.ship.light_on = true
	w.ship.light_range = Searchlight.BASE_RANGE
	w.ship.speed = 3.0
	var found := false
	for d in range(12, 40):
		w.ship.pos = sk.home + side * d + Vector3(0, 6, 0)
		if w.in_beam(sk.pos + Vector3(0, 0.5, 0)):
			found = true
			break
	ok(found, "есть место, где луч на камне")
	w.step(0.05)
	eq(_notes(w, "mimic").size(), 1, "камень ожил")
	ok(sk.reveal > 5.0)
	eq(_notes(w, "mimic")[0].text(), "Камень в луче прожектора меняет цвет — это живое существо")
	w.scanned = func(id: String) -> bool: return id == EcoSkalnik.ID
	eq(_notes(w, "mimic")[0].text(), "Скальник в луче прожектора сбросил маскировку", "текст собирается при показе")
	w.run(1.0)
	ok(sk.camo < 0.1, "в луче — живая кожа: %.2f" % sk.camo)
	ok(not s.hidden())
	# погасить и снова включить свет до 40 с — без второго сообщения
	w.ship.light_on = false
	w.run(15.0)
	ok(sk.camo > 0.6, "без света снова камень: %.2f" % sk.camo)
	w.ship.light_on = true
	w.run(0.5)
	eq(_notes(w, "mimic").size(), 1, "сообщение не чаще 40 с")
	ok(sk.camo < 0.8, "но цвет всё равно меняет")


# ---------- Кольчужник ----------

func test_stalks_hunting_crab_and_drives_it_home() -> void:
	var w := _world()
	var kr := _krab(w)
	var sk := _sk(w).octo
	kr.crab.hunger = 1.2
	w.run(EcoSkalnik.COOLDOWN_START - 1.0)
	eq(sk.state, EcoSkalnik.State.ROCK, "первые 20 с сидит")
	var t := 0.0
	while t < 40.0 and _notes(w, "hunt").is_empty():
		w.step(0.05)
		t += 0.05
		if sk.state == EcoSkalnik.State.STALK:
			ok(kr.crab.pos.distance_to(kr.crab.den) > 0.0)
	eq(_notes(w, "hunt").size(), 1, "набросился на краба")
	eq(_notes(w, "hunt")[0].text(), "Живой камень набросился на донного краба — тот удирает в нору")
	eq(kr.crab.state, EcoKrab.State.HOME, "краб удирает")
	ok(kr.crab.scared > 5.0)
	eq(sk.state, EcoSkalnik.State.BACK)
	near(sk.cd, EcoSkalnik.COOLDOWN, 0.1)
	w.run(5.0)
	eq(kr.crab.state, EcoKrab.State.DEN, "краб в норе")
	w.run(10.0)
	eq(sk.state, EcoSkalnik.State.ROCK, "вернулся камнем")
	ok(sk.pos.is_equal_approx(sk.home))


## Подкрался, бросился на краба, вернулся домой — тело доворачивает не быстрее TURN_MAX (раньше lerp курса
## щёлкал носом на развороте после броска).
func test_turns_smoothly_through_pounce_and_back() -> void:
	var w := _world()
	var kr := _krab(w)
	var sk := _sk(w).octo
	kr.crab.hunger = 1.2
	var dt := 0.05
	var prev := sk.dir
	var worst := 0.0
	var moved := false
	var t := 0.0
	while t < 60.0:
		w.step(dt)
		t += dt
		near(sk.dir.length(), 1.0, 1e-4, "курс не нулевой")
		worst = maxf(worst, prev.angle_to(sk.dir))
		moved = moved or prev.angle_to(sk.dir) > 1e-3
		prev = sk.dir
	ok(moved, "поворачивался")
	ok(not _notes(w, "hunt").is_empty(), "бросок был")
	ok(worst <= EcoSkalnik.TURN_MAX * dt + 1e-4, "поворот за шаг %.3f ≤ %.3f" % [worst, EcoSkalnik.TURN_MAX * dt])


## Ход (Б3): скорость меняется не быстрее ACCEL (бросок к захвату — LUNGE_ACCEL), дома оседает без прыжка — через
## подстерегание краба, бросок вора к захвату, унос добычи и возвращение. Раньше 0 → 5 м/с за шаг и прыжок на дом с 0,5 м.
func test_speeds_up_and_settles_home_smoothly() -> void:
	var w := _world()
	var kr := _krab(w)
	var sk := _sk(w).octo
	kr.crab.hunger = 1.2
	var dt := 0.05
	var prev := sk.pos
	var v_prev := Vector3.ZERO
	var worst := 0.0
	var jump := 0.0
	var top := 0.0
	var t := 0.0
	var stage := 0
	while t < 120.0:
		if stage == 0 and kr.crab.scared > 0.0 and sk.state == EcoSkalnik.State.ROCK:
			stage = 1
			_claw(w, Vector3(4, 0, 0))   # вор: захват у норы
		elif stage == 1 and sk.state == EcoSkalnik.State.THIEF and t > 0.0 and sk.pos.distance_to(w.ship.claw) < EcoSkalnik.GRAB:
			stage = 2
			w.ship.claw_state = EcoLink.CLAW_BACK
		elif stage == 2 and sk.state == EcoSkalnik.State.LOOT:
			stage = 3
			w.ship.claw_state = EcoLink.CLAW_IDLE
			w.ship.claw_sample = -1
		var state := sk.state
		w.step(dt)
		t += dt
		w.take_link()
		var v := (sk.pos - prev) / dt
		jump = maxf(jump, (sk.pos - prev).length())
		prev = sk.pos
		var lim := EcoSkalnik.LUNGE_ACCEL if state == EcoSkalnik.State.THIEF or sk.state == EcoSkalnik.State.THIEF \
				else EcoSkalnik.ACCEL
		worst = maxf(worst, (v - v_prev).length() / dt / lim)
		top = maxf(top, v.length())
		v_prev = v
		if stage == 3 and sk.state == EcoSkalnik.State.ROCK and sk.vel.length() < 0.01:
			break
	eq(stage, 3, "подстерёг краба, сорвал образец и унёс")
	eq(sk.state, EcoSkalnik.State.ROCK, "дома")
	ok(worst <= 1.0 + 0.02, "ускорение не больше предела: %.2f предела" % worst)
	ok(top > 4.0, "к захвату — бросок: %.2f м/с" % top)
	ok(jump < EcoSkalnik.THIEF_SPEED * dt + 1e-3, "без прыжков: %.3f м за шаг" % jump)
	w.run(5.0)
	ok(sk.pos.distance_to(sk.home) < 0.01, "осел на место дома")


func test_backs_off_armored_crab() -> void:
	var w := _world()
	var kr := _krab(w)
	var sk := _sk(w).octo
	kr.crab.spines = EcoSkalnik.ARMOR
	kr.crab.hunger = 1.2
	sk.cd = 0.0
	var t := 0.0
	while t < 40.0 and _notes(w, "armor").is_empty():
		w.step(0.05)
		t += 0.05
	eq(_notes(w, "armor").size(), 1, "отступил от брони")
	eq(_notes(w, "hunt").size(), 0)
	near(kr.crab.scared, 0.0, 1e-6, "краба не тронул")
	ok(kr.crab.state != EcoKrab.State.HOME or kr.crab.target < 0)
	eq(sk.state, EcoSkalnik.State.BACK)


func test_scare_breaks_crack() -> void:
	var w := _world()
	var kr := _krab(w)
	kr.crab.state = EcoKrab.State.CRACK
	kr.crab.target = 0
	kr.scare(6.0)
	eq(kr.crab.state, EcoKrab.State.HOME, "бросил ежа")
	eq(kr.crab.target, -1)


# ---------- Любопытство ----------

func test_curious_swims_to_glass_of_quiet_dark_ship() -> void:
	var w := _world()
	var sk := _sk(w).octo
	_ship_facing_home(w, 20.0)
	ok(EcoEel.front(w.ship).distance_to(sk.home) < EcoSkalnik.CURIOUS_R)
	w.step(0.05)
	eq(sk.state, EcoSkalnik.State.CURIOUS)
	var t := 0.0
	while t < EcoSkalnik.CURIOUS_TIME and _notes(w, "curious").is_empty():
		w.step(0.05)
		t += 0.05
	eq(_notes(w, "curious").size(), 1, "у стекла")
	ok(sk.pos.distance_to(EcoSkalnik.glass_goal(w.ship)) < 1.0)
	ok(not EcoHull.touches(sk.pos, w.ship.pos, w.ship.yaw), "не в корпусе")
	ok(sk.camo < 0.1, "любопытный — без маскировки")
	eq(_notes(w, "curious")[0].text(), "Живой камень подплыл к самому стеклу и разглядывает корабль")
	w.run(EcoSkalnik.CURIOUS_TIME)
	ok(sk.state != EcoSkalnik.State.CURIOUS, "насмотрелся")
	w.run(20.0)
	eq(sk.state, EcoSkalnik.State.ROCK, "снова камень")
	var rock := true
	while sk.cur_cd > 0.1:
		w.step(0.05)
		rock = rock and sk.state == EcoSkalnik.State.ROCK
	ok(rock, "любопытство — не чаще 60 с")
	eq(_notes(w, "curious").size(), 1)
	w.run(0.5)
	eq(sk.state, EcoSkalnik.State.CURIOUS, "через 60 с — снова")


func test_light_spooks_curious() -> void:
	var w := _world()
	var sk := _sk(w).octo
	_ship_facing_home(w, 20.0)
	w.run(2.0)
	eq(sk.state, EcoSkalnik.State.CURIOUS)
	w.ship.light_on = true
	w.step(0.05)
	eq(sk.state, EcoSkalnik.State.BACK, "свет спугнул")
	ok(sk.reveal > 3.0)


func test_moving_or_lit_ship_not_interesting() -> void:
	var w := _world()
	var sk := _sk(w).octo
	_ship_facing_home(w, 20.0)
	w.ship.speed = 1.0
	w.run(3.0)
	eq(sk.state, EcoSkalnik.State.ROCK, "корабль на ходу")
	w.ship.speed = 0.0
	w.ship.light_on = true
	w.run(3.0)
	ok(sk.state == EcoSkalnik.State.ROCK, "свет горит")
	_ship_facing_home(w, 45.0)
	w.run(3.0)
	eq(sk.state, EcoSkalnik.State.ROCK, "далеко")


func test_reset_back_to_rock() -> void:
	var w := _world()
	var sk := _sk(w).octo
	_ship_facing_home(w, 20.0)
	w.run(5.0)
	w.reset()
	var again := _sk(w).octo
	eq(again.state, EcoSkalnik.State.ROCK)
	ok(again.pos.is_equal_approx(sk.home))
	near(again.camo, 1.0, 1e-6)


# ---------- Кража образцов ----------

## Захват лебёдки тянется к образцу sample, лежащему в off от дома; корабль над целью, на ходу 1 м/с
## (не тихий — скальнику не до любопытства); захват — в 1,5 м над целью.
func _claw(w: EcoWorld, off: Vector3, sample := 5, state := EcoLink.CLAW_REACH) -> void:
	var home := _sk(w).octo.home
	var target := home + off
	w.ship.pos = target + Vector3(0, 7, 0)
	w.ship.yaw = 0.0
	w.ship.speed = 1.0
	w.ship.light_on = false
	w.ship.claw_state = state
	w.ship.claw_sample = sample
	w.ship.claw_target = target
	w.ship.claw = target + Vector3(0, 1.5, 0)


func _link_of(events: Array[Dictionary], type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ev in events:
		if ev.get("type", "") == type:
			out.append(ev)
	return out


func test_thief_steals_on_lift_and_stashes_at_home() -> void:
	var w := _world()
	var sk := _sk(w).octo
	_claw(w, Vector3(4, 0, 0))
	w.step(0.05)
	eq(sk.state, EcoSkalnik.State.THIEF, "захват тянется у норы — бросается")
	w.run(2.0)
	eq(_link_of(w.take_link(), EcoLink.STEAL).size(), 0, "пока захват тянется — не срывает")
	ok(sk.pos.distance_to(w.ship.claw) < EcoSkalnik.GRAB, "ждёт у захвата")
	ok(sk.camo < 0.5, "сбросил маскировку")
	w.ship.claw_state = EcoLink.CLAW_BACK
	w.step(0.05)
	var steal := _link_of(w.take_link(), EcoLink.STEAL)
	eq(steal.size(), 1, "на подъёме сорвал")
	eq(steal[0].get("sample"), 5)
	eq(steal[0].get("by"), "Живой камень", "имя — как его знает экипаж")
	eq(sk.state, EcoSkalnik.State.LOOT)
	eq(sk.loot, 5)
	eq(_notes(w, "thief").size(), 0, "наблюдение ушло с take_link")
	w.ship.claw_state = EcoLink.CLAW_IDLE
	w.ship.claw_sample = -1
	var drops: Array[Dictionary] = []
	for i in 200:
		w.step(0.05)
		drops.append_array(_link_of(w.take_link(), EcoLink.DROP))
		if sk.state == EcoSkalnik.State.ROCK:
			break
	eq(sk.state, EcoSkalnik.State.ROCK, "унёс домой")
	eq(drops.size(), 1, "бросил один раз")
	eq(drops[0].get("sample"), 5)
	ok((drops[0].get("at") as Vector3).is_equal_approx(EcoSkalnik.stash_point(sk.home, 5)), "в 1,2 м от дома")
	near(EcoSkalnik.stash_point(sk.home, 5).distance_to(sk.home), EcoSkalnik.STASH, 1e-5)
	eq(sk.loot, -1)


func test_thief_observation_heard() -> void:
	var w := _world()
	_claw(w, Vector3(4, 0, 0), 2, EcoLink.CLAW_BACK)
	var notes: Array[String] = []
	for i in 60:
		w.step(0.05)
		for ev in w.take_link():
			if ev.get("type", "") == EcoLink.OBSERVE and ev.get("species", "") == EcoSkalnik.ID:
				notes.append(str(ev.get("note", "")))
		if _sk(w).octo.state == EcoSkalnik.State.LOOT:
			break
	ok("thief" in notes, "наблюдение «thief»: %s" % [notes])


func test_no_theft_far_from_home() -> void:
	var w := _world()
	var sk := _sk(w).octo
	_claw(w, Vector3(EcoSkalnik.THIEF_R + 1.0, 0, 0), 5, EcoLink.CLAW_BACK)
	w.run(3.0)
	eq(sk.state, EcoSkalnik.State.ROCK, "цель дальше 12 м — сидит")
	eq(_link_of(w.take_link(), EcoLink.STEAL).size(), 0)
	_claw(w, Vector3(4, 0, 0), -1, EcoLink.CLAW_REACH)
	w.run(1.0)
	eq(sk.state, EcoSkalnik.State.ROCK, "захват без цели — не интересен")


func test_claw_back_in_hold_calls_off_thief() -> void:
	var w := _world()
	var sk := _sk(w).octo
	_claw(w, Vector3(4, 0, 0))
	w.run(0.5)
	eq(sk.state, EcoSkalnik.State.THIEF)
	w.ship.claw_state = EcoLink.CLAW_IDLE
	w.ship.claw_sample = -1
	w.step(0.05)
	eq(sk.state, EcoSkalnik.State.BACK, "захват убран — домой")
	eq(_link_of(w.take_link(), EcoLink.STEAL).size(), 0)


func test_zap_makes_him_drop_loot() -> void:
	var w := _world()
	var sk := _sk(w).octo
	_claw(w, Vector3(4, 0, 0), 7, EcoLink.CLAW_BACK)
	for i in 60:
		w.step(0.05)
		if sk.state == EcoSkalnik.State.LOOT:
			break
	eq(sk.state, EcoSkalnik.State.LOOT)
	w.ship.claw_state = EcoLink.CLAW_IDLE
	w.ship.claw_sample = -1
	w.step(0.05)
	w.take_link()
	# разряд дальше радиуса — не слышит
	w.ship.zap = true
	w.ship.zap_radius = sk.pos.distance_to(w.ship.pos) - 0.5
	w.step(0.05)
	w.ship.zap = false
	eq(sk.state, EcoSkalnik.State.LOOT, "разряд не достал")
	eq(_link_of(w.take_link(), EcoLink.DROP).size(), 0)
	w.ship.zap = true
	w.ship.zap_radius = 20.0
	var at := sk.pos
	w.step(0.05)
	w.ship.zap = false
	eq(_notes(w, "drop").size(), 1, "наблюдение «drop»")
	var drops := _link_of(w.take_link(), EcoLink.DROP)
	eq(drops.size(), 1, "бросил образец")
	eq(drops[0].get("sample"), 7)
	ok((drops[0].get("at") as Vector3).distance_to(at) < 0.5, "там, где был")
	eq(sk.loot, -1)
	eq(sk.state, EcoSkalnik.State.BACK)
	near(sk.cd, EcoSkalnik.ZAP_CD - 0.05, 0.06, "30 с покоя")
	w.run(30.0)
	eq(_link_of(w.take_link(), EcoLink.DROP).size(), 0, "дома второй раз не бросает")


func test_zap_ignored_by_plain_rock() -> void:
	var w := _world()
	var sk := _sk(w).octo
	_ship_facing_home(w, 5.0)
	w.ship.speed = 1.0
	w.ship.zap = true
	w.step(0.05)
	eq(sk.state, EcoSkalnik.State.ROCK)
	eq(_notes(w, "drop").size(), 0)


# ---------- Сцена ----------

func test_view_two_draws_color_follows_camo() -> void:
	var w := _world()
	var s := _sk(w)
	var v := SkalnikView.new(s)
	tree.root.add_child(v)
	await frames(1)
	ok(v.visible)
	eq(v.shell.layers, OceanView.LAYER_WORLD)
	eq(v.shell.mesh.get_surface_count(), 2, "кожа и чашечки — две поверхности модели")
	eq(v.tris(), 4584, "модель MOD-030 целиком")
	eq(v.mat_skin.get_shader_parameter("camo"), 1.0, "камень")
	eq(v.mat_suckers.get_shader_parameter("camo"), 1.0, "и чашечки камнем")
	ok(v.body.global_position.is_equal_approx(s.octo.pos))
	var writes := v.arm_writes
	v.sync(1.0, FAR)
	eq(v.arm_writes, writes, "далёкий камень не шевелится")
	var reads := v.ground_reads
	v.sync(1.0, s.octo.home + Vector3(0, 0, 10))
	eq(v.arm_writes, writes + 1, "рядом — колышется")
	eq(v.ground_reads, reads, "на месте дно под щупальцами не меряется заново")
	s.octo.pos += Vector3(1, 0, 0)
	v.sync(1.5, s.octo.home + Vector3(0, 0, 10))
	eq(v.ground_reads, reads + 1, "сдвинулся — мерит")
	s.octo.pos = s.octo.home
	s.octo.camo = 0.0
	v.sync(2.0, FAR)
	eq(v.mat_skin.get_shader_parameter("camo"), 0.0, "кожа")
	eq(v.mat_suckers.get_shader_parameter("camo"), 0.0, "и чашечки сбросили маскировку")
	# щупальца на дне, не ниже: поза кончика (вес ≥ 0,9, u > 0,9) — не ниже дна + 0,05
	var floor_h := PackedFloat32Array()
	floor_h.resize(SkalnikView.ARMS)
	var tips := 0
	for i in EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SKIN].size():
		var c: Color = EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SKIN][i]
		if c.g >= 0.9 and c.r > 0.9:
			tips += 1
			var p := EcoSkalnikModel.posed(EcoSkalnikModel.SURF_SKIN, i, 2.0, 1.0, Vector2.ZERO, floor_h)
			ok(p.y >= 0.05, "кончик щупальца — не ниже дна: %.3f" % p.y)
	ok(tips > 100, "кончики размечены: %d вершин" % tips)
	ok(not v.carry.visible, "без добычи камешка нет")
	s.octo.loot = 3
	v.sync(2.5, FAR)
	ok(v.carry.visible, "несёт образец")
	ok(v.carry.global_position.is_equal_approx(s.octo.pos + Vector3(0, SkalnikView.CARRY_UP, 0)), "над мантией")
	eq(v.carry.layers, OceanView.LAYER_WORLD)
	s.octo.loot = -1
	v.sync(3.0, FAR)
	ok(not v.carry.visible)
	v.queue_free()
	await frames(1)


## «Экономно» (Б6): модель одна на оба уровня (как у кольчужника MOD-027, #2107), неподвижный камень замирает
## уже дальше FAR_LITE; EcoView.set_lite доходит до скальника и переживает сброс мира.
func test_view_lite_same_mesh_still_closer() -> void:
	var w := _world()
	var s := _sk(w)
	var v := SkalnikView.new(s)
	tree.root.add_child(v)
	await frames(1)
	var full := v.tris()
	v.set_lite(true)
	ok(v.lite, "скальник — на «Экономно»")
	eq(v.tris(), full, "треугольников столько же — модель одна на оба уровня")
	var mid := s.octo.home + Vector3(0, 0, (SkalnikView.FAR_LITE + SkalnikView.FAR) * 0.5)
	var writes := v.arm_writes
	v.sync(1.0, mid)
	eq(v.arm_writes, writes, "на «Экономно» в %.0f м камень не шевелится" % mid.distance_to(s.octo.home))
	v.sync(1.0, s.octo.home + Vector3(0, 0, 10))
	eq(v.arm_writes, writes + 1, "рядом — колышется")
	v.set_lite(false)
	v.sync(1.5, mid)
	eq(v.arm_writes, writes + 2, "на «Обычно» там же — колышется")
	v.queue_free()
	await frames(1)
	var view := EcoView.new()
	tree.root.add_child(view)
	view.ground = Seabed.height
	view.set_lite(true)
	ok(view.skalnik_view.lite, "EcoView.set_lite — до скальника")
	view.ground = Seabed.height   # сброс мира — вид пересобирается
	ok(view.skalnik_view.lite, "сброс мира — снова «Экономно»")
	view.set_lite(false)   # общие выключатели мира (EcoShaders, EcoRim…) — назад для следующих тестов
	view.queue_free()
	await frames(1)


## Грани наружу: (b − a) × (c − a) против нормали первой вершины. Добыча процедурная — строго 0; у модели
## MOD-030 нормали усреднённые (стыки щупалец с мантией) — порог ловит целиком вывернутый меш (битый импорт),
## как у кольчужника MOD-027.
func test_body_faces_outward() -> void:
	var carry := SkalnikView.build_carry()
	var arr := carry.surface_get_arrays(0)
	var raw = arr[Mesh.ARRAY_INDEX]
	eq(_inward(arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], raw if raw != null else PackedInt32Array()), 0,
			"добыча: все грани наружу")
	for s in 2:
		var bad := _inward(EcoSkalnikModel.rest[s], EcoSkalnikModel.norms[s], EcoSkalnikModel.tris[s])
		var tri_n: int = EcoSkalnikModel.tris[s].size() / 3
		ok(bad * 2 < tri_n, "граней внутрь меньше половины у поверхности %d: %d из %d" % [s, bad, tri_n])


## Сколько граней смотрит внутрь: нормаль первой вершины против вектора (b − a) × (c − a); обход — по индексам,
## если они есть (модель), иначе подряд (добыча из SurfaceTool).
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


## Модель MOD-030 (встройка #2193): две поверхности с картами (кожа — цвет, нормали, свечение; чашечки —
## один цвет #A48A7B), разметка всех восьми щупалец (вес и доля вдоль по цепочкам notes, ритм Б4 в COLOR.a),
## мантия с глазами — без веса, чашечки едут со щупальцами. Без разметки шейдер шевелил бы мантию или не
## шевелил бы щупальца.
func test_model_markup_and_maps() -> void:
	eq(EcoSkalnikModel.tris_n, 4584, "4 584 треугольника по индексам")
	ok(EcoSkalnikModel.skin != null and EcoSkalnikModel.normal_map != null and EcoSkalnikModel.glow_map != null,
			"карты цвета, нормалей и свечения на месте")
	ok(EcoSkalnikModel.sucker_color.is_equal_approx(Color("a48a7b")), "чашечки #A48A7B")
	for a in SkalnikView.ARMS:
		ok(EcoSkalnikModel.arm_verts(a) > 100, "щупальце %d размечено: %d вершин" % [a, EcoSkalnikModel.arm_verts(a)])
		var tip := 0
		for i in EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SKIN].size():
			var c: Color = EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SKIN][i]
			if int(c.b * 8.0 + 0.5) == a and c.g >= 0.5:
				if c.r > 0.9:
					tip += 1
				near(c.a, SkalnikView.arm_rate(a), 1e-6, "ритм щупальца %d в разметке" % a)
		ok(tip > 20, "у щупальца %d размечен кончик: %d вершин" % [a, tip])
	# глаз (центр из notes MOD-030) — часть мантии: вес 0, шейдер его не трогает
	var eyes := Vector3(0.169, 0.473, 0.340)
	var best := 1.0
	var nearest := -1
	for i in EcoSkalnikModel.rest[EcoSkalnikModel.SURF_SKIN].size():
		var d: float = EcoSkalnikModel.rest[EcoSkalnikModel.SURF_SKIN][i].distance_to(eyes)
		if d < best:
			best = d
			nearest = i
	ok(best < 0.02, "глаз найден в сетке: %.3f" % best)
	eq((EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SKIN][nearest] as Color).g, 0.0, "глаз — часть мантии")
	# чашечки сидят на щупальцах — размечены вместе с ними
	var suck := 0
	for i in EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SUCKERS].size():
		if (EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SUCKERS][i] as Color).g > 0.5:
			suck += 1
	ok(suck > 100, "чашечки едут со щупальцами: %d вершин" % suck)


func test_eco_view_has_skalnik() -> void:
	var view := EcoView.new()
	tree.root.add_child(view)
	view.ground = Seabed.height
	var sk := view.skalnik.octo
	ok(sk != null, "у норы кольчужника")
	ok(view.skalnik.krab == view.krab)
	near(sk.home.y, Seabed.height(sk.home.x, sk.home.z), 1e-3, "на дне")
	ok(view.skalnik_view != null and view.skalnik_view.get_parent() == view)
	var ship := EcoLink.ShipState.new()
	ship.pos = Helm.Ship.START
	view.step(0.1, ship)
	view.queue_free()
	await frames(1)


## Плавность (grafika-plan-eco, Б3): тронулся и встал, раскрылся из камня и сжался — щупальца тянутся за ARM_RISE,
## а не за кадр. Раньше кончики прыгали на 1,1 м (отставание на ходу) и на 0,7 м (поджаты у камня). Поза — по
## uniform вида (EcoSkalnikModel.posed, формулы совпадают с шейдером).
func test_view_arms_ease_between_rock_and_move() -> void:
	var w := _world()
	var s := _sk(w)
	var v := SkalnikView.new(s)
	tree.root.add_child(v)
	await frames(1)
	var near_ship := s.octo.home + Vector3(0, 0, 10)
	var dt := 1.0 / 30.0
	var t := 1.0
	v.sync(t, near_ship)
	near(v.spread_k, SkalnikView.ROCK_SPREAD, 1e-6, "камень — щупальца поджаты")
	var prev := _arm_tips(v)
	s.octo.state = EcoSkalnik.State.STALK
	s.octo.vel = Vector3(1.0, 0, 0)
	var worst := 0.0
	for i in 30:
		t += dt
		v.sync(t, near_ship)
		var now := _arm_tips(v)
		for k in now.size():
			worst = maxf(worst, now[k].distance_to(prev[k]))
		prev = now
	ok(worst < 0.15, "раскрылся и пошёл — щупальца без прыжка: %.3f м за кадр" % worst)
	near(v.trail_k, 1.0, 1e-6, "за 1 с — тянутся за телом полностью")
	near(v.spread_k, 1.0, 1e-6, "и раскрыты")
	s.octo.state = EcoSkalnik.State.ROCK
	s.octo.vel = Vector3.ZERO
	worst = 0.0
	for i in 30:
		t += dt
		v.sync(t, near_ship)
		var now := _arm_tips(v)
		for k in now.size():
			worst = maxf(worst, now[k].distance_to(prev[k]))
		prev = now
	ok(worst < 0.15, "встал камнем — щупальца без прыжка: %.3f м за кадр" % worst)
	near(v.trail_k, 0.0, 1e-6, "отставания нет")
	near(v.spread_k, SkalnikView.ROCK_SPREAD, 1e-6, "поджаты")
	near(SkalnikView.arm_step(0.0, 1.0, 5.0), 0.25 / SkalnikView.ARM_RISE, 1e-6, "после паузы — шаг не больше 0,25 с")
	v.queue_free()
	await frames(1)


## Кончики восьми щупалец в позе последнего sync (по uniform вида, оси модели, дно ровное).
func _arm_tips(v: SkalnikView) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var floor_h := PackedFloat32Array()
	floor_h.resize(SkalnikView.ARMS)
	for a in SkalnikView.ARMS:
		out.append(EcoSkalnikModel.posed(EcoSkalnikModel.SURF_SKIN, _tip_vert(a), v.pose_t,
				v.pose_spread, v.pose_trail, floor_h))
	return out


## Первая вершина кончика щупальца a (вес ≥ 0,9, u > 0,95).
func _tip_vert(a: int) -> int:
	for i in EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SKIN].size():
		var c: Color = EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SKIN][i]
		if int(c.b * 8.0 + 0.5) == a and c.g >= 0.9 and c.r > 0.95:
			return i
	return -1


## Б3: добыча не прыгает — схваченный образец плывёт от захвата к мантии за CARRY_MOVE (раньше — с захвата сразу
## на 1,2 м над скальником), у дома опускается к тайнику и к сбросу стоит там, где Samples.drop положит камешек
## (раньше пропадал на 1,2 м выше и в 1,2 м вбок).
func test_view_loot_moves_from_claw_and_lowers_to_stash() -> void:
	var w := _world()
	var s := _sk(w)
	var sk := s.octo
	var v := SkalnikView.new(s)
	tree.root.add_child(v)
	await frames(1)
	_claw(w, Vector3(4, 0, 0))
	w.run(2.0)
	w.ship.claw_state = EcoLink.CLAW_BACK
	w.step(0.05)
	eq(sk.loot, 5, "сорвал")
	v.sync(w.time, w.ship.pos, false, w.ship)
	ok(v.carry.visible)
	ok(v.carry.global_position.distance_to(w.ship.claw) < 0.3, "в миг захвата — у захвата лебёдки")
	w.ship.claw_state = EcoLink.CLAW_IDLE
	w.ship.claw_sample = -1
	var last := v.carry.global_position
	var jump := 0.0
	var moved := false
	for i in 200:
		w.step(0.05)
		w.take_link()
		v.sync(w.time, w.ship.pos, false, w.ship)
		if not v.carry.visible:
			break
		jump = maxf(jump, v.carry.global_position.distance_to(last))
		last = v.carry.global_position
		if w.time - 2.05 > SkalnikView.CARRY_MOVE and not moved and sk.pos.distance_to(sk.home) > SkalnikView.LOWER_R:
			moved = true
			ok(last.is_equal_approx(sk.pos + Vector3(0, SkalnikView.CARRY_UP, 0)), "доплыл — над мантией")
	eq(sk.state, EcoSkalnik.State.ROCK, "унёс домой")
	ok(not v.carry.visible, "сбросил — не несёт")
	ok(jump < 0.5, "за шаг добыча не прыгает (%.2f м)" % jump)
	var stash := EcoSkalnik.stash_point(sk.home, 5)
	var drop_at := Vector3(stash.x, FLAT + SkalnikView.SAMPLE_LIFT, stash.z)
	ok(last.distance_to(drop_at) < 0.15, "перед сбросом — у тайника, где ляжет камешек (%.2f м)" % last.distance_to(drop_at))
	v.queue_free()
	await frames(1)


## «Дыхание» мантии (grafika-plan-eco, Б3): тело набирает воду и выталкивает её — выше и шире на вдохе, подошва на
## дне; «камень» дышит едва заметно (ROCK_BREATH), раскрытый — во весь размах; доля по маскировке, без скачков.
func test_mantle_breathes_rock_barely() -> void:
	var top := 0.0
	var low := 2.0
	var rock_top := 0.0
	for i in 90:
		var t := i * SkalnikView.BREATH_T / 90.0
		var s := SkalnikView.breath(0.0, t)
		top = maxf(top, s.y)
		low = minf(low, s.y)
		rock_top = maxf(rock_top, SkalnikView.breath(1.0, t).y)
		near(s.x - 1.0, (s.y - 1.0) * SkalnikView.BREATH_W / SkalnikView.BREATH_H, 1e-6, "шире вместе с высотой")
	near(top, 1.0 + SkalnikView.BREATH_H, 2e-3, "вдох — выше")
	near(low, 1.0 - SkalnikView.BREATH_H, 2e-3, "выдох — ниже")
	near(rock_top - 1.0, SkalnikView.BREATH_H * SkalnikView.ROCK_BREATH, 2e-3, "камень дышит едва")
	ok(rock_top > 1.005, "но дышит — зоркий заметит")
	var w := _world()
	var sk := _sk(w)
	var v := SkalnikView.new(sk)
	tree.root.add_child(v)
	await frames(1)
	var near_ship := sk.octo.home + Vector3(0, 0, 10)
	var dt := 1.0 / 30.0
	var hs: Array[float] = []
	var worst := 0.0
	var prev := -1.0
	for i in int(SkalnikView.BREATH_T / dt):
		# раскрывается посреди вдоха — размах растёт с маскировкой, не прыжком
		sk.octo.camo = clampf(1.0 - i * dt * 0.5, 0.0, 1.0)
		v.sync(1.0 + i * dt, near_ship)
		var h: float = v.body.transform.basis.get_scale().y
		hs.append(h)
		if prev > 0.0:
			worst = maxf(worst, absf(h - prev))
		prev = h
		ok(v.body.transform.origin.is_equal_approx(sk.octo.pos), "подошва на месте")
	ok(hs.max() - hs.min() > SkalnikView.BREATH_H, "тело в сцене дышит: %.3f" % (hs.max() - hs.min()))
	ok(worst < 0.01, "без скачков за шаг: %.4f" % worst)
	v.queue_free()
	await frames(1)
