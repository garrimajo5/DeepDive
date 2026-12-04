extends SceneTree
## Зонд #2109: серия у 37b со «Штурвала» — из кресла рулевого (не стоя у окна, как 41…41c).
## Стоянка из сценария: центр (−76,9; −215,5), глубина 59,5 м, курс −63° — нос на гнездо 1.
## Эпизод купольника форсирован шагом dome (как QaRunner): stage(t) + забыть PETAL07.
## Кадры: захват (t=0), подъём (t≈2,5), уходит (Swim, t≈7) — все из кресла, взгляд вниз −14°;
## затем отход задним ходом (крестовина вниз, router.move.y=−1) с доворотом кормы к оси жёлоба
## (точка (0; 36,3) из tools/gate_pass.gd STAND_TURN): кадр начала отхода (~4 с, «ХОД −2,5»)
## и кадр у оси жёлоба. Корабль в фазах эпизода возвращается на стоянку — течение не сдвигает ракурс.

const ShotSetup := preload("res://tools/shot_setup.gd")

var main: Node
var ship_at := Vector3(-76.9, -59.5, -215.5)
var stand_yaw := deg_to_rad(-63.0)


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


## Постановка кадра эпизода: корабль на стоянку, клип OpenPetal на t с, 0,3 с — и снимок.
func _dome_shot(t: float, file: String) -> void:
	main.park_at(ship_at)
	main.helm.yaw = stand_yaw
	main.lore.facts.erase(LayerLore.PETAL07)
	main.eco.dome.stage(t)
	for i in 3:
		main.step(0.1)
	main.step(0.0)
	var kc := get_root().get_camera_3d()   # камера игрока (кресло) — уже текущая
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(file)
	print("SHOT ", file)


func _go() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	while main.has_method("warming") and main.warming():
		await process_frame
	main.helm.yaw = stand_yaw
	main.helm.turn = 0.0
	main.park_at(ship_at)
	main.light_on = true
	for i in 10:   # мир просыпается у стоянки
		main.step(0.1)
		main.park_at(ship_at)
	main.sit_at_helm()
	main.walker.yaw = 0.0
	main.walker.pitch = deg_to_rad(-14.0)
	print("пилот сел: кресло z=%.2f, взгляд −14°" % Deck.SEAT_Z)
	await _dome_shot(0.0, ".shots/2109-37b-zahvat.png")
	await _dome_shot(2.5, ".shots/2109-37b-podem.png")
	await _dome_shot(7.0, ".shots/2109-37b-uhodit.png")
	# --- отход задним ходом до оси жёлоба (корма к (0; 36,3))
	var target := Vector2(0.0, 36.3)
	var rt: Touch.Router = main.overlay.router
	var dt := 0.1
	var shot_start := false
	for i in 700:   # до 70 с
		var to: Vector2 = target - Vector2(main.helm.pos.x, main.helm.pos.z)
		var yaw_t := atan2(to.x, to.y)   # корма к цели: (sin yaw, cos yaw) вдоль to
		var err := wrapf(yaw_t - main.helm.yaw, -PI, PI)
		rt.move = Vector2i(clampi(-int(roundf(err * 2.0)), -1, 1), -1)   # задний ход; in_turn=+1 — вправо (yaw↓)
		main.step(dt)
		if not shot_start and i * dt >= 4.0:
			shot_start = true
			main.step(0.0)
			for k in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(".shots/2109-37b-othod-start.png")
			print("SHOT .shots/2109-37b-othod-start.png  ход %.1f м/с, поз (%0.1f; %0.1f)" % [
				main.helm.speed, main.helm.pos.x, main.helm.pos.z])
		if to.length() < 6.0:
			print("ось жёлоба за %.1f с: (%0.1f; %0.1f), курс %.0f°" % [
				i * dt, main.helm.pos.x, main.helm.pos.z, rad_to_deg(main.helm.yaw)])
			break
	rt.move = Vector2i.ZERO
	main.step(0.0)
	for k in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(".shots/2109-37b-othod-os.png")
	print("SHOT .shots/2109-37b-othod-os.png")
	quit(0)
