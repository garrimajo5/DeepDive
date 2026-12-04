class_name EcoRemora
extends EcoSystem
## Присоски — рыбы-прилипалы (initRemoras/remorasUpdate/remorasZap в js/creatures.js): по три катаются на спине
## каждого ледокрыла. Ледокрыл ближе 16 м к центру корабля — прилипалы по одной (не чаще раза в 1,5 с) плывут 8 м/с
## на свободное место на корпусе (10 мест снаружи обшивки) и держатся там. Каждая на корпусе тормозит корабль:
## EcoLink.DRAG, сопротивление воды +0,025 за прилипалу. Стеклоуст не садится на корпус, где есть прилипалы
## (EcoEel.remoras, E.hullRemoras). Разряд по корпусу сбрасывает всех: плывут к ближайшему ледокрылу и минуту
## не перебираются снова. Сонар их не видит, сканер — видит (r 0,4).
## Нос рыбы поворачивается плавно (turn: доля угла TURN_K/с, не быстрее TURN_MAX рад/с) — снялась со ската, доплыла
## до места, сброшена разрядом — разворачивается, а не щёлкает носом; сидящая едет с носителем (carry): поворот ската
## или корабля переносит её нос сразу, без отставания.
## Ход плавный (vel): снявшись, набирает скорость не быстрее ACCEL м/с², у места тормозит (скорость к нему — не больше
## √(2·BRAKE·d)) и встаёт, сравняв ход с носителем, а не срывается с места 8 м/с и не встаёт как вкопанная.
## Наблюдения: «ride» (ледокрыл с прилипалами ближе 40 м, раз в 2 мин), «hop» (первая на корпусе), «drag» (третья),
## «eel» (стеклоуст не сел, раз в 40 с), «zap».

const ID := "prisoska"
## Прилипал на скате; ледокрыл ближе HOP_R к центру корабля — перебираются; одна за другой не чаще HOP_CD с.
const PER_RAY := 3
const HOP_R := 16.0
const HOP_CD := 1.5
## Добавка к сопротивлению воды за каждую прилипалу на корпусе (ship.js: drag 0,45 + 0,025 · n).
const DRAG := 0.025
## Плывут до 8 м/с относительно носителя; ближе ARRIVE к месту — на месте.
const SWIM_SPEED := 8.0
const ARRIVE := 0.05
## Разгон и смена хода — не быстрее ACCEL м/с²; к месту — не быстрее √(2·BRAKE·d) (тормозит заранее, за 4 м с 8 м/с).
const ACCEL := 16.0
const BRAKE := 8.0
## Ход носителя (место на скате или корпусе) берётся по сдвигу места за шаг, не больше CARRY_MAX м/с (прыжок корабля).
const CARRY_MAX := 20.0
## Вернулась на ската или сброшена разрядом — BACK_CD с не перебирается.
const BACK_CD := 60.0
## Поворот носа: доля угла TURN_K в секунду, не быстрее TURN_MAX рад/с.
const TURN_K := 6.0
const TURN_MAX := 6.0
## Обход корпуса, пока плывёт обратно (S.pushOut(rm.p, 0,2)): выталкивает плавно, не быстрее PUSH_RATE м/с.
const SWIM_PAD := 0.2
const PUSH_RATE := 1.0
## «ride» — ледокрыл ближе RIDE_R к кораблю, не чаще RIDE_CD с; «eel» — не чаще EEL_CD с.
const RIDE_R := 40.0
const RIDE_CD := 120.0
const EEL_CD := 40.0
## Сколько на корпусе — наблюдение «drag».
const DRAG_NOTE := 3
## Размер цели сканера (r: 0,4).
const TARGET_R := 0.4
## Места на корпусе в осях корабля — те десять, что были у старой оболочки (нос у нижней кромки стекла, крыша
## рубки, борта, корма; RM_SLOTS браузера). Якоря _ANCHORS — прежние места; по ним слоты строит зонд по оболочке
## EcoHull (#2199): доля якоря по длине в рамке _ANCHOR_Z0…_ANCHOR_Z1 переносится в рамку зонда _z0…_z1, от оси
## (0, HullPlan.CENTER_Y, z) луч к якорю, бисекция по обшивке до 0,005 м и 0,08 м наружу — места читаются
## одинаково и на старой оболочке, и на MOD-028 (та же ветка HullPlan).
const _ANCHOR_Z0 := -7.2
const _ANCHOR_Z1 := 29.0
const _ANCHORS: Array[Vector3] = [Vector3(-3.3, 0.85, -7.25), Vector3(3.4, 0.85, -7.25), Vector3(-2.5, 4.66, -3),
	Vector3(2.5, 4.66, -3.6), Vector3(0, 4.69, 2), Vector3(-6.61, 1.6, -0.9), Vector3(6.89, 1.6, -3.2),
	Vector3(0, 4.69, 12), Vector3(-6.03, 0.45, 17.5), Vector3(6.03, 0.45, 16.6)]
static var _z_probed := false
static var _z0 := 0.0
static var _z1 := 0.0
## Места на обшивке в осях корабля (строятся из _ANCHORS зондом): снаружи на 0,08 м, брюхом к обшивке.
static var SLOTS: Array[Vector3] = _compute_slots()
## Места на спине ската в осях его меша (+Z — по курсу; RM_ON_RAY): ближе к хребту, чем в браузере (там на x ±0,9–1
## сидели светящиеся пятнышки спины), и на 0,1 м над горбом тела RayView.
const ON_RAY: Array[Vector3] = [Vector3(-0.4, 0.37, 0.6), Vector3(0.45, 0.43, -0.4), Vector3(0.15, 0.48, -1.6)]

enum Mode { RAY, SWIM, HULL }


## Прилипала.
class Remora:
	extends RefCounted
	var index := 0
	var mode := Mode.RAY
	## На чьей спине катается или к кому плывёт обратно.
	var ray: EcoRay.Ray
	## Место на спине (ON_RAY) и на корпусе (SLOTS; −1 — нет места).
	var spot := 0
	var slot := -1
	var p := Vector3.ZERO
	## Куда смотрит (нос рыбы).
	var dir := Vector3.BACK
	## Курс носителя (ската или корабля) на прошлом шаге — его поворот переносит нос сидящей; ZERO — не сидит.
	var carry := Vector3.ZERO
	## Пауза до следующего перехода на корпус.
	var cd := 0.0
	## Фаза взмахов хвоста.
	var ph := 0.0
	## Скорость (м/с): сидя — ход носителя, плывя — догоняет нужную не быстрее ACCEL.
	var vel := Vector3.ZERO
	## Место (anchor) на прошлом шаге пути — по нему ход носителя; goal_ok = false — с этого шага.
	var goal := Vector3.ZERO
	var goal_ok := false

	func on_ship() -> bool:
		return mode == Mode.HULL or (mode == Mode.SWIM and slot >= 0)


var remoras: Array[Remora] = []
## Сколько сейчас на корпусе (E.hullRemoras).
var on_hull := 0
## Паузы: следующий переход, наблюдение «eel», «ride».
var hop_cd := 0.0
var eel_cd := 0.0
var ride_cd := 0.0

var _rays: EcoRay


## rays — ледокрылы, на которых катаются прилипалы (без них прилипал нет).
func _init(rays: EcoRay = null) -> void:
	_rays = rays


func reset(world: EcoWorld) -> void:
	remoras.clear()
	on_hull = 0
	hop_cd = 0.0
	eel_cd = 0.0
	ride_cd = 0.0
	if _rays == null:
		return
	for ry in _rays.rays:
		for k in PER_RAY:
			var rm := Remora.new()
			rm.index = remoras.size()
			rm.ray = ry
			rm.spot = k
			rm.ph = k * 1.7 + ry.index
			rm.p = anchor(world.ship, rm)
			rm.dir = ry.dir
			remoras.append(rm)


func step(world: EcoWorld, dt: float) -> void:
	if remoras.is_empty():
		return
	var s := world.ship
	hop_cd -= dt
	eel_cd -= dt
	ride_cd -= dt
	if ride_cd <= 0.0:
		_ride_note(world)
	for rm in remoras:
		rm.cd -= dt
		match rm.mode:
			Mode.RAY:
				_sit(rm, anchor(s, rm), dt)
				_ride(rm, rm.ray.dir, dt)
				if rm.cd <= 0.0 and hop_cd <= 0.0 and rm.ray.p.distance_to(s.pos) < HOP_R:
					var free := free_slot()
					if free >= 0:
						rm.mode = Mode.SWIM
						rm.goal_ok = false
						rm.slot = free
						hop_cd = HOP_CD
			Mode.SWIM:
				_swim(world, rm, dt)
			Mode.HULL:
				_sit(rm, anchor(s, rm), dt)
				_ride(rm, s.nose(), dt)
	on_hull = 0
	for rm in remoras:
		if rm.mode == Mode.HULL:
			on_hull += 1
	if on_hull > 0:
		world.drag(Species.info(ID).name, on_hull, DRAG * on_hull)


## Плывёт к своему месту: на корпус (slot ≥ 0) или обратно на ската. Скорость vel догоняет нужную (ход носителя +
## к месту до SWIM_SPEED, у места — не больше √(2·BRAKE·d)) не быстрее ACCEL; дошла — едет с носителем.
func _swim(world: EcoWorld, rm: Remora, dt: float) -> void:
	var s := world.ship
	var a := anchor(s, rm)
	var carry := Vector3.ZERO
	if rm.goal_ok and dt > 0.0:
		carry = ((a - rm.goal) / dt).limit_length(CARRY_MAX)
	rm.goal = a
	rm.goal_ok = true
	var to := a - rm.p - carry * dt   # отставание от места без его хода за шаг: место уже сдвинулось, рыба — ещё нет
	var d := to.length()
	if d < ARRIVE:
		_arrive(world, rm, a)
		return
	var dir := to / d
	var want := carry + dir * minf(SWIM_SPEED, sqrt(2.0 * BRAKE * d))
	rm.vel = rm.vel.move_toward(want, ACCEL * dt)
	var step := rm.vel * dt
	# за этот шаг доходит до места — садится; не дошла на ARRIVE — ещё шаг (прыжок к месту на ARRIVE поверх шага
	# дёргал ход до 2,4 м/с за кадр, садясь на ската с креном)
	if (step - carry * dt).dot(dir) >= d:
		rm.vel = rm.vel.move_toward(carry, ACCEL * dt)
		_arrive(world, rm, a)
		return
	rm.p += step
	rm.carry = Vector3.ZERO
	rm.dir = turn(rm.dir, dir, dt)
	if rm.slot < 0:
		var res := EcoHull.push_out(rm.p, s.pos, s.yaw, SWIM_PAD)
		if not res.is_empty():   # скользит вдоль обшивки: ход внутрь гаснет с ACCEL, выталкивает не быстрее PUSH_RATE м/с
			var n: Vector3 = res[1]
			var into := rm.vel.dot(n)
			if into < 0.0:
				rm.vel = rm.vel.move_toward(rm.vel - n * into, ACCEL * dt)
			rm.p += (res[0] - rm.p).limit_length(PUSH_RATE * dt)


## Дошла до места a: на корпус (hop, drag) или снова на ската.
func _arrive(world: EcoWorld, rm: Remora, a: Vector3) -> void:
	rm.p = a
	if rm.slot >= 0:
		rm.mode = Mode.HULL
		var n := 1
		for o in remoras:
			if o != rm and o.mode == Mode.HULL:
				n += 1
		world.emit(ID, "hop", rm.p, _text(world, "hop") if n == 1 else Callable())
		if n == DRAG_NOTE:
			world.emit(ID, "drag", rm.p, _text(world, "drag"))
	else:
		rm.mode = Mode.RAY
		rm.cd = BACK_CD


## Сидит на месте a: скорость — ход места за шаг (не больше CARRY_MAX), с ней потом и снимется.
func _sit(rm: Remora, a: Vector3, dt: float) -> void:
	if dt > 0.0:
		rm.vel = ((a - rm.p) / dt).limit_length(CARRY_MAX)
	rm.p = a


## Сидит на носителе с курсом fwd: поворот носителя с прошлого шага переносит нос, затем нос доворачивает к fwd.
func _ride(rm: Remora, fwd: Vector3, dt: float) -> void:
	if rm.carry != Vector3.ZERO and fwd != Vector3.ZERO:
		var a := atan2(rm.carry.cross(fwd).y, Vector2(rm.carry.x, rm.carry.z).dot(Vector2(fwd.x, fwd.z)))
		rm.dir = rm.dir.rotated(Vector3.UP, a)
	rm.carry = fwd
	rm.dir = turn(rm.dir, fwd, dt)


## Нос from доворачивает к want за dt: доля угла TURN_K/с, не быстрее TURN_MAX рад/с; навстречу — через верх (ось UP).
static func turn(from: Vector3, want: Vector3, dt: float) -> Vector3:
	if want.length_squared() < 1e-8:
		return from
	want = want.normalized()
	if from.length_squared() < 1e-8:
		return want
	from = from.normalized()
	var ang := EcoAgent.angle(from, want)
	if ang < 1e-4:
		return want
	var step := minf(ang * minf(1.0, TURN_K * dt), TURN_MAX * dt)
	var axis := from.cross(want)
	if axis.length_squared() < 1e-10:
		var side := Vector3.UP if absf(from.y) < 0.9 else Vector3.RIGHT
		axis = side - from * from.dot(side)
	return from.rotated(axis.normalized(), step).normalized()


## Ледокрыл с прилипалами ближе RIDE_R — «ride» (раз в RIDE_CD с).
func _ride_note(world: EcoWorld) -> void:
	for ry in _rays.rays:
		if ry.p.distance_to(world.ship.pos) >= RIDE_R:
			continue
		for rm in remoras:
			if rm.mode == Mode.RAY and rm.ray == ry:
				ride_cd = RIDE_CD
				world.emit(ID, "ride", ry.p, _text(world, "ride"))
				return


## Где прилипала держится сейчас (rmAnchor): место на корпусе или на спине ската.
static func anchor(s: EcoLink.ShipState, rm: Remora) -> Vector3:
	if rm.slot >= 0:
		return hull_point(s, rm.slot)
	return EcoRay.xform(rm.ray) * ON_RAY[rm.spot % ON_RAY.size()]


## Место slot на корпусе в мире.
static func hull_point(s: EcoLink.ShipState, slot: int) -> Vector3:
	return s.pos + SLOTS[slot].rotated(Vector3.UP, s.yaw)


## Свободное место на корпусе (никто не сидит и не плывёт туда); −1 — всё занято.
func free_slot() -> int:
	for k in SLOTS.size():
		var used := false
		for rm in remoras:
			if rm.slot == k:
				used = true
				break
		if not used:
			return k
	return -1


## Край оболочки по оси z в осях корабля в сторону dir (−1 — нос, +1 — корма): от z = 2 (заведомо внутри обеих
## оболочек) шагом 0,25 м, затем бисекция до 0,02 м. Возвращает последнюю точку внутри.
static func _probe_edge(dir: float) -> float:
	var y := HullPlan.CENTER_Y
	var z := 2.0
	while EcoHull.touches_local(Vector3(0.0, y, z + dir * 0.25), 0.0):
		z += dir * 0.25
	var lo := z                 # внутри
	var hi := z + dir * 0.25    # снаружи
	while absf(hi - lo) > 0.02:
		var mid := (lo + hi) * 0.5
		if EcoHull.touches_local(Vector3(0.0, y, mid), 0.0):
			lo = mid
		else:
			hi = mid
	return lo


## Концы корпуса по длине (зондом, один раз на процесс): старая оболочка ≈ −7,2…29,0, MOD-028 ≈ −14,1…13,9.
static func _probe_hull_z() -> void:
	if _z_probed:
		return
	_z_probed = true
	_z0 = _probe_edge(-1.0)
	_z1 = _probe_edge(1.0)


## Строит SLOTS из якорей _ANCHORS (см. комментарий к ним): место на обшивке по лучу от оси к якорю + 0,08 м наружу.
static func _compute_slots() -> Array[Vector3]:
	_probe_hull_z()
	var out: Array[Vector3] = []
	for a in _ANCHORS:
		var f := (a.z - _ANCHOR_Z0) / (_ANCHOR_Z1 - _ANCHOR_Z0)
		var z_anchor := _z0 + f * (_z1 - _z0)
		var z_base := clampf(z_anchor, _z0 + 0.05, _z1 - 0.05)
		var base := Vector3(0.0, HullPlan.CENTER_Y, z_base)
		var d := Vector3(a.x, a.y, z_anchor) - base
		var dir := d.normalized() if d.length_squared() > 1e-8 else Vector3.UP
		var lo := 0.0     # base внутри оболочки
		var hi := 20.0    # заведомо снаружи
		while hi - lo > 0.005:
			var mid := (lo + hi) * 0.5
			if EcoHull.touches_local(base + dir * mid, 0.0):
				lo = mid
			else:
				hi = mid
		out.append(base + dir * (lo + 0.08))
	return out


## Стеклоуст подплыл бы к кораблю, но на корпусе прилипалы: он не садится; «eel» — раз в EEL_CD с (у логова at).
func scare_eel(world: EcoWorld, at: Vector3) -> void:
	if eel_cd > 0.0:
		return
	eel_cd = EEL_CD
	world.emit(ID, "eel", at, _text(world, "eel"))


## Разряд по корпусу (remorasZap): все на корпусе и плывущие к нему — к ближайшему ледокрылу, минуту не вернутся.
func on_zap(world: EcoWorld, _radius: float) -> void:
	var n := 0
	for rm in remoras:
		if not rm.on_ship():
			continue
		var best := _rays.rays[0]
		var bd := INF
		for ry in _rays.rays:
			var d := ry.p.distance_to(rm.p)
			if d < bd:
				bd = d
				best = ry
		rm.ray = best
		rm.slot = -1
		rm.mode = Mode.SWIM
		rm.goal_ok = false
		rm.cd = BACK_CD
		n += 1
	on_hull = 0
	if n > 0:
		world.emit(ID, "zap", world.ship.pos, _text(world, "zap"))


## Сонар не видит прилипал (noSonar), сканер — видит.
func targets(_world: EcoWorld, out: Array[Dictionary]) -> void:
	for rm in remoras:
		out.append(EcoWorld.target(ID, rm.p, TARGET_R, false))


## Текст наблюдения собирается в момент показа (вид мог быть уже просканирован); мир — слабой ссылкой.
static func _text(world: EcoWorld, note: String) -> Callable:
	var wr: WeakRef = weakref(world)
	return func() -> String:
		var w: EcoWorld = wr.get_ref()
		return line(note, w.nm(ID) if w else Species.called(ID), w.nm(ID, Species.Case.GEN) if w else "",
				w.nm(EcoRay.ID, Species.Case.GEN) if w else "", w.nm(EcoEel.ID) if w else "",
				w.nm(ID, Species.Case.ACC) if w else "", w != null and w.nm(ID) == Species.info(ID).name.to_lower())


## Строка наблюдения (тексты браузера): названия — уже в нужном падеже; scanned — вид просканирован.
static func line(note: String, nom: String, gen: String, ray_gen: String, eel_nom: String, acc: String,
		scanned: bool) -> String:
	match note:
		"ride": return "На спине %s катаются %s" % [ray_gen, "присоски" if scanned else "рыбы-прилипалы"]
		"hop": return "%s перебралась с %s на корпус корабля" % [Species.cap(nom), ray_gen]
		"drag": return "%s на корпусе уже три — корабль идёт тяжелее" % Species.cap(gen)
		"eel": return "%s выглянул из расщелины, но не сел на корпус: там уже прилипалы" % Species.cap(eel_nom)
		"zap": return "Разряд сбросил %s с корпуса" % acc
	return ""
