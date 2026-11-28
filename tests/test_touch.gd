extends TestCase
## Крестовина, раскладка и разбор касаний.

const SCREEN := Rect2(0, 0, 2400, 1080)


func test_dpad_eight_ways() -> void:
	eq(Touch.dpad(Vector2(0, -50), 100), Vector2i(0, 1), "палец вверх — вперёд")
	eq(Touch.dpad(Vector2(0, 50), 100), Vector2i(0, -1), "вниз — назад")
	eq(Touch.dpad(Vector2(50, 0), 100), Vector2i(1, 0), "вправо")
	eq(Touch.dpad(Vector2(40, -40), 100), Vector2i(1, 1), "вперёд-вправо")
	eq(Touch.dpad(Vector2(10, 5), 100), Vector2i.ZERO, "центр — стоп")


func test_layout_inside_screen_without_overlaps() -> void:
	for safe in [SCREEN, Rect2(0, 0, 1280, 720), Rect2(90, 0, 2220, 1080)]:
		var l := Touch.Layout.new()
		l.compute(safe)
		var all := [l.pad, l.action, l.up, l.down, l.light]
		for c in all:
			ok(safe.has_point(c.c - Vector2(c.r, c.r)) and safe.has_point(c.c + Vector2(c.r, c.r) - Vector2(0.01, 0.01)),
				"круг внутри экрана %s" % str(safe))
		for i in all.size():
			for j in range(i + 1, all.size()):
				ok(all[i].c.distance_to(all[j].c) > all[i].r + all[j].r, "органы %d и %d не пересекаются" % [i, j])
		ok(l.pad.c.x < safe.get_center().x and l.action.c.x > safe.get_center().x, "крестовина слева, кнопка справа")


func test_fingers_work_together() -> void:
	var r := Touch.Router.new()
	r.layout.compute(SCREEN)
	r.begin(1, r.layout.pad.c + Vector2(0, -r.layout.pad.r * 0.7))
	r.begin(2, r.layout.action.c)
	r.begin(3, Vector2(1200, 400))
	r.moved(3, Vector2(1230, 390))
	eq(r.move, Vector2i(0, 1), "идём вперёд")
	ok(r.action_down and r.action_pressed, "кнопка нажата")
	eq(r.look, Vector2(30, -10), "свайп обзора")
	r.end_frame()
	ok(not r.action_pressed and r.action_down, "нажатие одно, удержание остаётся")
	r.end(1)
	eq(r.move, Vector2i.ZERO, "отпустили крестовину — стоп")
	r.end(2)
	ok(not r.action_down, "отпустили кнопку")


func test_pad_finger_can_leave_pad() -> void:
	var r := Touch.Router.new()
	r.layout.compute(SCREEN)
	r.begin(1, r.layout.pad.c)
	r.moved(1, r.layout.pad.c + Vector2(r.layout.pad.r * 3, 0))
	eq(r.move, Vector2i(1, 0), "за краем крестовины всё ещё вправо")


func test_pilot_buttons_only_at_helm() -> void:
	var r := Touch.Router.new()
	r.layout.compute(SCREEN)
	r.begin(1, r.layout.up.c)
	eq(r.vert(), 0, "не за штурвалом — это свайп")
	r.clear()
	r.pilot_buttons = true
	r.begin(1, r.layout.up.c)
	eq(r.vert(), 1, "всплыть")
	r.end(1)
	r.begin(2, r.layout.down.c)
	eq(r.vert(), -1, "вниз")
	r.begin(3, r.layout.light.c)
	ok(r.light_pressed, "свет")


func test_pilot_labels_not_smaller_than_12sp() -> void:
	# #1918: подписи «Свет», «Всплыть», «Вниз» — не мельче 0,03 короткой стороны и внутри круга с полями
	var font := ThemeDB.fallback_font
	for safe: Rect2 in [Rect2(0, 0, 1600, 720), Rect2(0, 0, 1280, 720), Rect2(0, 0, 2400, 1080),
			Rect2(80, 0, 1520, 720), Rect2(0, 0, 1600, 1200)]:  # короткая сторона в игре не меньше 720 (растяжение expand)
		var l := Touch.Layout.new()
		l.compute(safe)
		var s := minf(safe.size.x, safe.size.y)
		near(l.side, s, 1e-6, "короткая сторона безопасной области")
		for b in [[l.light, Searchlight.button_label(true), Touch.Layout.LIGHT_LABEL],
				[l.up, "Всплыть", Touch.Layout.LIFT_LABEL], [l.down, "Вниз", Touch.Layout.LIFT_LABEL]]:
			var c: Touch.Circle = b[0]
			var px := l.label_px(c, b[2])
			ok(px >= s * Touch.Layout.LABEL_MIN, "«%s» при %s: кегль %d не мельче предела" % [b[1], safe.size, px])
			ok(px >= c.r * float(b[2]) - 1e-4, "«%s»: и не мельче доли радиуса" % b[1])
			var w := font.get_string_size(b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			ok(w <= c.r * 2.0 - 12.0 * s / 720.0, "«%s» при %s: ширина %.1f внутри круга с полями" % [b[1], safe.size, w])
			ok(w <= l.label_room(c) + 1e-4, "то же — через label_room")
	var l720 := Touch.Layout.new()
	l720.compute(SCREEN)
	ok(l720.label_px(l720.light, Touch.Layout.LIGHT_LABEL) > int(l720.light.r * 0.3), "«Свет» крупнее прежнего")


func test_light_label_is_one_word() -> void:
	eq(Searchlight.button_label(true), "Свет", "горит — «Свет»")
	eq(Searchlight.button_label(false), Searchlight.button_label(true), "погашен — та же подпись, состояние видно формой")
	var src := FileAccess.get_file_as_string("res://scripts/game/touch_overlay.gd")
	eq(src.count("l.label_px("), 2, "кегль подписей пилота рисовалка берёт из Touch.Layout.label_px")
	ok(not src.contains("c.r * 0.36") and not src.contains("l.light.r * 0.3"), "прежних мелких кеглей нет")


## #2105: вертикальный жест долей пульта — роутер с зонами строк открытого пульта (2400×1080, s = 1).
func _power_router() -> Array:   # [Router, зоны]
	var r := Touch.Router.new()
	r.layout.compute(SCREEN)
	r.power_zones = PowerScreen.zones(SCREEN.size, r.layout)
	return [r, r.power_zones]


## Зоны жеста — пять строк панели вплотную, от `PowerScreen.box` (спека UX #2105: 682×64 при 2400×1080).
func test_power_gesture_zones() -> void:
	var l := Touch.Layout.new()
	l.compute(SCREEN)
	var b := PowerScreen.box(SCREEN.size, l)
	var s := PowerScreen.k(b)
	var z := PowerScreen.zones(SCREEN.size, l)
	eq(z.size(), Reactor.Sys.size(), "зон — по числу систем")
	for i in z.size():
		near(z[i].position.x, b.position.x + 9.0 * s, 1e-3, "левый край зоны %d" % i)
		near(z[i].end.x, b.position.x + (PowerScreen.W - 9.0) * s, 1e-3, "правый край зоны %d" % i)
		near(z[i].position.y, b.position.y + PowerScreen.row_top(i) * s, 1e-3, "верх зоны %d — верх строки" % i)
		near(z[i].size.y, PowerScreen.ROW_STEP * s, 1e-3, "зоны вплотную (шаг ROW_STEP)")
		if i > 0:
			near(z[i].position.y, z[i - 1].end.y, 1e-3, "мёртвых полос между строками нет")
	near(z[0].size.x, 682.0, 1.0, "спека UX: 682 px при 2400×1080")
	near(z[0].size.y, 64.0, 1.0, "спека UX: 64 px")
	var l720 := Touch.Layout.new()
	l720.compute(Rect2(0, 0, 1600, 720))
	var z720 := PowerScreen.zones(Vector2(1600, 720), l720)
	near(z720[0].size.x, 455.0, 1.0, "спека UX: 455 px при 1600×720")
	near(z720[0].size.y, 43.0, 1.0, "спека UX: 43 px")


## Касание в зоне строки — захват жеста (рамка переходит сразу), палец жеста не крутит взгляд;
## шапка панели и низ — вне зон, там обзор.
func test_power_gesture_grab_not_look() -> void:
	var p := _power_router()
	var r: Touch.Router = p[0]
	var z: Array = p[1]
	r.begin(1, z[2].get_center())
	eq(r.power_sel, 2, "касание в зоне строки 2 — рамка на неё")
	ok(r.power_grabbed, "захват — событие этого кадра")
	r.moved(1, z[2].get_center() + Vector2(30, 40))
	eq(r.look, Vector2.ZERO, "палец жеста не попадает в look")
	r.end_frame()
	ok(not r.power_grabbed, "захват сброшен в конце кадра")
	var b := PowerScreen.box(SCREEN.size, r.layout)
	r.begin(2, Vector2(b.get_center().x, b.position.y + 20.0))   # шапка панели — выше первой зоны
	eq(r.power_sel, 2, "жест первого пальца жив")
	r.moved(2, Vector2(1200, 500))
	eq(r.look, Vector2(1200, 500) - Vector2(b.get_center().x, b.position.y + 20.0), "шапка крутит обзор")


## Ведение жеста: вверх — больше, вниз — меньше; 4s px на единицу (полный ход 0→60 = 240s px);
## округление к шагу 5, предел 60 и свободные единицы — Reactor.set_share, как у крестовины.
func test_power_gesture_drag() -> void:
	var p := _power_router()
	var r: Touch.Router = p[0]
	var z: Array = p[1]
	var re := Reactor.new()
	var con := Reactor.Console.new()
	var s := PowerScreen.k(PowerScreen.box(SCREEN.size, r.layout))
	near(s, 1.0, 1e-6, "при 2400×1080 масштаб 1 — 4 px на единицу доли")
	re.set_share(1, 0)
	re.set_share(2, 0)
	re.set_share(3, 0)   # доли [30, 0, 0, 0, 10]: свободных 60 единиц — жесту есть куда разойтись
	r.begin(1, z[0].get_center())   # «Двигатели», доля 30
	con.gesture_grab(re, r.power_sel)
	eq(con.sel, 0, "рамка консоли на строке пальца")
	r.moved(1, z[0].get_center() + Vector2(0, 80))   # вниз 80 px = −20 ед
	con.gesture_drag(re, r.power_dy, PowerScreen.DRAG_PX * s)
	eq(re.share[0], 10, "вниз — меньше: 30 → 10 (4 px/ед)")
	r.moved(1, z[0].get_center() + Vector2(0, 14))   # dy = +14 px от касания: 30 − 3,5 = 26,5
	con.gesture_drag(re, r.power_dy, PowerScreen.DRAG_PX * s)
	eq(re.share[0], 25, "округление к шагу 5: 26,5 → 25")
	r.moved(1, z[0].get_center() + Vector2(0, -80))  # dy = −80 px: 30 + 20 = 50
	var d := con.gesture_drag(re, r.power_dy, PowerScreen.DRAG_PX * s)
	eq(re.share[0], 50, "вверх — больше: 30 + 20")
	eq(d, 25, "изменение доли возвращается, как у nav (для звука)")
	eq(re.share[4], 10, "другие строки не тронуты")
	r.moved(1, z[0].get_center() + Vector2(0, -400))   # dy = −400: 30 + 100 → предел
	con.gesture_drag(re, r.power_dy, PowerScreen.DRAG_PX * s)
	eq(re.share[0], 60, "предел доли 60 держит жест")
	r.end(1)
	ok(r.power_sel >= 0, "отпустили — хвост кадра ещё ждёт шага игры (#2162)")
	r.end_frame()
	eq(r.power_sel, -1, "в конце кадра жест кончился")
	# свободные единицы: сумма долей 100 (умолчание) — без снятия с другой строки вверх не дать
	var re2 := Reactor.new()
	con.gesture_grab(re2, 0)
	con.gesture_drag(re2, -400.0, PowerScreen.DRAG_PX * s)
	eq(re2.share[0], 30, "свободных единиц нет — доля не поднялась (как у крестовины)")
	re2.set_share(1, 0)   # освободили 20
	con.gesture_grab(re2, 0)
	con.gesture_drag(re2, -400.0, PowerScreen.DRAG_PX * s)
	eq(re2.share[0], 50, "освобождённые единицы можно взять жестом")


## Палец можно вести за край зоны и панели — жест жив, пока палец на экране; второй палец в зоне жест не крадёт.
func test_power_gesture_past_edge_and_second_finger() -> void:
	var p := _power_router()
	var r: Touch.Router = p[0]
	var z: Array = p[1]
	r.begin(1, z[3].get_center())
	r.moved(1, Vector2(40, 40))   # далеко за левым краем панели и выше её
	eq(r.power_sel, 3, "палец за краем зоны и панели — жест жив")
	near(r.power_dy, 40.0 - z[3].get_center().y, 1e-3, "сдвиг копится")
	eq(r.look, Vector2.ZERO, "и не попадает в обзор")
	r.begin(2, z[1].get_center())   # второй палец в другой зоне
	r.moved(2, z[1].get_center() + Vector2(0, 55))
	eq(r.power_sel, 3, "второй палец в зоне жест не крадёт")
	near(r.power_dy, 40.0 - z[3].get_center().y, 1e-3, "его сдвиг не считается")
	eq(r.look, Vector2.ZERO, "и он не крутит взгляд")
	r.end(1)
	r.end_frame()
	eq(r.power_sel, -1, "отпустили палец жеста — жест кончился")
	r.moved(2, z[1].get_center() + Vector2(0, 99))
	near(r.power_dy, 0.0, 1e-3, "оставшийся палец жест не продолжает")


## #2162: ведение и отпускание в одной пачке ввода — хвост жеста не теряется: роутер держит sel/dy
## до шага игры (сброс — end_frame); без этого шаг видел уже обнулённый жест (баг тестера 28.11).
func test_power_gesture_tail_kept_in_release_frame() -> void:
	var p := _power_router()
	var r: Touch.Router = p[0]
	var z: Array = p[1]
	r.begin(1, z[1].get_center())
	r.moved(1, z[1].get_center() + Vector2(0, 30))
	r.moved(1, z[1].get_center() + Vector2(0, 80))
	r.end(1)   # последние 50 px и отпускание — в одной пачке ввода
	eq(r.power_sel, 1, "строка жеста держится до шага игры")
	near(r.power_dy, 80.0, 1e-3, "весь сдвиг с момента касания сохранён")
	ok(r.power_released, "кадр несёт отпускание")
	r.end_frame()
	eq(r.power_sel, -1, "после кадра жеста нет")
	near(r.power_dy, 0.0, 1e-3, "сдвиг сброшен")
	ok(not r.power_released, "отпускание отработано")


## #2162: флик короче кадра (касание, ведение и отпускание до одного шага игры) меняет долю полностью —
## как свайп сценария 08b-power-zhest на тике с большим dt. Шаг имитирует Main._step_input у пульта.
func test_power_gesture_flick_one_frame() -> void:
	var p := _power_router()
	var r: Touch.Router = p[0]
	var z: Array = p[1]
	var re := Reactor.new()   # доли по умолчанию [30, 20, 25, 15, 10]: «Сонар» (строка 1) = 20
	var con := Reactor.Console.new()
	var s := PowerScreen.k(PowerScreen.box(SCREEN.size, r.layout))
	r.begin(1, z[1].get_center())
	r.moved(1, z[1].get_center() + Vector2(0, 80))
	r.end(1)   # весь флик — до единого шага игры
	if r.power_grabbed and r.power_sel >= 0:
		con.gesture_grab(re, r.power_sel)
	if r.power_sel >= 0:
		con.gesture_drag(re, r.power_dy, PowerScreen.DRAG_PX * s)
	r.end_frame()
	eq(re.share[1], 0, "флик вниз 80 px снял всю долю: 20 → 0 («ВЫКЛ.»)")
	eq(con.sel, 1, "рамка на строке пальца")
	r.begin(2, z[1].get_center())
	r.moved(2, z[1].get_center() - Vector2(0, 80))
	r.end(2)
	if r.power_grabbed and r.power_sel >= 0:
		con.gesture_grab(re, r.power_sel)
	if r.power_sel >= 0:
		con.gesture_drag(re, r.power_dy, PowerScreen.DRAG_PX * s)
	r.end_frame()
	eq(re.share[1], 20, "флик вверх вернул долю: 0 → 20 (свободных 20 хватает)")


## Приоритет разбора (#2105): крестовина, кнопка действия, noclip — раньше зон; зоны — раньше блоков UI и обзора.
func test_power_gesture_priority() -> void:
	var p := _power_router()
	var r: Touch.Router = p[0]
	var z: Array = p[1]
	r.power_zones.append(Rect2(r.layout.pad.c - Vector2(20, 20), Vector2(40, 40)))   # зона поверх крестовины
	r.blocks = [z[4]]   # блок UI поверх зоны строки 4
	r.begin(1, r.layout.pad.c)
	r.moved(1, r.layout.pad.c + Vector2(0, -50))
	eq(r.move, Vector2i(0, 1), "крестовина важнее зоны пульта")
	eq(r.power_sel, -1, "жеста нет")
	r.end(1)
	r.begin(2, z[4].get_center())
	eq(r.power_sel, 4, "зона строки важнее блока UI")
	r.end(2)
	r.end_frame()   # хвост кадра отпускания отработан (#2162)
	r.begin(3, Vector2(1200, 300))   # вне зон и блоков — обзор
	r.moved(3, Vector2(1210, 290))
	eq(r.power_sel, -1, "обзор — не жест")
	eq(r.look, Vector2(10, -10), "свайп обзора работает")
	r.clear()
	eq(r.power_sel, -1, "clear сбрасывает жест")
