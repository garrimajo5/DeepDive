extends SceneTree
## Зонд #2109: ледяная моль у порта MOD-028 — корабль у колодца 05, носом к облакам,
## прожектор горит (штатно, light_on). Постановка — как в test_lands_on_glass_from_beam:
## 30 м восточнее колодца, нос на запад, 90 с симуляции (посадка ≤3 рачка/с, сидят 25–45 с).
## Корабль держится на месте перестановкой (течение). Кадры:
## .shots/2109-mol-kreslo.png — из штатного кресла пилота (обзор через порт модели);
## .shots/2109-mol-snaruzhi.png — снаружи: точки контакта на видимой поверхности стекла.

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
	var well: Vector2 = LayerMap.xz("05")
	var ship_at := Vector3(well.x + 30.0, -6.0, well.y)
	var yaw := PI / 2.0   # нос на запад, к облакам моли (EcoMoth.WELL)
	main.helm.yaw = yaw
	main.helm.turn = 0.0
	main.park_at(ship_at)
	main.light_on = true
	var sw: EcoMoth.Swarm = main.eco.moth.swarm
	var dt := 0.1   # шаг как в test_eco_moth (_run): рой шагает с dt корабля
	var max_glass := 0
	for i in 600:   # 60 с: посадка ≤3 рачка/с из луча — стекло успеет набраться
		main.step(dt)
		main.park_at(ship_at)   # держим точку против течения
		main.helm.yaw = yaw
		main.light_on = true
		max_glass = maxi(max_glass, sw.on_glass)
		if i % 150 == 0:
			print("t=%d с: на стекле %d" % [i / 10, sw.on_glass])
	print("ИТОГ: на стекле %d, максимум %d (стекло z=%.2f)" % [sw.on_glass, max_glass, HullPlan.NOSE_CUT - EcoMoth.GLASS_OUT])
	# --- кадр 1: из штатного кресла пилота
	main.sit_at_helm()
	main.step(0.0)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(".shots/2109-mol-kreslo.png")
	print("SHOT .shots/2109-mol-kreslo.png")
	# --- кадр 1б: из кресла, взгляд к левому краю стекла (моль сидит по краям — сдвиг x=±4.2·|u|^EDGE_POW)
	main.walker.yaw = deg_to_rad(35.0)
	main.walker.pitch = deg_to_rad(-8.0)
	main.step(0.0)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(".shots/2109-mol-kreslo-vbok.png")
	print("SHOT .shots/2109-mol-kreslo-vbok.png")
	# --- кадр 2: снаружи, сбоку-спереди стекла (точки контакта на видимой поверхности)
	var nose := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var side := Vector3(cos(yaw), 0.0, -sin(yaw))
	var glass_c: Vector3 = ship_at + nose * 13.95 + Vector3(0, 1.75, 0)
	var kc := Camera3D.new()
	kc.fov = 45.0
	kc.far = 400.0
	main.add_child(kc)
	kc.global_position = ShotSetup.cam_above(glass_c + nose * 3.0 + side * 1.2 + Vector3(0, 0.2, 0))
	kc.look_at(glass_c)
	kc.make_current()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(".shots/2109-mol-snaruzhi.png")
	print("SHOT .shots/2109-mol-snaruzhi.png")
	quit(0)
