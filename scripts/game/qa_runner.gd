class_name QaRunner
extends Node
## Прогон сценария тестера внутри игры (docs/QA.md). Если при запуске есть файл user://qa/scenario.json,
## игра проходит его шаги через то же разбор касаний, что и пальцы, снимает скриншоты и пишет лог в user://qa/out/,
## в конце — user://qa/out/done.txt. Сценарий после прогона переименовывается в scenario.last.json, чтобы обычный
## запуск игры не был сценарным.

const DIR := "user://qa"
const SCENARIO := DIR + "/scenario.json"
const OUT := DIR + "/out"

var main: Main
var script_q: QaScript
var log_lines: PackedStringArray = []
var time := 0.0
var shots: Array[String] = []
var _look_at := Vector2.ZERO
## Худший кадр (настоящее время между шагами, мс) с прошлого скриншота: средние кадр/с прячут разовый провал
## (issue #50 — сборка шейдеров при первом показе). Кадр сразу после скриншота не считаем — его тормозит сам снимок.
var worst_ms := 0.0
## Где был худший кадр (issue #217): шаг сценария и сколько из кадра заняла отрисовка на процессоре (сборка шейдеров
## и выгрузка мешей идут здесь) — отличить её от тяжёлого кода (отрисовка мала, кадр долгий).
var worst_at := ""
var _step_label := ""
var _last_us := 0
var _skip_frame := true
## Отрисовка последнего кадра, мс: от RenderingServer.frame_pre_draw до frame_post_draw того же кадра (issue #609).
## Замер движка (viewport_get_measured_render_time_cpu) приходит на несколько кадров позже и после сборки шейдеров
## бывает больше самого кадра — «отрисовка 1466 мс» при худшем 178 приписывалась чужому кадру (кадру снимка).
## Сюда входит и ожидание видеокарты и показа кадра (вплоть до кадровой развёртки).
var draw_ms := 0.0
var _draw_from_us := 0
## Остаток долгого кадра вне кода и отрисовки (#519, тестер в #1350 10.11): метки времени конца отрисовки, первого
## физического такта после неё (`SceneTree.physics_frame`) и начала обработки узлов (`process_frame`) — делят остаток
## на «между кадрами», «физика» и «узлы» (`rest_parts`).
var _post_us := 0
var _phys_us := 0
var _proc_us := 0
## Конец обработки узлов (#1350, 16.11 17:16; #1929): «узлы 60» не говорили, `_process` это или рисунок панелей.
## Узел-метка `Tail` обрабатывается последним в дереве — от него до `frame_pre_draw` идут отложенные вызовы и `_draw`
## холстов (`queue_redraw` исполняется отложенным вызовом там же), в строке — «холсты». Отложенный вызов самой метки
## делит окно на «отложенные» (очередь: `_draw` панелей и `call_deferred` кода) и «ожидание» (вход движка в отрисовку;
## с рендер-потоком — и ожидание места в его очереди команд, #2223).
var _tail: Tail
## Сборки шейдеров (конвейеров видеокарты) в последнем кадре по видам `PIPES` (issue #983): провал «отрисовка 338 мс»
## на устройстве — сборка это или выгрузка. Счётчики движка накопительные; Compatibility их не ведёт (нули).
var pipes := PackedInt32Array([0, 0, 0, 0, 0])
var _pipes_total := PackedInt32Array([0, 0, 0, 0, 0])
const PIPES := [[RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, "2D"],
	[RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, "меши"],
	[RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, "поверхности"],
	[RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, "при отрисовке"],
	[RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION, "варианты"]]
## Кадры и их время (мкс) с прошлого скриншота — без кадра снимка и прогрева (issue #169): среднее движка
## за секунду считало и сам скриншот, и «05b-light-off» через 0,5 с после снимка показывал 3 к/с при худшем кадре 34 мс.
var frames := 0
var frames_us := 0
## Issue #435: кадры сразу после снимка на эмуляторе долгие (видеокарта догоняет после чтения кадра) — строка
## описания через 0,3 с после снимка показывала 1–18 к/с при 50–60 у скриншотов. В средние их не берём; худший кадр
## считается как раньше (рывок сразу после снимка не прячем). Своих кадров нет — у строки «—».
const SETTLE_FRAMES := 3
var _settle := 0
## Issue #1013: после шага «ship» (корабль перенесён через всю отмель) в кадр разом входят меши, текстуры и материалы
## мест — первая выгрузка в видеокарту даёт 130–180 мс, которых в обычной игре нет (корабль плывёт, места входят
## постепенно). Такие кадры идут не в худший кадр, а отдельно — « · после прыжка N мс» в строке скриншота.
const JUMP_FRAMES := 30
var _jump := 0
var jump_ms := 0.0
## Issue #1204: кат-сцена «глубже» у 10 (`DescentTrip`) возвращает корабль к спуску посреди тёмного экрана — тот же
## прыжок через отмель (мир и места у 10 входят разом, 120–186 мс на `34c-les-vozvrat`), но игрок его не видит: шторка
## закрыта. Кадры под закрытой шторкой тоже идут «после прыжка», а не в худший кадр. Без `main` — `trip` теста.
var trip: DescentTrip
var _shot_taken := false
var _warm_frames := 0   ## кадры прогрева шейдеров при старте (Warmup) — в лог, когда он кончится
var _warm_from_us := 0
var _warm_last_us := 0
var _warm_ms: Array[int] = []   ## длительность каждого кадра прогрева, мс (issue #159: какой взгляд дорогой)
var composing := 0     ## кадры Google Play (шаг «play»), которые ещё собираются — «quit» их ждёт
var graphics_seen := ""   ## последняя записанная строка графики (`graphics_now`): новая — в лог (по отчёту #742)
## Начало замера рывков: хищник n, s секунд; lite — скелет как на «Экономно» на время замера.
func _jerk_begin(n: int, s: float, lite: bool) -> void:
	var pv: PredView = main.eco.pred_view if main.eco != null else null
	if pv == null or n < 0 or n >= pv.bodies.size():
		_log("рывки: нет хищника %d" % n)
		return
	var sk := pv.bodies[n].find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null or sk.find_bone("Tail03") < 0:
		_log("рывки: у хищника %d нет кости Tail03" % n)
		return
	_jerk_open(n, s, lite or pv.lite, pv.lite, sk, pv.bodies[n])
	pv.lite = lite or pv.lite   # без lite — как ставит уровень графики


## Состояние замера: скелет с костью Tail03 и тело хищника n; was — прежний `PredView.lite` (вернётся в конце).
func _jerk_open(n: int, s: float, lite: bool, was: bool, sk: Skeleton3D, body: Node3D) -> void:
	_jerk = {"n": n, "left": s, "s": s, "lite": lite, "was": was, "sk": sk, "bone": sk.find_bone("Tail03"),
			"body": body, "tail": [] as Array[Vector3], "core": [] as Array[Vector3], "dts": [] as Array[float],
			"wt": NAN, "dmin": INF, "dmax": 0.0}


## Кадр замера: поза, которую мир поставил прошлым шагом, — в ряды; конец — строка в лог. Шаг позы — сколько за
## прошлый кадр прошёл мир (`EcoWorld.time`), а не время кадра: долгий кадр (снимок в окне замера) мир проходит
## одним подшагом ≤ `SLOW_STEP`, остаток — следующими кадрами (`EcoView.world_dt`); по времени кадра ровный ход
## давал «центр РЫВОК» 47 / 93 м/с² (#1958). Окно замера `left` — по времени кадра, как у сценария.
func _jerk_tick(dt: float) -> void:
	if _jerk.is_empty():
		return
	var sk: Skeleton3D = _jerk["sk"]
	var body: Node3D = _jerk["body"]
	if not is_instance_valid(sk) or not is_instance_valid(body):
		_log("рывки: хищник %d пропал из сцены" % _jerk["n"])
		_jerk = {}
		return
	var wt: float = main.eco.world.time
	if not is_nan(_jerk["wt"]):
		(_jerk["tail"] as Array[Vector3]).append(sk.get_bone_global_pose(_jerk["bone"]).origin)
		(_jerk["core"] as Array[Vector3]).append(body.global_position)
		(_jerk["dts"] as Array[float]).append(wt - _jerk["wt"])
		var d := body.global_position.distance_to(main.helm.pos)
		_jerk["dmin"] = minf(_jerk["dmin"], d)
		_jerk["dmax"] = maxf(_jerk["dmax"], d)
	_jerk["wt"] = wt
	_jerk["left"] -= dt
	if _jerk["left"] > 0.0:
		return
	var pv: PredView = main.eco.pred_view
	pv.lite = _jerk["was"]
	_log(jerk_line(_jerk["n"], _jerk["s"], _jerk["lite"], (_jerk["tail"] as Array).size(), accel(_jerk["tail"], _jerk["dts"]),
			accel(_jerk["core"], _jerk["dts"]), _jerk["dmin"], _jerk["dmax"]))
	_jerk = {}


## Ускорение точки по кадрам: вторая разность с неровным шагом, 2·(v₂ − v₁)/(dt₁ + dt₂), м/с², по возрастанию.
## pts[i] — поза после шага dts[i]; кадр без шага (dt ≈ 0) пропускается.
static func accel(pts: Array[Vector3], dts: Array[float]) -> Array[float]:
	var out: Array[float] = []
	for i in range(1, pts.size() - 1):
		var d1 := dts[i]
		var d2 := dts[i + 1]
		if d1 < 1e-4 or d2 < 1e-4:
			continue
		var v1 := (pts[i] - pts[i - 1]) / d1
		var v2 := (pts[i + 1] - pts[i]) / d2
		out.append((v2 - v1).length() * 2.0 / (d1 + d2))
	out.sort()
	return out


## 99-й процентиль отсортированного ряда (пустой — 0).
static func p99(sorted: Array[float]) -> float:
	return 0.0 if sorted.is_empty() else sorted[mini(int(sorted.size() * 0.99), sorted.size() - 1)]


## Медиана отсортированного ряда (пустой — 0; чётное число — среднее двух средних).
static func median(sorted: Array[float]) -> float:
	var n := sorted.size()
	if n == 0:
		return 0.0
	return sorted[n >> 1] if n % 2 == 1 else (sorted[(n >> 1) - 1] + sorted[n >> 1]) * 0.5


## «рывки: хищник 0 за 3,0 с, скелет полный, 88 кадров, 24–27 м от корабля: кончик хвоста 99 % 12 (медиана 3,
## макс 18) м/с², центр тела 99 % 4 (медиана 1, макс 6) м/с² · хвост в норме (≤ 30), центр в норме (≤ 40), #1753».
## Меньше 100 кадров — 99 % и есть худший кадр: за 3 с число держит один кадр, разброс прогонов ±10 м/с² — не рост.
## Медиана — половина кадров: один кадр её не сдвигает, растёт она — движение стало резче целиком, не разброс.
static func jerk_line(n: int, s: float, lite: bool, frames: int, tail: Array[float], core: Array[float], dmin: float,
		dmax: float) -> String:
	var tail_max := 0.0 if tail.is_empty() else tail[tail.size() - 1]
	var core_max := 0.0 if core.is_empty() else core[core.size() - 1]
	var verdict := "в норме" if p99(tail) <= JERK_LIMIT else "РЫВОК"
	var core_verdict := "в норме" if p99(core) <= JERK_CORE_LIMIT else "РЫВОК"
	return ("рывки: хищник %d за %.1f с, скелет %s, %d кадров, %.0f–%.0f м от корабля: кончик хвоста 99 %% %.0f (медиана %.0f, макс %.0f) м/с², "
			+ "центр тела 99 %% %.0f (медиана %.0f, макс %.0f) м/с² · хвост %s (≤ %.0f), центр %s (≤ %.0f), #1753") % [n, s,
			"«Экономно»" if lite else "полный", frames, dmin if dmin < INF else 0.0, dmax, p99(tail), median(tail),
			tail_max, p99(core), median(core), core_max, verdict, JERK_LIMIT, core_verdict, JERK_CORE_LIMIT]


## Свет тестера у камеры с борта (шаг «outside» с "lamp"): на 300 м корпус и грунт снаружи чёрные — без него у 10
## виден только огонёк окна, зазор кормы над дном не оценить (#1481). Только в прогоне сценария, в игре его нет.
## Шаг «jerk» (#1753): замер рывков серпохвоста — хищник, сколько осталось, точки по кадрам, прежний `PredView.lite`.
var _jerk := {}
const JERK_LIMIT := 30.0   ## м/с², 99 % ускорения кончика хвоста — норма для тестера (pred_jerk.gd: «Обычно» ≈ 13)
## м/с², 99 % ускорения центра тела — норма для тестера (#1350, 13.11: центр 18 → 29 → 33 за три прогона). Центр
## ведёт логика хода, не скелет: поворот на полном ходу `CHARGE_SPEED` 9,5 м/с × `SWIM_TURN_SHARP` 3 рад/с = 28,5 и
## разгон lerp-ом — `pred_jerk.gd`, 3 зерна, с постановкой и без: 99 % за 45 с 9–17, худший кадр 30–32 (начало отхода
## после укуса и поворот в отходе). Выше 40 логика хода не даёт — скачок позы (телепорт, сбой шага).
const JERK_CORE_LIMIT := 40.0
const LAMP_ENERGY := 3.0
const LAMP_RANGE := 90.0
const LAMP_NAME := "Свет тестера"
var drain_left := 0.0   ## шаг «drain»: столько секунд ещё слать в игру EcoLink.DRAIN от стеклоуста


## Игру свернули посреди прогона (#1592): чужое окно поверх (браузер, `am start` другого инструмента) — кадры и
## частота после этого шумные, не регрессия. Строку считает `run-qa.ps1` в «помехи: N» итога RUN.
const PAUSED_LINE := "игра свёрнута (OnPause)"
const RESUMED_LINE := "игра снова на экране"


func _notification(what: int) -> void:
	if script_q == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_log(PAUSED_LINE)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_log(RESUMED_LINE)


## Есть ли сценарий для этого запуска.
static func pending() -> bool:
	return FileAccess.file_exists(SCENARIO)


## Загрузить сценарий из файла (или текста — для тестов) и подготовить папку результатов.
func start(m: Main, text: String = "") -> void:
	main = m
	if text.is_empty():
		text = FileAccess.get_file_as_string(SCENARIO)
		DirAccess.rename_absolute(SCENARIO, DIR + "/scenario.last.json")
	script_q = QaScript.parse(text)
	RenderingServer.viewport_set_measure_render_time(main.get_viewport().get_viewport_rid(), true)   # видеокарта — для worst_at
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)
	RenderingServer.frame_post_draw.connect(_on_post_draw)
	main.get_tree().physics_frame.connect(_on_physics_frame)
	main.get_tree().process_frame.connect(_on_process_frame)
	watch_tail()
	for i in PIPES.size():   # счёт сборок — с начала прогона, не с запуска (issue #983)
		_pipes_total[i] = RenderingServer.get_rendering_info(PIPES[i][0])
	_warm_from_us = Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(OUT)
	for f in DirAccess.get_files_at(OUT):
		DirAccess.remove_absolute(OUT + "/" + f)
	# версия — как на плашке (`Main.version_text`: номер сборки и коммит из version.txt), чтобы лог сам называл сборку
	_log("Сценарий: %d шагов, версия %s, %s" % [script_q.steps.size(), Main.version_text(), OS.get_model_name()])
	for e in script_q.errors:
		_log("ОШИБКА СЦЕНАРИЯ: " + e)


## Шаг: выполнить команды сценария до шага игры (main.step зовёт его первым).
func tick(dt: float) -> void:
	if script_q == null or script_q.finished:
		return
	if main.warming():   # прогрев шейдеров при старте: шаги сценария ждут, кадры не считаем
		_warm_frames += 1
		_warm_tick(Time.get_ticks_usec())
		_skip_frame = true
		return
	if _warm_frames > 0:
		var now := Time.get_ticks_usec()
		_warm_tick(now)
		_log("прогрев шейдеров: %d кадров, %d мс" % [_warm_frames, (now - _warm_from_us) / 1000])
		_log("прогрев по кадрам, мс: " + warm_line(_warm_ms))
		_warm_frames = -1
	time += dt
	_measure(Time.get_ticks_usec())
	_log_graphics()
	_jerk_tick(dt)
	var r := main.overlay.router
	for c in script_q.advance(dt):
		match c[0]:
			"begin":
				var p := _point(c[2], c[3])
				_look_at = p
				r.begin(c[1], p)
			"move":
				_look_at += c[2]
				r.moved(c[1], _look_at)
			"end":
				r.end(c[1])
			"shot":
				_shot(c[1], c[2] if c.size() > 2 else [])
			"hud":   # кадры для магазина: без крестовины, кнопок и строк приборов
				main.set_hud(c[1])
			"luch_ten":   # тень прожектора (#1400): false — без тени, true — по уровню графики
				luch_ten(main, c[1])
			"play":   # кадр Google Play ART-046: снимок и кадр 1920×1080 с подписью
				_play(c[1])
			"goto":
				if main.pilot.seated:
					main.stand_up()
				if main.at_power:
					main.close_power()
				if main.at_vote:
					main.close_vote()
				main.walker.x = c[1]
				main.walker.z = c[2]
				main.walker.yaw = deg_to_rad(c[3])
				if c.size() > 4:
					main.walker.pitch = deg_to_rad(c[4])
			"lean":   # «у порта» без свайпа (#2103): дожим за упором не зависит от dpi устройства
				if c[3]:   # off — выход в штатный вид посадки (взгляд посадки, курс на нос)
					main.pilot.port_on = false
					main.walker.pitch = Deck.SEAT_PITCH
					main.walker.yaw = 0.0
				else:
					if not main.pilot.seated:
						main.sit_at_helm()
					# не port_lean_on(): его say(PORT_MSG) — лишняя строка в очереди сообщений, сдвигает
					# тексты мира у всех поздних кадров сценария (падение 35-zadacha-07); маркер ряда 1 — от port_on
					main.pilot.port_on = true
					if c[1] != null:
						main.walker.pitch = clampf(deg_to_rad(float(c[1])), -Deck.Walker.MAX_PITCH, Deck.Walker.MAX_PITCH)
					if c[2] != null:
						main.walker.yaw = wrapf(deg_to_rad(float(c[2])), -PI, PI)
			"hot":
				if c[1] <= 0.0:   # heat 0 — остудить: перегрев снят, следующие шаги без него
					main.reactor.hot = false
					main.reactor.heat = 0.0
				else:
					main.reactor.start_hot(false)
					main.reactor.heat = c[1]
			"sample":
				main.park_over_sample(c[1])
			"ship":   # корабль в точку мира и стоит (вид на дно под трещинами, #445)
				if c.size() > 4:   # курс задан — видно то же место, как бы ни шёл забег до этого
					main.helm.yaw = deg_to_rad(c[4])
					main.helm.turn = 0.0
				main.park_at(Vector3(c[1], c[2], c[3]))
				_jump = JUMP_FRAMES
			"floor":   # на нижний предел хода над рельефом по курсу — корма и нос у грунта (#1481)
				main.park_at(Vector3(main.helm.pos.x, main.helm.floor_at(main.helm.pos, main.helm.yaw), main.helm.pos.z))
				_jump = JUMP_FRAMES
			"outside":   # камера с борта стоит в точке облёта: корпус и грунт под ним снаружи (#1481)
				if c[1]:
					main.flyby.hold_at(c[2])
				else:
					main.flyby.stop()
				_set_lamp(c[1] and c[3])
			"fly":   # тестовый полёт noclip: глаз на высоте c[2] в осях корабля, наклон c[3]
				if main.walker.noclip != c[1]:
					main.toggle_noclip()
				if c[1]:
					main.walker.y = c[2]
					main.walker.pitch = deg_to_rad(c[3])
			"breach":
				if c[1] < 0:
					main.close_breach()
				else:
					main.open_breach(c[1])
			"route":   # маршрут разом и голосование у стола — как его откроет переход у 10 (#828, #824)
				main.complete_route()
				main.open_vote()
			"silt":
				if c[1]:
					main.open_silt()
				else:
					main.silt.reset()
			"drain":
				drain_left = c[1]
			"hull":
				main.vitals.hull = c[1]
				main.timeline.set_hull(main.time, c[1])   # износ из сценария — не «удар» (#692)
			"charge":
				main.vitals.energy = c[1]
			"ping":   # импульс сонара, как с поста (у площадки 08 — ритм пограничного поля, #833)
				main.ping_sonar()
			"zap":   # разряд без нажатия: дуга у окна живёт 0,22 с (Zap.WINDOW_GONE), press + переход не успевают (#2109)
				main.fire_zap()
			"song":   # песни ледокрылов приглушены постановкой (#2109, 37a): окно кадра не перекрывает строка песни
				song_mute(main, not bool(c[1]))
			"pred":   # серпохвост мимо куста огнецвета поперёк взгляда с корабля (#1401)
				pred_pass(main, c[1], c[2], c[3])
			"zamer":   # фаза «замер» #1498: хищник у корабля, свет горит (#1498: строки знака в логе тестера не было)
				_log(zamer(main, c[1], c[2]))
			"jerk":   # рывки серпохвоста по кадрам (#1753): тестер сверяет число, а не картинку
				_jerk_begin(c[1], c[2], c[3])
			"dome":   # купольник у гнезда 07 на t с клипа OpenPetal (#1350: клипов ANIM-004 в отчёте не было)
				if main.eco != null and main.eco.dome != null:
					var knew := main.lore.knows(LayerLore.PETAL07)
					main.lore.facts.erase(LayerLore.PETAL07)   # строка створки на 37a — как в первый раз (#837, отчёт 11.11 15:18)
					main.eco.dome.stage(c[1])
					_log("купольник: OpenPetal %.1f с · створка 07 %s" % [c[1], "была открыта раньше — забыта" if knew else "ещё не открыта"])
			"save":   # место для гибели (#824): как автосохранение, но только в памяти — файл прогона не пишется
				main.save.ship = SaveGame.ship_read(SaveGame.ship_snapshot(main.helm, main.vitals)) if c[1] else {}
			"wreck":   # корпус разрушен — как от удара (шторка ART-036)
				main.vitals.hull = 0.0
				main.timeline.set_hull(main.time, 0.0)   # крушение из сценария — не «удар» в хронометраже
				main.vitals.destroyed.emit()
			"back":   # системная «Назад»: пауза ART-037
				main.back_pressed()
			"tutorial":   # подсказки первого забега ART-038: с шага c[2] (обычно с первого) или убрать
				main.tutorial.reset()
				main.tutorial.on = c[1]
				main.tutorial.step = c[2] - 1
			"brief":   # брифинг прибытия TXT-001 (#827) с первого экрана: знание «прочитан» забыто, как в первом забеге
				main.arrival.on = c[1]
				main.arrival.screen = 0
				main.arrival.t = 0.0
				if c[1]:
					main.lore.facts.erase(LayerLore.BRIEF)
				_log("брифинг %s · %s" % ["вкл" if c[1] else "выкл", row3_now()])   # строка мира до плашки (#1429)
			"nests":   # диагностика 07 с нуля (#1866): реакции экипажа взводит только чтение в этом сеансе
				var n := 0
				for f in LayerLore.DIAGNOSTICS:
					if main.lore.knows(f):
						main.lore.facts.erase(f)
						n += 1
				main.reaction.forget()
				_log("гнёзда 07: забыто фактов %d, реакции экипажа с нуля" % n)
			"voice":   # голос во внутренней связи ART-040 — как событие мира EcoLink.VOICE
				main.on_eco_event(EcoLink.voice(c[1], c[2], c[3], c[4], c[5]))
			"slow":   # предложение «Экономно» ART-044 — как после нескольких секунд низких кадр/с
				main.lite_offer.force()
			"cards":   # карточки ролей у постов ART-045: с нуля (ничего не прочитано) или убрать
				main.role_card.set_read([])
				main.role_card.reset_run()
				main.role_card.on = c[1]
			"mate":
				_drop_role(clampi(c[4], 0, 3))   # роль у одного человека, как в коопе (#1162)
				var mate: Crew.Member
				if c[6]:   # за штурвалом
					mate = main.add_mate(0.0, Deck.SEAT_Z, 0.0, clampi(c[4], 0, 3), clampi(c[5], 0, 1), true)
				else:
					mate = main.add_mate(c[1], c[2], deg_to_rad(c[3]), clampi(c[4], 0, 3), clampi(c[5], 0, 1))
				if c.size() > 9:   # идёт своим вводом (Crew.Pad), свой игрок стоит
					mate.pad.move = Vector2(c[7], c[8])
					mate.pad.left = c[9]
			"act":   # последний товарищ жмёт кнопку действия (свой ввод, CrewFlow.drive)
				if main.crew.size() > 1:
					(main.crew[-1] as Crew.Member).pad.action = true
			"mate_hold":   # последний товарищ держит кнопку действия (Crew.Pad.hold — сварка, вентиль, лебёдка, сканер)
				if main.crew.size() > 1:
					(main.crew[-1] as Crew.Member).pad.hold = c[1]
			"gone":   # последний товарищ отключился, как гость сети (Main.mate_gone)
				if main.crew.size() > 1:
					main.mate_gone(main.crew[-1])
			"log":
				_log("%s | %s" % [c[1], state()])
			"quit":
				_quit_after_frames()
			"done":
				_finish()
	_step_label = step_label(script_q)   # этот кадр рисуется на этом шаге — к нему и отнесём его время
	if drain_left > 0.0:   # как присосавшийся стеклоуст: 3,2 ед./с (js/creatures.js), пока не истечёт шаг
		drain_left -= dt
		main.on_eco_event(EcoLink.drain(main.eco.world.nm("eel"), 3.2))   # имя — как у мира: до скана описательное (#1787)


## Уровень графики и то, что он поставил на деле, — в лог при старте и при каждой смене (отчёт #742: видеокарта
## 30–40 мс весь первый забег и 1–3 мс после страницы «Графика» — по логу не понять, с каким уровнем шёл забег).
func _log_graphics() -> void:
	var line := graphics_now()
	if line != graphics_seen:
		graphics_seen = line
		_log(line)


## Тень прожектора для шага `luch_ten` (#1400): цену тени на «Обычно» тестер меряет на устройстве — кадры
## до и после шага; true возвращает тень такой, как её ставит уровень графики (`Main._apply_graphics`).
static func luch_ten(m: Main, on: bool) -> void:
	if m.searchlight == null:
		return
	m.searchlight.spot.shadow_enabled = on and int(Graphics.level(m.graphics_level)["shadows"]) > 0
	m.say("тень прожектора: " + ("по графике" if on else "выкл"))


## Постановка (#2109): песни ледокрылов выкл/вкл. Выкл — отсчёт до следующей песни заморожен далеко вперёд, вкл —
## снова с первой паузы, как после reset (EcoRay.SONG_FIRST). Песня сама не ошибка: с оболочкой MOD-028 фаза мира
## сдвинулась, и скат пел в окне кадра 37a — его строка перекрывала строку створки.
static func song_mute(m: Main, off: bool) -> void:
	if m.eco == null or m.eco.rays == null:
		return
	m.eco.rays._song_cd = INF if off else EcoRay.SONG_FIRST


## Графика сейчас одной строкой: уровень `Main.graphics_level` и фактические MSAA, масштаб сцены и тени солнца.
func graphics_now() -> String:
	var vp := main.get_viewport()
	var msaa := {Viewport.MSAA_DISABLED: 0, Viewport.MSAA_2X: 2, Viewport.MSAA_4X: 4, Viewport.MSAA_8X: 8}.get(
		vp.msaa_3d, -1) as int
	var splits := 0
	if main.ocean and main.ocean.sun.shadow_enabled:
		splits = 4 if main.ocean.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS else 2
	return graphics_line(main.graphics_level, msaa, vp.scaling_3d_scale, splits,
		RenderingServer.get_video_adapter_name())


## «графика «Обычно»: MSAA 2×, масштаб 1,00, тени 2 · видеокарта Adreno 740».
static func graphics_line(level: int, msaa: int, scale: float, splits: int, adapter: String) -> String:
	var aa := "выкл" if msaa == 0 else "%d×" % msaa
	var sh := "выкл" if splits == 0 else str(splits)
	return "графика «%s»: MSAA %s, масштаб %s, тени %s · видеокарта %s" % [Graphics.NAMES[Graphics.valid(level)], aa,
		("%.2f" % scale).replace(".", ","), sh, adapter if not adapter.is_empty() else "—"]


## Шторка кат-сцены «глубже» закрыта целиком — кадр не виден игроку (issue #1204).
static func dark_trip(t: DescentTrip) -> bool:
	return t != null and t.active and t.alpha() >= 1.0


## Учесть кадр, начавшийся в момент now_us (мкс).
func _measure(now_us: int) -> void:
	if not _skip_frame and _last_us > 0:
		var ms := (now_us - _last_us) / 1000.0
		var dark := dark_trip(trip if trip else (main.trip if main else null))
		if _jump > 0 or dark:   # кадры сразу после переноса корабля и под шторкой кат-сцены — отдельно (#1013, #1204)
			if not dark:
				_jump -= 1
			jump_ms = maxf(jump_ms, ms)
			_skip_frame = false
			_last_us = now_us
			return
		if ms > worst_ms:
			worst_ms = ms
			var code := code_ms()
			worst_at = worst_note(_step_label, render_ms(), code, gpu_ms(), ms, main.clock.last_note() if main else "", pipes,
				rest_parts(_last_us, now_us, code, _draw_from_us, _post_us, _phys_us, _proc_us, _tail.us if _tail else 0,
					_tail.deferred_us if _tail else 0))   # _measure — уже в новом шаге (issue #662)
		if _settle > 0:
			_settle -= 1
		else:
			frames += 1
			frames_us += now_us - _last_us
	_skip_frame = false
	_last_us = now_us


## Точка экрана для кнопки сценария по текущей раскладке (координаты не зашиты в сценарий).
func _point(what: String, dir: Vector2) -> Vector2:
	var l := main.overlay.router.layout
	if what.begins_with("share"):   # зона строки N открытого пульта энергии — вертикальный жест доли (#2105)
		var zs := PowerScreen.zones(main.get_viewport().get_visible_rect().size, l)
		return zs[clampi(int(what.substr(5)), 0, zs.size() - 1)].get_center()
	match what:
		"pad":
			return l.pad.c + Vector2(dir.x, -dir.y).limit_length(1.0) * l.pad.r * 0.7
		"action":
			return l.action.c
		"up":
			return l.up.c
		"down":
			return l.down.c
		"light":
			return l.light.c
		"dive":   # «Погрузиться» в главном меню ART-037
			return main.main_menu.rect("dive", main.get_viewport().get_visible_rect().size).get_center()
		"brief":   # касание плашки брифинга прибытия (#827) — листает экран
			return ArrivalBrief.box(main.get_viewport().get_visible_rect().size).get_center()
		"hint_map":   # кнопка «Схема» на плашке подсказки ART-038
			return main.tutorial_panel.map_rect().get_center()
		"map_back":   # «Назад» схемы корабля ART-042
			return ShipMap.back_rect(main.get_viewport().get_visible_rect().size).get_center()
		"map":   # «Схема корабля» в паузе / меню забега ART-042
			return Pause.screen_rect("map", main.get_viewport().get_visible_rect().size, main.pause.mode).get_center()
		"resume", "new", "exit", "yes", "no":   # пауза ART-037 и её подтверждение
			return Pause.screen_rect(what, main.get_viewport().get_visible_rect().size).get_center()
		"settings":   # «Настройки» паузы или главного меню ART-037
			var size := main.get_viewport().get_visible_rect().size
			return (Pause.screen_rect("settings", size, main.pause.mode) if main.pause.open
				else MainMenu.screen_rect("settings", size)).get_center()
		"graphics":   # «Графика» в настройках ART-044
			return Settings.screen_rect("graphics", main.get_viewport().get_visible_rect().size).get_center()
		"ask":   # «Спросить код» / «Понятно» на плашке связи ART-040
			var area: Rect2 = main.comms_area()
			return Comms.button_rect(area.size).get_center() + area.position
		"lite_yes", "lite_no":   # «Да» / «Нет» предложения «Экономно» ART-044
			return LiteOffer.screen_rect(what.substr(5), main.get_viewport().get_visible_rect().size).get_center()
		"golos", "zvuk":   # «Голос» ART-041 / «Звук» (громкости шин) в настройках
			return Settings.screen_rect(what, main.get_viewport().get_visible_rect().size).get_center()
		"s0":   # страница «Настройки · Звук»: середина ползунка «Музыка» — 50 %
			return SoundPage.screen_rect(what, main.get_viewport().get_visible_rect().size).get_center()
		"v_hold", "v_voice", "v_hear", "v_mic":   # страница «Настройки · Голос» ART-041: режим, приём, микрофон
			return VoicePage.screen_rect(what, main.get_viewport().get_visible_rect().size).get_center()
		"g0", "g1", "g2", "fps":   # страница «Настройки · Графика» ART-044: уровень, «Показывать кадры/с»
			return Graphics.screen_rect(what, main.get_viewport().get_visible_rect().size).get_center()
		"lobby_new", "lobby_addr", "lobby_refresh":   # поиск забегов ART-028: «Создать забег» / «По адресу» / «Обновить»
			return Lobby.screen_rect({"lobby_new": "new", "lobby_addr": "address", "lobby_refresh": "refresh"}[what],
				main.get_viewport().get_visible_rect().size).get_center()
		"crew", "journal":   # «Экипаж» (вход сбора экипажа ART-028), «Журнал экспедиции» ART-047 в главном меню
			return main.main_menu.rect(what, main.get_viewport().get_visible_rect().size).get_center()   # с «Продолжить» — ниже
		"jprev":   # «Журнал экспедиции» ART-047: «Ранее» / «Далее», «Закрыть» карточки
			return Journal.prev_rect(main.get_viewport().get_visible_rect().size).get_center()
		"jnext":
			return Journal.next_rect(main.get_viewport().get_visible_rect().size).get_center()
		"jclose":
			return Journal.close_rect(main.get_viewport().get_visible_rect().size).get_center()
		"join", "last":
			return AddressScreen.screen_rect(what, main.get_viewport().get_visible_rect().size).get_center()
	if what.begins_with("jtab"):   # вкладка журнала «Виды» / «Узнано» (#825)
		return Journal.tab_rect(int(what.substr(4)), main.get_viewport().get_visible_rect().size).get_center()
	if what.begins_with("jlore"):   # строка вкладки «Узнано»
		return Journal.lore_rect(int(what.substr(5)), main.get_viewport().get_visible_rect().size).get_center()
	if what.begins_with("jcell"):   # ячейка сетки видов журнала ART-047
		return Journal.cell_rect(int(what.substr(5)), main.get_viewport().get_visible_rect().size).get_center()
	if what.begins_with("key"):   # клавиша экрана адреса: key0…key9, key., keydel
		var k := what.substr(3)
		for r in AddressPad.KEYS.size():
			var c: int = AddressPad.KEYS[r].find(k)
			if c >= 0:
				return AddressPad.key_rect(c, r, main.get_viewport().get_visible_rect().size).get_center()
	return main.get_viewport().get_visible_rect().get_center()


## Средние кадр/с с прошлого скриншота по своим замерам. Среднее движка — только когда своих кадров нет: оно за секунду
## считает и сам снимок (issue #281: «14b-hold-shelves» через 0,3 с после снимка — 4 к/с при худшем кадре 172 мс).
## Issue #435: после снимка, пока своих кадров нет (SETTLE_FRAMES), — -1 («—» в строке), а не среднее движка со снимком.
func fps() -> int:
	if frames < 1 or frames_us <= 0:
		return -1 if _shot_taken else roundi(Engine.get_frames_per_second())
	return roundi(frames * 1000000.0 / frames_us)


## Кадр/с для строки лога: число или «—» (сразу после снимка замера нет, issue #435).
func fps_text() -> String:
	var f := fps()
	return "—" if f < 0 else str(f)


## Состояние игры одной строкой для лога. `shot` — строка снимка: в конце тексты строк 2–3 приборов (`rows_now`).
func state(shot: bool = false) -> String:
	var h := main.helm
	return "t %.1f с · %s · свет %s · глубина %.1f м · ход %.2f м/с · курс %d° · корабль (%.1f, %.1f, %.1f) · игрок (%.2f, %.2f) · реактор %s · %s кадр/с" % [
		time, "за штурвалом" if main.pilot.seated else ("у пульта энергии" if main.at_power else "на ногах"), "вкл" if main.light_on else "выкл", h.depth(), h.speed, Status.course_deg(h.yaw),
		h.pos.x, h.pos.y, h.pos.z, main.walker.x, main.walker.z, "%s %d°%s" % [str(main.reactor.share), roundi(main.reactor.heat), " сброс" if main.reactor.scram > 0.0 else ""], fps_text()] + worst_text() + ("" if main.breach.status().is_empty() else " · " + main.breach.status()) \
		+ _run_state() + (_petal_state() if shot else "") + (" · " + rows_now() if shot else (" · " + row3_now() if main.arrival.active() else ""))


## Строки 2–3 приборов сейчас — у каждого снимка (тестер, #1350, 13.11 09:23: текст знака у логова в `32k` в кадре
## не виден — мелкий или под панелью; проверяется по логу, а не по картинке). Скрытый интерфейс — пометкой.
func rows_now() -> String:
	return row2_line(main.status_rows()[1]) + " · " + row3_now() + ("" if main.hud else " · приборы скрыты")


## «строка 2: «до дна 12 м · курс 90° · прожектор вкл»» или «строка 2: пусто».
static func row2_line(row2: Array) -> String:
	var parts := PackedStringArray()
	for p in row2:
		parts.append(str(p))
	return "строка 2: " + ("пусто" if parts.is_empty() else "«%s»" % " · ".join(parts))


## Строка 3 приборов сейчас и строки мира, которые ждут: в лог у шагов брифинга прибытия (#1429, тестер в #1350 —
## по кадрам `02r`/`02s` не понять, пришла строка мира до плашки или под ней).
func row3_now() -> String:
	return row3_line(main.status_rows()[2], main.message.next if main.message.world else "", main.world_wait)


## «строка 3: «…»» или «строка 3: пусто», дальше — строка мира в очереди приборов и отложенная до конца брифинга.
static func row3_line(row3: Array, queued: String, parked: String) -> String:
	var parts := PackedStringArray()
	for p in row3:
		parts.append(str(p))
	var out := "строка 3: " + ("пусто" if parts.is_empty() else "«%s»" % " · ".join(parts))
	if queued != "":
		out += " · в очереди: «%s»" % queued
	if parked != "":
		out += " · ждёт конца брифинга: «%s»" % parked
	return out


## Худший кадр с прошлого скриншота для строки состояния: « · худший кадр 726 мс (шаг 53 press, логика 9 мс)».
func worst_text() -> String:
	return (" · худший кадр %d мс (%s)" % [roundi(worst_ms), worst_at] if worst_ms > 0.0 else "") \
		+ (" · после прыжка %d мс" % roundi(jump_ms) if jump_ms > 0.0 else "")


## Сколько узлов и объектов живёт к снимку (issue #1156): копится ли что-то за забег — худший кадр на `09d-vote`
## растёт от прогона к прогону при малых коде и отрисовке. « · узлы 4210, объекты 18344» и « (сирот 3)», если они есть.
static func count_note(nodes: int, objects: int, orphans: int = 0) -> String:
	return " · узлы %d, объекты %d%s" % [nodes, objects, " (сирот %d)" % orphans if orphans > 0 else ""]


## Сколько рисует кадр снимка (#822): вызовы отрисовки и треугольники — бюджет уровня графики ART-044 («Обычно» ≲ 300
## вызовов, ≲ 700 тыс. треуг.) сверяем по местам на устройстве. « · вызовов 168, треуг. 291 тыс.»; нет замера — "".
static func draw_note(calls: int, prims: int) -> String:
	if calls <= 0:
		return ""
	return " · вызовов %d, треуг. %d тыс." % [calls, roundi(prims / 1000.0)]


const PARTS_FROM := 20.0   ## код дольше, мс, — пишем его части (issue #627)


## Подпись к худшему кадру: шаг, код (шаг игры `Main.step` с живым миром), отрисовка на процессоре и, если драйвер умеет
## замерять, на видеокарте, мс (issue #217, #281). Долгий код — с частями шага `StepClock.note` (issue #627):
## «код 112 мс (мир 80, виды 20), …». Код и отрисовка малы, а кадр долгий — время ушло вне шага и
## отрисовки (физика, ввод, система). Замер видеокарты движок отдаёт с запаздыванием на несколько кадров: больше самого
## кадра frame (мс) — он от другого кадра, не пишем (issue #609).
static func worst_note(step: String, draw: float, code: float = -1.0, gpu: float = 0.0, frame := INF, parts := "",
		built := PackedInt32Array(), rest := {}) -> String:
	var d := "отрисовка %d мс" % roundi(draw)
	var b := pipes_note(built)
	if not b.is_empty():
		d += " (%s)" % b
	if code >= 0.0:
		d = "код %d мс%s, %s" % [roundi(code), " (%s)" % parts if not parts.is_empty() and code >= PARTS_FROM else "", d]
	if gpu > 0.0 and gpu <= frame + 1.0:
		d += ", видеокарта %d мс" % roundi(gpu)
	var r := rest_note(frame, maxf(code, 0.0), draw, rest)
	if not r.is_empty():
		d += ", " + r
	return step + ", " + d if not step.is_empty() else d


const REST_FROM := 100.0   ## кадр от, мс, — с остатком вне кода и отрисовки, если код + отрисовка меньше половины кадра
const REST_OWN := 40.0     ## или сам остаток от, мс: `09f-deeper` 112 мс = код 21 + отрисовка 37 + 54 без виновника (#1350, 13.11)


## Остаток кадра вне кода и отрисовки по частям (#519): «вне шага 70 мс (между кадрами 60, физика 8, узлы 2)».
## Части от 1 мс, самые долгие первыми; не разложенное по меткам — «прочее». Есть «холсты_разбор» (#2223) —
## у «холстов» в скобках «отложенные» и «ожидание»: «холсты 45 (отложенные 2, ожидание 43)». Кадр короче
## `REST_FROM`, код с отрисовкой — половина кадра и больше при остатке меньше `REST_OWN`, меток нет — "".
static func rest_note(frame: float, code: float, draw: float, parts: Dictionary) -> String:
	if parts.is_empty() or frame == INF or frame < REST_FROM:
		return ""
	var rest := frame - code - draw
	if code + draw >= frame / 2.0 and rest < REST_OWN:
		return ""
	var canvas_split := str(parts.get("холсты_разбор", ""))
	var keys := parts.keys()
	keys.erase("холсты_разбор")
	keys.sort_custom(func(a, b): return parts[a] > parts[b])
	var out: Array[String] = []
	var sum := 0.0
	for k in keys:
		sum += parts[k]
		if roundi(parts[k]) >= 1:
			var entry := "%s %d" % [k, roundi(parts[k])]
			if k == "холсты" and not canvas_split.is_empty():
				entry += " (%s)" % canvas_split
			out.append(entry)
	if roundi(rest - sum) >= 1:
		out.append("прочее %d" % roundi(rest - sum))
	return "вне шага %d мс (%s)" % [roundi(rest), ", ".join(out)]


## Части остатка кадра, мс, по меткам времени, мкс (#519). Кадр — от начала шага `from_us` до начала следующего `now_us`;
## в нём код шага `code` (мс), отрисовка `pre_us`…`post_us`, затем такты физики с `phys_us` (раньше конца отрисовки —
## тактов не было) и обработка узлов с `proc_us`. «Между кадрами» — от конца отрисовки до следующего кадра: ожидание
## показа кадра и темпа (кадровая развёртка, предел кадров), события системы и ввод; «физика» — такты физики
## (`_physics_process` и физический сервер); «узлы» — `_process` вне `Main.step`; «холсты» — от конца обработки узлов
## `tail_us` (метка `Tail`) до начала отрисовки: отложенные вызовы и `_draw` панелей. Метки конца узлов нет или она
## не из этого кадра — «холстов» нет, всё до отрисовки идёт в «узлы», как раньше. Метка отложенных вызовов
## `deferred_us` (свой `call_deferred` метки) раскладывает «холсты» строкой «холсты_разбор» — «отложенные»
## (сброс очереди: `_draw` панелей и `call_deferred` кода) и «ожидание» (вход движка в отрисовку; #2223: рост
## «холстов» без дорогой перерисовки — это «ожидание», а не панели). Навигации в игре нет. Метки не по порядку
## (не тот кадр, headless без отрисовки) — {}.
static func rest_parts(from_us: int, now_us: int, code: float, pre_us: int, post_us: int, phys_us: int, proc_us: int,
		tail_us := 0, deferred_us := 0) -> Dictionary:
	if from_us <= 0 or not (from_us <= pre_us and pre_us <= post_us and post_us <= proc_us and proc_us <= now_us):
		return {}
	var ticked := phys_us > post_us and phys_us <= proc_us
	var start := phys_us if ticked else proc_us
	var split := tail_us >= from_us and tail_us <= pre_us
	var nodes_to := tail_us if split else pre_us
	var out := {"между кадрами": (start - post_us) / 1000.0, "физика": (proc_us - phys_us) / 1000.0 if ticked else 0.0,
		"узлы": maxf((nodes_to - from_us) / 1000.0 - code, 0.0) + (now_us - proc_us) / 1000.0}
	if split:
		out["холсты"] = (pre_us - tail_us) / 1000.0
		if deferred_us >= tail_us and deferred_us <= pre_us:
			out["холсты_разбор"] = "отложенные %d, ожидание %d" % [roundi((deferred_us - tail_us) / 1000.0),
				roundi((pre_us - deferred_us) / 1000.0)]
	return out


## Метка конца обработки узлов: `_process` этого узла идёт последним в дереве (`process_priority` — позже всех).
## Свой отложенный вызов ставится после всех `call_deferred`, сделанных узлами в их `_process` этого кадра, и
## исполняется в сбросе очереди того же кадра — между `us` и `deferred_us` лежат отложенные вызовы кадра (включая
## `_draw` холстов), от `deferred_us` до `frame_pre_draw` — только вход движка в отрисовку (#2223).
class Tail extends Node:
	const LAST := 1 << 30
	var us := 0
	var deferred_us := 0

	func _init() -> void:
		process_priority = LAST

	func _process(_dt: float) -> void:
		us = Time.get_ticks_usec()
		call_deferred("_mark")

	func _mark() -> void:
		deferred_us = Time.get_ticks_usec()


## Поставить метку конца обработки узлов (раз за прогон).
func watch_tail() -> void:
	if _tail == null:
		_tail = Tail.new()
		_tail.name = "Конец узлов"
		add_child(_tail)


## Сборки шейдеров кадра по видам `PIPES` для лога: «сборок шейдеров 3: поверхности 2, при отрисовке 1»; нет — "".
## «При отрисовке» — то, что прогрев не собрал заранее и кадр ждал (issue #983).
static func pipes_note(built: PackedInt32Array) -> String:
	var n := 0
	var parts: Array[String] = []
	for i in mini(built.size(), PIPES.size()):
		if built[i] > 0:
			n += built[i]
			parts.append("%s %d" % [PIPES[i][1], built[i]])
	return "" if n == 0 else "сборок шейдеров %d: %s" % [n, ", ".join(parts)]


## Отрисовка прошлого кадра, мс — того же, чьё время меряет _measure (issue #609, `draw_ms`).
func render_ms() -> float:
	return draw_ms


func _on_pre_draw() -> void:
	_draw_from_us = Time.get_ticks_usec()


func _on_physics_frame() -> void:
	if _phys_us <= _post_us:   # первый такт физики после отрисовки
		_phys_us = Time.get_ticks_usec()


func _on_process_frame() -> void:
	_proc_us = Time.get_ticks_usec()


func _on_post_draw() -> void:
	_post_us = Time.get_ticks_usec()
	if _draw_from_us > 0:
		draw_ms = (Time.get_ticks_usec() - _draw_from_us) / 1000.0
	for i in PIPES.size():   # сборки шейдеров этого кадра (issue #983)
		var t := RenderingServer.get_rendering_info(PIPES[i][0])
		pipes[i] = t - _pipes_total[i]
		_pipes_total[i] = t


## Код прошлого кадра: шаг игры `Main.step` (корабль, живой мир, виды), мс. Performance.TIME_PROCESS не годится —
## в него входит и отрисовка, и он обновляется не каждый кадр.
func code_ms() -> float:
	return main.step_ms if main != null else 0.0


## Отрисовка прошлого кадра на видеокарте, мс (0 — драйвер не замеряет).
func gpu_ms() -> float:
	if main == null or not main.is_inside_tree():
		return 0.0
	return RenderingServer.viewport_get_measured_render_time_gpu(main.get_viewport().get_viewport_rid())


## Шаг сценария, который сейчас идёт: «шаг 53 press».
static func step_label(q: QaScript) -> String:
	if q == null or q.steps.is_empty():
		return ""
	var i := mini(q.index, q.steps.size() - 1)
	return "шаг %d %s" % [i + 1, str((q.steps[i] as Dictionary).get("do", "?"))]


const PETAL_NEAR := 160.0   ## ближе этого к середине арки 07 строка снимка пишет створку гнезда, м (дальше LOD0 нет)


## Створка гнезда 07 числом (#1757): на снимке `37`/`37a` с 26 м её подъём не различить — тестер сверяет строку,
## а не картинку (как «рывки»). Берётся с узла створки модели — то, что нарисовано, а не то, что решил мир.
func _petal_state() -> String:
	var g := main.gate_view
	if g == null or Vector2(main.helm.pos.x, main.helm.pos.z).distance_to(EcoGate.CENTER) > PETAL_NEAR:
		return ""
	return petal_note(EcoDome.NEST, g.petal(EcoDome.NEST))


## « · створка гнезда 1: закрыта» / «поднята на 47° из 60°» / «открыта (60°)»; номер — как на табличке, с единицы.
static func petal_note(nest: int, k: float) -> String:
	var full := roundi(absf(rad_to_deg(GateArch.PETAL_TURN)))
	var deg := roundi(clampf(k, 0.0, 1.0) * full)
	var what := "закрыта" if deg <= 0 else ("открыта (%d°)" % full if deg >= full else "поднята на %d° из %d°" % [deg, full])
	return " · створка гнезда %d: %s" % [nest + 1, what]


## Забег в логе: спуск, маршрут, решение у голостола.
func _run_state() -> String:
	var r := main.run
	if r.route < 0 and r.depth == 0:
		return ""
	var s := " · спуск %d" % (r.depth + 1)
	if r.route >= 0:
		s += " · " + r.status(main.helm.pos.x, main.helm.pos.z)
	if main.at_vote:
		s += " · итог забега" if r.ended else " · решение у голостола"
	return s


func _shot(name: String, crop: Array = []) -> void:
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		img = main.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		_log("скриншот %s: нет картинки (headless) · %s" % [name, rows_now()])
		return
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	img.save_png("%s/%s.png" % [OUT, name])
	shots.append(name)
	_log("скриншот %s | %s" % [name, state(true) + draw_note(calls, prims) + count_note(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))])
	if not crop.is_empty():
		save_crop(img, name, crop, OUT)
	after_shot()


## Вырез рядом со снимком (`"crop"` шага shot, #1757): <имя>-krupno.png и строка в лог. В кадре снимка — он
## в худший кадр не идёт (`after_shot`).
func save_crop(img: Image, name: String, crop: Array, dir: String) -> void:
	QaScript.crop_image(img, crop).save_png("%s/%s%s.png" % [dir, name, QaScript.CROP_TAIL])
	_log(QaScript.crop_note(name, crop, Vector2i(img.get_width(), img.get_height())))


## Кадр Google Play n (ART-046): снимок как есть — kadr-n-snimok.png, собранный кадр с подписью — kadr-n.png
## (подпись рисуется одним кадром позже, `PlayCaption`; в headless — лог без картинки, как у скриншота).
func _play(n: int) -> void:
	var name := PlayFrame.file_name(n)
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		img = main.get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		_log("кадр %s: нет картинки (headless)" % name)
		return
	img.save_png("%s/%s-snimok.png" % [OUT, name])
	shots.append(name)
	_log("кадр %s «%s» | %s" % [name, PlayFrame.caption(n), state()])
	after_shot()
	composing += 1
	var cap: Image = await PlayCaption.render(self, PlayFrame.caption(n))
	PlayFrame.compose(img, cap).save_png("%s/%s.png" % [OUT, name])
	composing -= 1


## «mate» с ролью, которая уже есть у товарища: прежний уходит с палубы, новый встаёт на его место в списке
## последним (его ведут «act»/«gone»). В коопе роль у одного телефона — двух биологов в кадре не бывает (#1162).
func _drop_role(role: int) -> void:
	for m: Crew.Member in main.crew:
		if m != main.me and m.role == role:
			main.crew.erase(m)
			main.crew_view.set_members(main.crew, main.me)
			return


## «quit»: дождаться сборки кадров Google Play (подпись рисуется кадр спустя), затем итог и выход.
func _quit_after_frames() -> void:
	while composing > 0:
		await get_tree().process_frame
	_finish()
	main.get_tree().quit()


## Сброс замеров после скриншота: кадр снимка не считается совсем, следующие SETTLE_FRAMES — только в худший кадр.
func after_shot() -> void:
	worst_ms = 0.0
	jump_ms = 0.0
	worst_at = ""
	frames = 0
	frames_us = 0
	_skip_frame = true
	_settle = SETTLE_FRAMES
	_shot_taken = true


## Отметка кадра прогрева: сколько прошло с прошлой (первая — от начала сценария).
func _warm_tick(now_us: int) -> void:
	_warm_ms.append((now_us - (_warm_last_us if _warm_last_us > 0 else _warm_from_us)) / 1000)
	_warm_last_us = now_us


## Строка лога «по кадрам»: ms[0] — от запуска сценария до первого кадра прогрева (сборка сцены, не кадр), дальше —
## кадры прогрева с единицы; самый долгий — номером в конце. Так чисел кадров столько же, сколько в заголовке
## «прогрев шейдеров: N кадров» (отчёт qa/2026-10-21-2310: 15 чисел при 14 кадрах).
static func warm_line(ms: Array[int]) -> String:
	if ms.is_empty():
		return "—"
	var head := "до первого кадра %d" % ms[0]
	if ms.size() < 2:
		return head
	var worst := 1
	var parts := PackedStringArray()
	for k in range(1, ms.size()):
		parts.append(str(ms[k]))
		if ms[k] > ms[worst]:
			worst = k
	return "%s; кадры: %s; худший — кадр %d из %d" % [head, ", ".join(parts), worst, ms.size() - 1]


## Строка в лог сценария от игры (не от шага): что случилось само, между шагами.
func note(line: String) -> void:
	_log(line)


## Отложенная до конца брифинга прибытия строка мира вышла на приборы (#1429, `Main.release_world_say`).
static func released_line(text: String) -> String:
	return "отложенное сообщение выведено: «%s»" % text


func _log(line: String) -> void:
	log_lines.append(line)
	print("QA ", line)
	var f := FileAccess.open(OUT + "/log.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(log_lines) + "\n")


func _finish() -> void:
	_log("Готово | " + state())
	main.timeline.save(Time.get_datetime_string_from_system(false, true))   # хронометраж забега прогона — qa/out/zabeg.txt
	var f := FileAccess.open(OUT + "/done.txt", FileAccess.WRITE)
	if f:
		f.store_string("ok\n")


## Шаг «pred» (#1401): серпохвост n проходит мимо вершины куста огнецвета bush поперёк линии «корабль — куст»,
## в 2 м над вершиной, от −PRED_SPAN до +PRED_SPAN; away — уводит его дальше по той же линии, от 2 до 8 PRED_SPAN
## (до прохода хищник мог стоять у куста на чистке — ряд каменщиков был бы спрятан в кадре «до»). Уводит далеко:
## 180 м на скорости проверки — дольше 25 с проверки, иначе он доплывал за 5 с и возвращался к станции чистки у куста
## раньше кадра «после» (CI, PR #1419).
## Возвращает [откуда, куда] или пусто, если куста/хищника нет.
static func pred_pass(main: Main, n: int, bush: int, away := false) -> Array:
	var eco: EcoView = main.eco
	if eco == null or eco.coral == null or eco.preds == null or bush < 0 or bush >= eco.coral.bushes.size():
		return []
	var top := eco.coral.bushes[bush].top + Vector3(0, 2, 0)
	if away:
		return pred_away(eco.preds, n, top, main.helm.pos)
	var off := pred_off(top, main.helm.pos)
	if not eco.preds.pass_by(n, top - off, top + off):
		return []
	return [top - off, top + off]


## Поперёк взгляда с корабля ship на точку top, длиной PRED_SPAN.
static func pred_off(top: Vector3, ship: Vector3) -> Vector3:
	var look := Vector2(top.x - ship.x, top.z - ship.z)
	var across := Vector2(1, 0) if look.length() < 1.0 else look.normalized().orthogonal()
	return Vector3(across.x, 0, across.y) * QaScript.PRED_SPAN


## Кадр «до» и «после» (#1401): уводит от куста всех живых серпохвостов, а не только n — иначе другой, бродящий
## или охотящийся рядом, гасит куст и прячет каменщиков на кадре, и тест сценария краснеет от случая (main 1ca7c20).
## n уходит за 2·PRED_SPAN, остальные — каждый следующий ещё на PRED_SPAN дальше, все прочь от куста.
## Возвращает путь n ([] — нет такого).
static func pred_away(ps: EcoPred, n: int, top: Vector3, ship: Vector3) -> Array:
	var off := pred_off(top, ship)
	var out: Array = []
	var k := 0
	for pr in ps.all:
		if not pr.agent.alive:
			continue
		var from := top + off * (2.0 + (0.0 if pr.index == n else 1.0 + k))
		var to := from + off * 6.0
		if pr.index != n:
			k += 1
		if ps.pass_by(pr.index, from, to) and pr.index == n:
			out = [from, to]
	return out


## Шаг «zamer» (#1498): голодный серпохвост n встаёт в `EcoPred.stage_spot` у корабля, остальных — далеко,
## прожектор включается; «замер» и отход мир ведёт сам — по числам игры. Возвращает строку для лога.
static func zamer(main: Main, n: int, side: String) -> String:
	var eco: EcoView = main.eco
	if eco == null or eco.preds == null:
		return "замер: нет хищников"
	var at := EcoPred.stage_spot(main.helm.pos, main.helm.yaw, side)
	if at == Vector3.INF or not eco.preds.stage_near(n, at, main.helm.pos):
		return "замер: нет стороны «%s» или хищника %d" % [side, n]
	if not main.light_on:
		main.toggle_light()
	return "замер: хищник %d %s, %.0f м от корабля, замер %.1f с, отход %.0f с" % [n, side,
		at.distance_to(main.helm.pos), eco.preds.alert, eco.preds.alert_leave]


## Свет тестера у камеры с борта: включить (узел «Свет тестера» под камерой, светит только отмель и корпус снаружи —
## слой `OceanView.LAYER_WORLD`) или убрать.
func _set_lamp(on: bool) -> void:
	var lamp := main.flyby_cam.get_node_or_null(LAMP_NAME) as OmniLight3D   # по имени: новый прогон сценария тоже уберёт
	if on and lamp == null:
		lamp = OmniLight3D.new()
		lamp.name = LAMP_NAME
		lamp.light_energy = LAMP_ENERGY
		lamp.omni_range = LAMP_RANGE
		lamp.omni_attenuation = 0.5
		lamp.light_cull_mask = OceanView.LIT_WORLD
		lamp.shadow_enabled = false
		main.flyby_cam.add_child(lamp)
	elif not on and lamp != null:
		lamp.free()
