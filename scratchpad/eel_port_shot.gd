extends SceneTree
## Зонд #2109: стеклоуст у порта MOD-028 — форсирован ТОЛЬКО триггер выхода (TO_SHIP),
## подход к носу и захват — штатные (_latch). Корабль держится на месте перестановкой
## (течение за 20+ с уносило его из круга броска, вероятность 0,5/с не успевала).
## Кадры: .shots/2109-eel-port.png (из кресла, «у порта») и .shots/2109-eel-snaruži.png (снаружи сбоку).

const ShotSetup := preload("res://tools/shot_setup.gd")

func _initialize() -> void:
	SaveGame.default_path = ""
	AddressScreen.default_path = ""
	Settings.default_path = ""
	RunTimeline.default_path = ""
	Main.intro = false
	Main.menu = false
	Main.hints = false
	Main.offer = false
	_go.call_deferred()


func _go() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	while main.has_method("warming") and main.warming():
		await process_frame
	var ee: EcoEel = main.eco.eels
	var e := ee.eels[0]
	var ship_at: Vector3 = e.lair + e.out * 20.0 + Vector3(0, 6, 0)
	var yaw := atan2(e.lair.x - ship_at.x, e.lair.z - ship_at.z)
	main.helm.yaw = yaw
	main.helm.turn = 0.0
	main.park_at(ship_at)
	# форс триггера: дальше всё штатно (подход 10 м/с, захват _latch, утечка)
	e.cd = 0.0
	ee._set_mode(e, EcoEel.Mode.TO_SHIP)
	e.timer = EcoEel.TO_SHIP_TIME
	main.eco.world.hold_threat(e)
	var dt := 1.0 / 30.0
	var latched_t := -1.0
	for i in 30 * 30:
		main.step(dt)
		main.park_at(ship_at)   # держим точку против течения
		main.helm.yaw = yaw
		if latched_t < 0.0 and ee.latched != null:
			latched_t = i * dt
		if latched_t > 0.0 and i * dt > latched_t + 2.0:
			break
	var head: Vector3 = e.segs[0]
	print("eel: режим %s, захват на %.1f с, голова (%.1f; %.1f; %.1f), стекло модели z=-13.89" % [
		EcoEel.Mode.keys()[e.mode], latched_t, head.x, head.y, head.z])
	# --- кадр 1: из кресла, «у порта»
	main.sit_at_helm()
	main.port_lean_on()
	main.step(0.0)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(".shots/2109-eel-port.png")
	print("SHOT .shots/2109-eel-port.png")
	# --- кадр 2: снаружи стекла сбоку (как ключ eel=)
	var mid := (head + e.segs[EcoEel.SEGS - 1]) / 2.0
	var kc := Camera3D.new()
	kc.fov = Deck.FOV
	kc.far = 400.0
	main.add_child(kc)
	kc.global_position = ShotSetup.cam_above(mid - e.face * 3.5 + Vector3(0, 1.2, 0))
	kc.look_at(mid)
	kc.make_current()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(".shots/2109-eel-snaruži.png")
	print("SHOT .shots/2109-eel-snaruži.png")
	quit(0)
