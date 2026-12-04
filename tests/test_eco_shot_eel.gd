extends TestCase
## Ключ `tools/shot.gd eel=` (встройка MOD-025, #2107; force и удержание корабля — #2109): бросок из логова
## форсируется без вероятности 0,5/с и корабль держится в точке против течения — кадр «стеклоуст у стекла»
## воспроизводим, а не везучим раскладом (03.12 корабль сносило из круга броска раньше срабатывания).

const ShotSetup := preload("res://tools/shot_setup.gd")


## eel=1 — штатное логово (без вероятности стеклоуст сидит); eel=force — бросок начат сразу, как штатный
## триггер `EcoEel._look_around` (TO_SHIP на TO_SHIP_TIME), но без броска кубика.
func test_force_starts_throw() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(2)
	var ee: EcoEel = main.eco.eels
	ShotSetup.apply(main, {"eel": "1", "eel_t": "0"})
	eq(ee.eels[0].mode, EcoEel.Mode.HIDE, "eel=1 — без форса стеклоуст в логове")
	ShotSetup.apply(main, {"eel": "force", "eel_t": "0"})
	var e := ee.eels[0]
	eq(e.mode, EcoEel.Mode.TO_SHIP, "force — бросок начат без вероятности")
	near(e.timer, EcoEel.TO_SHIP_TIME, 1e-3, "на пути к носу — TO_SHIP_TIME")
	main.queue_free()
	await frames(1)


## force за eel_t доходит до стекла и присасывается (путь ~2 с при таймере 6 с), корабль всё это время
## в поставленной точке — течение его не уносит.
func test_force_latches_and_holds_ship() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(2)
	var ee: EcoEel = main.eco.eels
	var e := ee.eels[0]
	# постановка паркует корабль носом в точку у логова (#2210): helm отступает назад на FRONT
	var nose_at: Vector3 = e.lair + e.out * 15.0 + Vector3(0, 6, 0)
	var yaw := atan2(-(e.lair.x - nose_at.x), -(e.lair.z - nose_at.z))
	var ship_at: Vector3 = nose_at - EcoEel.FRONT.rotated(Vector3.UP, yaw)
	ShotSetup.apply(main, {"eel": "force", "eel_t": "14"})
	ok(ee.latched == e and e.mode == EcoEel.Mode.LATCHED, "стеклоуст присосался за eel_t: %s" % EcoEel.Mode.keys()[e.mode])
	near(main.helm.pos.distance_to(ship_at), 0.0, 0.05, "корабль держался в точке против течения")
	main.queue_free()
	await frames(1)
