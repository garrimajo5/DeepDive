class_name EcoGrot
extends EcoSystem
## Гротовик (initGrot/grotUpdate/grotShelter в js/creatures.js; бестиарий): живой остров — панцирное существо 6 м
## с рифом на спине бредёт по отмели по кругу из четырёх точек браузера (0,45 м/с, поворачивает плавно — 0,3 /с).
## В рифе живёт шестая стая светляков (EcoFish, стая RIDERS): её дом — над спиной, блуждает она в 4 м вокруг
## (sh.range = 4) и кочует вместе с гротовиком; на споры пузырчатки и моллюсков волнолиста не слетается, ледокрыл
## её не уводит (EcoFish.Shoal.riding). Напуганный светляк этой стаи ближе HIDE_R к спине спрятан в рифе: серпохвост
## его теряет (EcoPred, поле grot), наблюдение «hide» — раз в 40 с.
## Корабль задел панцирь (ближе R + SHIP_PAD по горизонтали и ниже верха рифа) — гротовик прячет ноги и замирает
## на 10 с («shy», не чаще раза в 25 с), стая на спине пугается на 3 с. На ходу рядом с кораблём (спина ближе 35 м)
## — наблюдение «drift» раз в 90 с. Заметен сонару и сканеру — у спины, размер 3 м.
## Корабль не проходит сквозь панцирь и риф (World.obstacles в браузере): `blocks` — для `Helm.Ship.solid` через
## `EcoLink.solid`; сам гротовик в корабль не шагает — стоит, пока шаг вёл бы панцирь в обшивку.

const ID := "grot"
## Круг по отмели (x, z) — как в браузере (js: [[-22, 62], [18, 44], [30, 4], [-14, 12]]).
const ROUTE: Array[Vector2] = [Vector2(-22, 62), Vector2(18, 44), Vector2(30, 4), Vector2(-14, 12)]
## Круг, по которому гротовик ходит сейчас: в игре — ROUTE; другой круг ставят только инструменты расчёта
## (`tools/mid_calm.gd grot=…`, проба круга #1400, уровни и ГД 13.11) до сброса мира.
static var route: Array[Vector2] = ROUTE
## Радиус панциря (м), скорость (м/с), поворот (доля разницы курса в секунду), точка пути пройдена ближе REACHED.
const R := 3.2
const SPEED := 0.45
const TURN := 0.3
const REACHED := 1.5
## Плавный шаг (grafika-plan-eco, Б3 «Плавность поведения»): доля шага `stride` растёт не быстрее ACCEL в секунду —
## трогается за ~2 с, а не с места на 0,45 м/с, — и сбавляется не быстрее BRAKE; цель — ноги (`lift`) на долю курса: цель сбоку или позади —
## сперва доворачивает почти на месте (cos угла, не меньше TURN_STRIDE), а не идёт дугой мимо точки. Испуг
## останавливает сразу — ноги прячутся под панцирь.
const ACCEL := 0.5
const BRAKE := 2.0
const TURN_STRIDE := 0.25
## Высота: тело над дном FLOOR_UP + LEG_UP · lift; спина — на BACK_UP выше тела, верх рифа — на TOP_UP.
const FLOOR_UP := 0.6
const LEG_UP := 0.55
const BACK_UP := 1.6
const TOP_UP := 3.5
## Стая на спине: номер в EcoFish.shoals, дом — на HOME_UP над спиной, блуждает в RANGE м; прячется ближе HIDE_R.
const RIDERS := 5
const HOME_UP := 0.6
const RANGE := 4.0
const HIDE_R := 5.0
## Корабль задел панцирь: ближе R + SHIP_PAD по горизонтали и ниже верха рифа + SHIP_RISE — замирает на SHY_T с,
## не чаще SHY_CD, стая пугается на SHY_ALARM с. SHIP_RISE — привязка к оболочке: на MOD-028 точка корабля на
## 3 м выше прежней при том же зазоре киля (CLEARANCE 3 → 6, киль −1,6 → −4,6, зазор 1,4 м прежний); порог
## «ниже верха рифа» сдвинут на эту разницу, геометрия триггера не изменилась (#2187 → поток А, #2109).
const SHIP_PAD := 6.4
const SHIP_RISE := Helm.Ship.CLEARANCE - 3.0
const SHY_T := 10.0
const SHY_CD := 25.0
const SHY_ALARM := 3.0
## Наблюдения: «hide» — раз в HIDE_CD с, «drift» — раз в DRIFT_CD с, если спина ближе DRIFT_R к кораблю.
const HIDE_CD := 40.0
const DRIFT_CD := 90.0
const DRIFT_R := 35.0
## Цель сонара и сканера — спина, размер TARGET_R.
const TARGET_R := 3.0
## Панцирь для столкновения: полуэллипсоид SHELL (ширина, высота, длина) над телом, с запасом на голову спереди.
const SHELL := Vector3(2.4, 1.1, 3.2)
## Корабль и гротовик: точки панциря и рифа (`body_points`, оси тела над низом панциря) ближе HULL_PAD к обшивке
## (`EcoHull.touches_whole`: корпус с выступами — манипулятором под носом, креплениями двигателей) — задел. Риф — два кольца веток REEF_R на высотах REEF_H и макушка REEF_TOP (ветки
## `GrotView.branch` — до ~2,7 м над телом). Дальше HULL_FAR по горизонтали — без счёта.
const HULL_PAD := 0.3
const REEF_R := Vector2(1.5, 2.0)
const REEF_H: Array[float] = [1.4, 2.2]
const REEF_TOP := 2.7
const HULL_FAR := EcoHull.BOUND + 4.0
## Без дна (тесты без ground) тело стоит на этой высоте.
const FALLBACK_FLOOR := -40.0
## Панцирь ложится по склону (grafika-plan-eco, Б3 «Плавность поведения»): дно щупается под ступнями — спереди и сзади
## на TILT_REACH.y, по бортам на TILT_REACH.x от середины; тангаж и крен — по разнице высот, не круче TILT_MAX (рад),
## догоняют за TILT_FOLLOW в секунду. Раньше тело стояло ровно: на буграх у (8, 8) и (−14, 12) (уклон до 1:1) верхний
## край панциря уходил в дно на 2–3 м, нижний висел.
const TILT_REACH := Vector2(2.4, 3.0)
const TILT_MAX := 0.35
const TILT_FOLLOW := 1.5
## Дно под ступнями щупается заново, когда тело ушло дальше TILT_STEP (м) или повернуло больше TILT_TURN (рад) —
## на 0,45 м/с раз в ~0,4 с, а не каждый кадр.
const TILT_STEP := 0.2
const TILT_TURN := 0.05


## Сам гротовик.
class Walker:
	extends RefCounted
	## Место на дне (x, z; y — дно под ним), курс (yaw = 0 — к +Z, как в браузере; растёт — поворот влево).
	var p := Vector3.ZERO
	var yaw := 0.0
	## Доля шага 0…1 (скорость — SPEED · stride); ноги качаются в её меру.
	var stride := 1.0
	## Номер точки пути, к которой идёт.
	var wp := 1
	## Ноги: 1 — выпущены (идёт), 0 — спрятаны под панцирь; тянется к цели за ~0,5 с.
	var lift := 1.0
	## Замер (с) и перезарядка испуга, перезарядки наблюдений.
	var shy := 0.0
	var shy_cd := 0.0
	var hide_cd := 0.0
	var drift_cd := 0.0
	## Наклон по склону: x — тангаж (нос вверх +), y — крен (левый борт, +X, вверх +); want — по дну под ступнями.
	var tilt := Vector2.ZERO
	var tilt_want := Vector2.ZERO
	## Где (x, z) и при каком курсе (y→z) дно щупали последний раз.
	var tilt_at := Vector3(INF, 0.0, 0.0)
	## Высота тела (низ панциря), спина (риф) и верх рифа — ставит place().
	var body_y := 0.0
	var back := Vector3.ZERO
	var top := 0.0

	## Идёт (не замер).
	func moving() -> bool:
		return shy <= 0.0

	## Поворот тела: курс, затем наклон по склону.
	func basis() -> Basis:
		return EcoGrot.body_basis(yaw, tilt)


var grot: Walker
## Стая на спине (EcoFish.shoals[RIDERS]) — нет светляков, нет и стаи.
var shoal: EcoFish.Shoal

var _fish: EcoFish
var _ground: Callable


func _init(fish: EcoFish = null) -> void:
	_fish = fish


func reset(world: EcoWorld) -> void:
	_ground = world.ground
	grot = Walker.new()
	var s := route[0]
	grot.p = Vector3(s.x, _floor(s.x, s.y), s.y)
	_feel(grot)
	grot.tilt = grot.tilt_want
	shoal = null
	if _fish and _fish.shoals.size() > RIDERS:
		shoal = _fish.shoals[RIDERS]
	place()
	if shoal:  # стая начинает на спине (в браузере рыбы встают на home после переноса дома)
		shoal.riding = true
		shoal.range_m = RANGE
		var from := shoal.center
		for f: EcoFish.Fish in shoal.members:
			f.agent.p += shoal.home - from
			f.agent.home = shoal.home
		shoal.center = shoal.home
		shoal.goal = shoal.home


func step(world: EcoWorld, dt: float) -> void:
	_ground = world.ground
	var gr := grot
	gr.shy -= dt
	gr.shy_cd -= dt
	gr.hide_cd -= dt
	gr.drift_cd -= dt
	var s := world.ship.pos
	# «корабль над ним» — по точке корабля с поправкой SHIP_RISE (оболочка MOD-028 подняла точку на 3 м
	# при прежнем зазоре киля, триггер тот же, что у старого корпуса).
	if Vector2(s.x - gr.p.x, s.z - gr.p.z).length() < R + SHIP_PAD and s.y < gr.top + SHIP_RISE and gr.shy <= 0.0 \
			and gr.shy_cd <= 0.0:
		gr.shy = SHY_T
		gr.shy_cd = SHY_CD
		if shoal:
			shoal.alarm = maxf(shoal.alarm, SHY_ALARM)
		world.emit(ID, "shy", gr.back, _text(world, "%s прячет ноги под панцирь и замирает"))
	var moving := gr.moving()
	gr.lift += ((1.0 if moving else 0.0) - gr.lift) * minf(1.0, dt * 2.0)
	if not moving:
		gr.stride = 0.0
	if moving:
		var tg := route[gr.wp]
		var to := Vector2(tg.x - gr.p.x, tg.y - gr.p.z)
		if to.length() < REACHED:
			gr.wp = (gr.wp + 1) % route.size()
		else:
			var diff := wrapf(atan2(to.x, to.y) - gr.yaw, -PI, PI)
			var want := want_stride(diff, gr.lift)
			gr.stride = move_toward(gr.stride, want, (ACCEL if want > gr.stride else BRAKE) * dt)
			var was := gr.p
			var was_yaw := gr.yaw
			gr.yaw += diff * minf(1.0, dt * TURN)
			gr.p.x += sin(gr.yaw) * SPEED * gr.stride * dt
			gr.p.z += cos(gr.yaw) * SPEED * gr.stride * dt
			if touches_ship(gr, world.ship.pos, world.ship.yaw):   # в корабль не шагает — стоит
				var p_new := gr.p
				var yaw_new := gr.yaw
				gr.p = was
				gr.yaw = was_yaw
				if touches_ship(gr, world.ship.pos, world.ship.yaw):
					# Задевал и в позе до шага — корабль сел сверху: не держим, уходит. Позу проверяем
					# целиком (и курс): поворот тела тоже заносит панцирь в обшивку, иначе гротовик,
					# упершись носом, доворотом протискивался бы в корпус (#2187).
					gr.p = p_new
					gr.yaw = yaw_new
				else:
					gr.stride = 0.0
			if Vector2(gr.p.x - gr.tilt_at.x, gr.p.z - gr.tilt_at.y).length() > TILT_STEP \
					or absf(wrapf(gr.yaw - gr.tilt_at.z, -PI, PI)) > TILT_TURN:
				_feel(gr)
		if gr.drift_cd <= 0.0 and s.distance_to(gr.back) < DRIFT_R:
			gr.drift_cd = DRIFT_CD
			world.emit(ID, "drift", gr.back, _text(world, "%s неспешно бредёт по отмели, на спине у него риф"))
	gr.tilt = gr.tilt.lerp(gr.tilt_want, minf(1.0, dt * TILT_FOLLOW))
	place()


## Пощупать дно под ступнями: нужный наклон и где щупали.
func _feel(gr: Walker) -> void:
	gr.tilt_want = slope_tilt(_ground, gr.p.x, gr.p.z, gr.yaw)
	gr.tilt_at = Vector3(gr.p.x, gr.p.z, gr.yaw)


## Наклон панциря по дну ground у (x, z) при курсе yaw: (тангаж, крен) по разнице высот под ступнями, не круче
## TILT_MAX. Без дна — ровно.
static func slope_tilt(ground: Callable, x: float, z: float, yaw: float) -> Vector2:
	if not ground.is_valid():
		return Vector2.ZERO
	var f := Vector2(sin(yaw), cos(yaw)) * TILT_REACH.y
	var l := Vector2(cos(yaw), -sin(yaw)) * TILT_REACH.x
	var front: float = ground.call(x + f.x, z + f.y)
	var rear: float = ground.call(x - f.x, z - f.y)
	var left: float = ground.call(x + l.x, z + l.y)
	var right: float = ground.call(x - l.x, z - l.y)
	var pitch := atan2(front - rear, 2.0 * TILT_REACH.y)
	var roll := atan2(left - right, 2.0 * TILT_REACH.x)
	return Vector2(clampf(pitch, -TILT_MAX, TILT_MAX), clampf(roll, -TILT_MAX, TILT_MAX))


## Поворот тела по курсу yaw и наклону tilt (тангаж, крен): нос (+Z) поднимается на тангаж, левый борт (+X) — на крен.
static func body_basis(yaw: float, tilt: Vector2) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -tilt.x) * Basis(Vector3.BACK, tilt.y)


## Цель доли шага: ноги выпущены на lift, до точки пути угол diff (рад) — сбоку и позади доворачивает почти на месте.
static func want_stride(diff: float, lift: float) -> float:
	return clampf(lift, 0.0, 1.0) * maxf(TURN_STRIDE, cos(diff))


## Поставить тело, спину и верх рифа по дну и ногам; дом стаи — над спиной (grotPlace).
func place() -> void:
	var gr := grot
	gr.p.y = _floor(gr.p.x, gr.p.z)
	gr.body_y = gr.p.y + FLOOR_UP + LEG_UP * gr.lift
	gr.back = Vector3(gr.p.x, gr.body_y, gr.p.z) + gr.basis() * Vector3(0, BACK_UP, 0)
	gr.top = gr.body_y + TOP_UP
	if shoal:
		_follow(shoal)


func _follow(sh: EcoFish.Shoal) -> void:
	sh.home = grot.back + Vector3(0, HOME_UP, 0)


## Гротовик, в рифе которого прячется светляк f (grotShelter): f из стаи на спине, стая напугана, f ближе HIDE_R
## к спине; иначе null.
func shelter(f: EcoFish.Fish) -> Walker:
	if grot == null or shoal == null or f == null or f.shoal != shoal or not (shoal.alarm > 0.0):
		return null
	return grot if f.agent.p.distance_to(grot.back) < HIDE_R else null


## Серпохвост потерял стаю в рифе: наблюдение «hide» не чаще HIDE_CD.
func hid_fish(world: EcoWorld) -> void:
	if grot.hide_cd > 0.0:
		return
	grot.hide_cd = HIDE_CD
	world.emit(ID, "hide", grot.back, _hide_text(world))


## Точка (в мире) внутри панциря — для столкновения корабля (подключает поток А).
func solid(p: Vector3) -> bool:
	var gr := grot
	if gr == null:
		return false
	var q := gr.basis().inverse() * (p - Vector3(gr.p.x, gr.body_y, gr.p.z))
	if q.y < gr.p.y - gr.body_y:
		return false
	var e := Vector3(q.x / SHELL.x, maxf(q.y, 0.0) / SHELL.y, q.z / (SHELL.z + 0.6))
	return e.length_squared() < 1.0


## Точки панциря и рифа для столкновения с кораблём — в осях тела (y = 0 — низ панциря): полуэллипсоид SHELL
## (с головой спереди, как в `solid`) тремя кольцами и верхом, риф — кольцами REEF_R и макушкой.
static var _points := PackedVector3Array()


static func body_points() -> PackedVector3Array:
	if _points.is_empty():
		for h: float in [0.0, 0.55, 0.9]:
			var k := sqrt(1.0 - h * h)
			for i in 10:
				var a := TAU * i / 10.0
				_points.append(Vector3(sin(a) * SHELL.x * k, h * SHELL.y, cos(a) * (SHELL.z + 0.6) * k))
		_points.append(Vector3(0, SHELL.y, 0))
		for h: float in REEF_H:
			for i in 8:
				var a := TAU * i / 8.0
				_points.append(Vector3(sin(a) * REEF_R.x, h, cos(a) * REEF_R.y))
		_points.append(Vector3(0, REEF_TOP, 0))
	return _points


## Задевает ли корабль в позе (ship_pos, ship_yaw) панцирь или риф гротовика gr.
static func touches_ship(gr: Walker, ship_pos: Vector3, ship_yaw: float) -> bool:
	if Vector2(ship_pos.x - gr.p.x, ship_pos.z - gr.p.z).length() > HULL_FAR:
		return false
	var base := Vector3(gr.p.x, gr.body_y, gr.p.z)
	var b := gr.basis()
	for q in body_points():
		if EcoHull.touches_whole(base + b * q, ship_pos, ship_yaw, HULL_PAD):
			return true
	return false


## Корабль в позе (pos, yaw) упёрся бы в гротовика — для `Helm.Ship.solid` (через `EcoLink.solid`).
func blocks(pos: Vector3, yaw: float) -> bool:
	return grot != null and touches_ship(grot, pos, yaw)


## Гротовик виден сонару и сканеру.
func targets(_world: EcoWorld, out: Array[Dictionary]) -> void:
	if grot:
		out.append(EcoWorld.target(ID, grot.back, TARGET_R))


func _floor(x: float, z: float) -> float:
	return float(_ground.call(x, z)) if _ground.is_valid() else FALLBACK_FLOOR


## Текст с названием гротовика (в именительном, с большой буквы) — в момент показа; мир — слабой ссылкой.
static func _text(world: EcoWorld, fmt: String) -> Callable:
	var wr: WeakRef = weakref(world)
	return func() -> String:
		var w: EcoWorld = wr.get_ref()
		return fmt % Species.cap(w.nm(ID) if w else Species.called(ID))


## «Светляки: стая спряталась в рифе на спине гротовика, серпохвост её потерял».
static func _hide_text(world: EcoWorld) -> Callable:
	var wr: WeakRef = weakref(world)
	return func() -> String:
		var w: EcoWorld = wr.get_ref()
		var f := w.nm(EcoFish.ID) if w else Species.called(EcoFish.ID)
		var g := w.nm(ID, Species.Case.GEN) if w else Species.called(ID, Species.Case.GEN)
		var p := w.nm(EcoPred.ID) if w else Species.called(EcoPred.ID)
		return "%s: стая спряталась в рифе на спине %s, %s её потерял" % [Species.cap(f), g, p]
