class_name Deck
## Палуба «Ковчега-7»: где можно стоять, посты кнопки действия и игрок на ногах.
## Оси корабля: нос в −Z, пол y = 0, правый борт (лицом к носу) — +X.
## Мостик по ART-002: 10 × 8 × 3,2 м, x −5…5, z −13,9…−5,9 у порта модели MOD-028 (#2109 этап 3;
## носовая стена изнутри на z −13,8). Все z мостика — сдвиг −7,9 от прежней раскладки (−6…2).

const BRIDGE_MIN := Vector2(-5.0, -13.9)  ## (x, z)
const BRIDGE_MAX := Vector2(5.0, -5.9)
const CEILING := 3.2
const NOSE_INNER := -13.8
## Пилот в кресле: глаз над сиденьем, взгляд прямо на нос (в кадре рама окна, пульт и штурвал).
## Глаз — как у фигуры экипажа сидя (`Crew`: таз над сиденьем 0,5 м, наклон 25° к штурвалу). От плеча до обода
## ~0,55 м: локти согнуты, предплечья идут к колесу снизу (на −4,7 руки были вытянуты в струну — #1387).
const SEAT_Z := -12.75
const SEAT_EYE := 1.33
## Взгляд при посадке за штурвал чуть вниз (UX #1402): окно на 2/3 кадра, верх центрального экрана — в кадре.
const SEAT_PITCH := -8.0 * PI / 180.0
## «Прильнуть к порту» (#2095, спецификация UX из #2067): глаз на 0,5 м ближе к окну — у 07 видно дно под носом.
const SEAT_PORT_Z := SEAT_Z - 0.5
## Переход в режим и обратно, с (ease in-out в `Pilot.eye`).
const SEAT_PORT_T := 0.5
## Верхняя граница зоны жеста «у порта»: взгляд в режиме — от нижнего упора (−Walker.MAX_PITCH) до неё;
## выход плавный — свайп вверх до этого упора и дожим (Touch.LEAN_PUSH).
const SEAT_PORT_PITCH_UP := -35.0 * PI / 180.0
## Кресло пилота (MOD-001, глубина 0,7 м): центр на полу, сдвинуто вперёд вместе с SEAT_Z.
const CHAIR_Z := -12.35
## Встав из кресла, игрок оказывается за ним, лицом к носу, как на старте (замечание тестера в pogrujenie).
const STAND_Z := -10.9
## Угол обзора по вертикали, как в браузере (js/game.js): 72° в альбомной.
const FOV := 72.0

## Препятствия на полу мостика: центр (x, z) и радиус. Голостол сонара (Ø 2,2 м внизу, сужается кверху) и кресло пилота.
const OBSTACLES: Array = [[Vector2(0.0, -9.1), 0.75], [Vector2(0.0, CHAIR_Z), 0.4]]
## Прямоугольники на полу (x, z, ширина, глубина): пульт пилота со штурвалом у носовой стены (до z −13,1, колесо на −13,15),
## пульт энергии у левого борта и сканер у правого (BridgeProps.SIDE_Z, ширина 1,2 и 1,0 м).
const CONSOLE_RECT := Rect2(-1.3, -13.9, 2.6, 0.9)
const ENERGY_RECT := Rect2(-5.0, -10.5, 0.5, 1.2)
const SCANNER_RECT := Rect2(4.45, -10.4, 0.55, 1.0)


## Пост кнопки действия: точка на полу, радиус, подпись.
class Post:
	var at := Vector2.ZERO
	var r := 1.0
	var label := ""
	var id := ""

	func _init(post_id: String, p: Vector2, radius: float, text: String) -> void:
		id = post_id
		at = p
		r = radius
		label = text


static func can_stand(x: float, z: float, radius: float = Walker.RADIUS) -> bool:
	if x < BRIDGE_MIN.x + radius or x > BRIDGE_MAX.x - radius:
		return false
	if z < BRIDGE_MIN.y + radius or z > BRIDGE_MAX.y - radius:
		return false
	for o in OBSTACLES:
		if Vector2(x, z).distance_to(o[0]) < float(o[1]) + radius:
			return false
	for r in [CONSOLE_RECT, ENERGY_RECT, SCANNER_RECT]:
		if r.grow(radius).has_point(Vector2(x, z)):
			return false
	return true


## Посты мостика. Штурвал: подойти к креслу пилота.
static func posts() -> Array[Post]:
	return [
		Post.new("helm", Vector2(0.0, CHAIR_Z), 1.7, "Сесть за штурвал"),
		Post.new("energy", Vector2(-3.9, -9.9), 1.0, "Пульт энергии"),
		Post.new("scanner", Vector2(3.85, -9.9), 1.0, "Сканер"),
		Post.new("sonar", Vector2(0.0, -9.1), 1.7, "Сонар: импульс"),
		Post.new("zap", Zap.POST_AT, 0.9, "Разряд по корпусу"),
		Post.new("airlock", Airlock.POST_AT, Airlock.POST_R, "Открыть шлюз"),
		Post.new("valve", EngineRoom.VALVE_POST, EngineRoom.POST_R, "Вентиль: держать — сброс пара"),
		Post.new("scram", EngineRoom.PANEL_POST, EngineRoom.POST_R, "Щиток: заглушить реактор"),
	]


## Ближайший пост, в радиус которого попал игрок, или null.
static func nearest(posts_list: Array[Post], x: float, z: float) -> Post:
	var best: Post = null
	var bd := INF
	for p in posts_list:
		var d := p.at.distance_to(Vector2(x, z))
		if d <= p.r and d < bd:
			best = p
			bd = d
	return best


## Игрок на палубе. yaw — как rotation.y камеры: 0 — лицом к носу (−Z), растёт — поворот влево.
## Взгляд вверх — pitch > 0.
class Walker:
	const SPEED := 2.4
	const FLY_SPEED := 7.0   ## noclip: быстрее шага, чтобы долетать до дна и обратно
	const RADIUS := 0.35
	const EYE := 1.65
	const MAX_PITCH := 1.45
	const LOOK_SENS := 0.0055  ## радиан на «точку» экрана (1/160 дюйма), как в браузере
	## Взгляд на старте чуть вверх: от входа на мостик табло тревог (AlarmBoard) целиком ниже плашки приборов (#218).
	const START_PITCH := 0.03

	var x := 0.0
	var z := STAND_Z
	var yaw := 0.0
	var pitch := START_PITCH
	var stand: Callable = Deck.can_stand
	## Тестовый режим: игрок летит сквозь переборки и выходит с корабля смотреть живой мир (кнопка noclip).
	var noclip := false
	var y := EYE          ## высота глаза в noclip (вне noclip глаз на EYE)

	func reset() -> void:
		x = 0.0
		z = STAND_Z
		yaw = 0.0
		pitch = START_PITCH
		y = EYE

	func forward() -> Vector2:
		return Vector2(-sin(yaw), -cos(yaw))

	func right() -> Vector2:
		return Vector2(cos(yaw), -sin(yaw))

	## Направление взгляда в 3D (с наклоном): pitch вверх (> 0) — вверх по y.
	func forward3() -> Vector3:
		return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))

	## Крестовина: m.y — вперёд/назад, m.x — вправо/влево. Вдоль стены скользит по одной оси.
	var speed_k := 1.0   ## множитель шага (вода по щиколотку — Breach.slow)

	func walk(m: Vector2, dt: float) -> void:
		if noclip:
			fly(m, dt)
			return
		if m.length() <= 0.0:
			return
		m = m.normalized()
		var d := (forward() * m.y + right() * m.x) * SPEED * speed_k * dt
		if stand.call(x + d.x, z):
			x += d.x
		if stand.call(x, z + d.y):
			z += d.y

	## noclip-полёт: m.y — по взгляду (с наклоном вверх/вниз), m.x — строго вбок. Без проверки стен.
	func fly(m: Vector2, dt: float) -> void:
		if m.length() <= 0.0:
			return
		m = m.normalized()
		var rt := right()
		var d := (forward3() * m.y + Vector3(rt.x, 0.0, rt.y) * m.x) * FLY_SPEED * dt
		x += d.x
		y += d.y
		z += d.z

	## Свайп в «точках» экрана: палец вправо — поворот вправо, палец вверх (dy < 0) — взгляд вверх.
	func look(d: Vector2) -> void:
		yaw = wrapf(yaw - d.x * LOOK_SENS, -PI, PI)
		pitch = clampf(pitch - d.y * LOOK_SENS, -MAX_PITCH, MAX_PITCH)


## Кто за штурвалом. Сесть — взгляд на нос, чуть вниз (SEAT_PITCH); встать — за креслом, лицом к носу.
class Pilot:
	var seated := false
	## Режим «у порта» (#2095): включён дожимом за нижним упором взгляда; port — ход перехода 0…1 (SEAT_PORT_T).
	var port_on := false
	var port := 0.0

	func sit(w: Walker) -> void:
		seated = true
		port_on = false
		port = 0.0
		w.yaw = 0.0
		w.pitch = SEAT_PITCH

	func stand(w: Walker) -> void:
		seated = false
		port_on = false
		port = 0.0
		w.reset()

	## Ход перехода «у порта» к цели режима за SEAT_PORT_T с.
	func port_step(dt: float) -> void:
		port = move_toward(port, 1.0 if port_on else 0.0, dt / SEAT_PORT_T)

	## Глаз игрока в осях корабля. В режиме «у порта» — на 0,5 м ближе к окну, переход плавный (ease in-out).
	func eye(w: Walker) -> Vector3:
		if w.noclip:
			return Vector3(w.x, w.y, w.z)
		if seated:
			var k := port * port * (3.0 - 2.0 * port)
			return Vector3(0.0, SEAT_EYE, lerpf(SEAT_Z, SEAT_PORT_Z, k))
		return Vector3(w.x, Walker.EYE, w.z)
