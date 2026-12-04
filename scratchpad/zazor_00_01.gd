extends SceneTree
## Зонд #2109: минимальный зазор полного корпуса до грунта на маршруте 00 → 01 (просьба уровней 01.12).
## След штатного хода: полный вперёд (крестовина вверх), курс — автодоворот на очередную точку оси ложбины
## (0;95) → (4;80) → (20;23) → (33;−22) → (40;−50), глубина — линейный профиль 30 → 42 м (отметки мест 00 и 01);
## где ложбина давит, нижний предел хода (`Helm.floor_at`, CLEARANCE 6) сам не даёт опуститься — как в игре.
## Зазор — min по точкам днища `Helm.Ship.foot()` до грунта (`helm.ground`, учитывает оползень), каждый шаг.
## Отдельно минимум на входе в ложбину ((4;80) → (20;23)) и на выходе ((33;−22) → (40;−50)).

var main: Node
## Ось ложбины и профиль глубины (отметки мест из LayerMap: 00 — 30 м, 01 — 42 м).
var axis := [Vector2(0, 95), Vector2(4, 80), Vector2(20, 23), Vector2(33, -22), Vector2(40, -50)]
var seg_len := PackedFloat32Array()
var total := 0.0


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
	for i in axis.size() - 1:
		var l: float = axis[i].distance_to(axis[i + 1])
		seg_len.append(l)
		total += l
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	while main.has_method("warming") and main.warming():
		await process_frame
	main.helm.yaw = atan2(-(axis[1].x - axis[0].x), -(axis[1].y - axis[0].y))
	main.park_at(Vector3(axis[0].x, -30.0, axis[0].y))
	main.sit_at_helm()
	var foot := Helm.Ship.foot()
	print("точек днища: %d, киль %.2f, маршрут %.0f м" % [foot.size(), Helm.Ship.bottom(), total])
	var rt: Touch.Router = main.overlay.router
	var dt := 0.1
	var wp := 1             # очередная точка оси
	var done := 0.0         # пройдено по оси, м
	var min_gap := 1e9
	var min_at := Vector2.ZERO
	var min_seg := [1e9, 1e9, 1e9, 1e9]   # по сегментам оси
	var min_seg_at := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var last_log := -10.0
	for i in 3000:   # до 300 с
		var p: Vector3 = main.helm.pos
		var to: Vector2 = axis[wp] - Vector2(p.x, p.z)
		if to.length() < 4.0 and wp < axis.size() - 1:
			wp += 1
			to = axis[wp] - Vector2(p.x, p.z)
		var yaw_t := atan2(-to.x, -to.y)   # нос к цели
		var err := wrapf(yaw_t - main.helm.yaw, -PI, PI)
		rt.move = Vector2i(clampi(-int(roundf(err * 3.0)), -1, 1), 1)   # полный вперёд; in_turn=+1 — вправо (yaw↓)
		# профиль глубины: 30 → 42 м по пройденной доле оси
		var depth_t := lerpf(30.0, 42.0, clampf(done / total, 0.0, 1.0))
		var dd: float = main.helm.depth()
		if dd < depth_t - 0.4:
			rt._fingers[900] = [Touch.Router.Role.DOWN, Vector2.ZERO, Vector2.ZERO]
		elif dd > depth_t + 0.4:
			rt._fingers[900] = [Touch.Router.Role.UP, Vector2.ZERO, Vector2.ZERO]
		else:
			rt._fingers.erase(900)
		var prev := Vector2(p.x, p.z)
		main.step(dt)
		var np: Vector3 = main.helm.pos
		var step_l := (Vector2(np.x, np.z) - prev).length()
		if step_l < 3.0:   # толчки столкновения — не прогресс по оси
			done += step_l
		# зазор по точкам днища
		var c := cos(main.helm.yaw)
		var sn := sin(main.helm.yaw)
		var gap_min := 1e9
		var gap_at := Vector2.ZERO
		for q: Vector3 in foot:
			var wx: float = np.x + q.x * c + q.z * sn
			var wz: float = np.z - q.x * sn + q.z * c
			var gap: float = np.y + q.y - float(main.helm.ground.call(wx, wz))
			if gap < gap_min:
				gap_min = gap
				gap_at = Vector2(wx, wz)
		if gap_min < min_gap:
			min_gap = gap_min
			min_at = gap_at
		var seg := wp - 1
		if gap_min < min_seg[seg]:
			min_seg[seg] = gap_min
			min_seg_at[seg] = gap_at
		if done - last_log >= 20.0:
			last_log = done
			print("пройдено %.0f м: поз (%.0f; %.0f), глубина %.1f (цель %.1f), зазор здесь %.2f м" % [
				done, np.x, np.z, main.helm.depth(), depth_t, gap_min])
		if wp == axis.size() - 1 and to.length() < 5.0:
			print("место 01 за %.0f с" % [i * dt])
			break
	print("=== ЗАЗОР 00 → 01: минимум %.2f м у (%.0f; %.0f)" % [min_gap, min_at.x, min_at.y])
	print("вход в ложбину ((4;80)→(20;23)): мин. %.2f м у (%.0f; %.0f)" % [min_seg[1], min_seg_at[1].x, min_seg_at[1].y])
	print("середина ((20;23)→(33;−22)): мин. %.2f м у (%.0f; %.0f)" % [min_seg[2], min_seg_at[2].x, min_seg_at[2].y])
	print("выход ((33;−22)→(40;−50)): мин. %.2f м у (%.0f; %.0f)" % [min_seg[3], min_seg_at[3].x, min_seg_at[3].y])
	print("подход 00 ((0;95)→(4;80)): мин. %.2f м" % min_seg[0])
	quit(0)
