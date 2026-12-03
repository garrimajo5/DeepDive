extends TestCase
## Отсеки корабля: где стоять, люки, переход с мостика в трюм, реактор в машинном.


func test_rooms_and_names() -> void:
	var l := ShipLayout.new()
	ok(l.can_stand(0, -3.9), "коридор")
	ok(not l.can_stand(1.0, -3.9), "у стены коридора не встать")
	ok(l.can_stand(3.5, 1.0), "лаборатория широкая")
	ok(l.can_stand(2.4, 6.8), "машинное")
	ok(not l.can_stand(0, 7.2), "сквозь реактор не пройти")
	ok(l.can_stand(1.4, 12.0), "трюм: проход между шлюзом и стеллажом")
	ok(not l.can_stand(1.8, 12.0), "у борта трюма — стеллаж")
	ok(not l.can_stand(0, 12.0), "в проём шлюза не шагнуть")
	ok(not l.can_stand(0, 14.5), "за кормой нет")
	eq(ShipLayout.ROOM_NAMES[ShipLayout.room_at(-10)], "Мостик", "мостик")
	eq(ShipLayout.ROOM_NAMES[ShipLayout.room_at(7)], "Машинное отделение", "машинное")


func test_closed_door_blocks_open_passes() -> void:
	var l := ShipLayout.new()
	ok(not l.can_stand(0, -5.9), "закрытый люк не пройти")
	l.doors[0].open = true
	l.update(0.3)
	ok(not l.doors[0].passable(), "за 0,3 с ещё не открыт")
	l.update(0.3)
	ok(l.doors[0].passable() and l.can_stand(0, -5.9), "открылся — проходим")
	ok(not l.can_stand(0.6, -5.9), "сбоку от проёма — переборка")
	near(l.doors[0].offset(), ShipLayout.Door.SLIDE, 0.05, "створка уехала вбок")


func test_bulkheads_have_door_openings() -> void:
	for p in ShipLayout.parts():
		if p.name != "Переборка" and p.name != "Над люком":
			continue
		var lo := p.center - p.size / 2.0
		var hi := p.center + p.size / 2.0
		var hits_door := lo.x < ShipLayout.DOOR_HALF - 0.01 and hi.x > -ShipLayout.DOOR_HALF + 0.01 and lo.y < ShipLayout.DOOR_H - 0.01
		ok(not hits_door, "%s на z %.1f не перекрывает проём" % [p.name, p.center.z])


func test_rod_color_by_state() -> void:
	var r := Reactor.new()
	eq(ShipLayout.rod_color(r), Color("6FE3FF"), "норма — голубой")
	r.start_hot(false)
	r.heat = 100.0
	ok(ShipLayout.rod_color(r).r > 0.9, "перегрев — янтарный")
	r.scram = 5.0
	ok(ShipLayout.rod_color(r).v < 0.3, "сброс — тёмный")


func test_walk_from_bridge_to_cargo() -> void:
	var main: Main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(1)
	still_world(main)   # проход по отсекам — без живого мира (#1350, фокус А п. 4)
	var r := main.overlay.router
	main.walker.yaw = PI   # лицом к корме
	main.walker.z = -6.5
	const DT := 0.1   # шаг 0,1 с: ходок — 0,24 м за шаг, у люка останавливаемся за 0,9 м; втрое меньше кадров (фокус А п. 3)
	for i in 4:
		# дойти до люка, открыть его кнопкой, пройти
		r.begin(1, r.layout.pad.c + Vector2(0, -r.layout.pad.r * 0.7))
		for k in 80:
			main.step(DT)
			if main.walker.z > ShipLayout.DOOR_Z[i] - 0.9:
				break
		r.end(1)
		if i == 3:
			ok(main.walker.z > 8.0, "обошли реактор по борту")
			main.walker.x = 0.0   # шаг к оси люка
		main.step(0.05)
		eq(main.overlay.action_label, "Люк", "у люка %d — кнопка «Люк»" % (i + 1))
		r.begin(2, r.layout.action.c)
		r.end(2)
		for k in 10:   # 1 с: створка открыта за 1 / Door.SPEED ≈ 0,56 с
			main.step(DT)
		ok(main.layout.doors[i].passable(), "люк %d открыт" % (i + 1))
		r.begin(3, r.layout.pad.c + Vector2(0, -r.layout.pad.r * 0.7))
		for k in 15:
			main.step(DT)
		r.end(3)
		ok(main.walker.z > ShipLayout.DOOR_Z[i] + 0.5, "прошли люк %d: z %.1f" % [i + 1, main.walker.z])
		if i == 2:
			main.walker.x = 1.8   # обойти реактор по борту
	ok(Status.join(main.status_parts()).contains("Трюм"), "в трюме: " + Status.join(main.status_parts()))


## #846: оболочка отсеков по группам — каждая часть в одной группе, переборки отдельно, всего частей столько же.
func test_groups_cover_parts() -> void:
	var g := ShipLayout.groups()
	var n := 0
	for k in g:
		n += (g[k] as Array).size()
	eq(n, ShipLayout.parts().size(), "каждая часть — в одной группе")
	for r in [ShipLayout.Room.CORRIDOR, ShipLayout.Room.LAB, ShipLayout.Room.ENGINE, ShipLayout.Room.CARGO]:
		ok(g.has(r), "%s — своя группа" % ShipLayout.ROOM_NAMES[r])
	for i in range(1, ShipLayout.DOOR_Z.size()):
		ok(g.has(ShipLayout.BULKHEAD + i), "переборка люка %d — своя группа" % (i + 1))
	ok(not g.has(ShipLayout.Room.BRIDGE) and not g.has(ShipLayout.BULKHEAD), "мостик и его стена — в BridgePlan")
	for p: BridgePlan.Part in g[ShipLayout.Room.CARGO]:
		ok(p.center.z >= 9.5, "в трюме — части трюма: %s" % p.name)


## #846: за закрытым люком отсек не рисуется; щель — уже видно; переборка видна с любой стороны; снаружи — всё.
func test_group_seen_by_doors() -> void:
	var l := ShipLayout.new()
	var R := ShipLayout.Room
	var B := ShipLayout.BULKHEAD
	var bridge := Vector3(0, 1.6, -10.0)
	for g in [R.CORRIDOR, R.LAB, R.ENGINE, R.CARGO, B + 1, B + 2, B + 3]:
		ok(not ShipLayout.group_seen(g, bridge, l.doors), "с мостика при закрытом люке не видно: %d" % g)
	var corridor := Vector3(0, 1.6, -3.9)
	ok(ShipLayout.group_seen(R.CORRIDOR, corridor, l.doors), "свой отсек виден")
	ok(ShipLayout.group_seen(B + 1, corridor, l.doors), "закрытый люк в лабораторию — его переборка видна")
	ok(not ShipLayout.group_seen(R.LAB, corridor, l.doors), "лаборатория за закрытым люком — нет")
	l.doors[0].open = true
	l.update(0.01)
	ok(ShipLayout.group_seen(R.CORRIDOR, bridge, l.doors), "люк мостика приоткрыт — коридор виден")
	ok(ShipLayout.group_seen(B + 1, bridge, l.doors), "и переборка за ним")
	ok(not ShipLayout.group_seen(R.LAB, bridge, l.doors), "лаборатория — за вторым закрытым люком")
	var cargo := Vector3(0, 1.6, 11.0)
	ok(ShipLayout.group_seen(R.CARGO, cargo, l.doors) and not ShipLayout.group_seen(R.ENGINE, cargo, l.doors),
		"из трюма — трюм, машинное за люком нет")
	ok(ShipLayout.group_seen(R.ENGINE, Vector3(12, 0, 10), l.doors), "камера с борта — видно всё (окна лаборатории)")


## #846: в сцене отсеки за закрытым люком скрыты, открыли люк — видно; материалы у групп общие.
func test_scene_rooms_hidden_behind_doors() -> void:
	var main: Main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(1)
	main.step(1.0 / 60.0)
	var r := main.rooms
	ok(main.camera.current and ShipLayout.room_at(r.to_local(main.camera.global_position).z) == ShipLayout.Room.BRIDGE,
		"игрок на мостике")
	for g in r.meshes:
		ok(not (r.meshes[g] as MeshInstance3D).visible, "за закрытым люком не рисуется: %s" % r.meshes[g].name)
	main.layout.doors[0].open = true
	for i in 10:
		main.step(1.0 / 60.0)
	ok(r.meshes[ShipLayout.Room.CORRIDOR].visible, "люк открыт — коридор виден")
	ok(not r.meshes[ShipLayout.Room.LAB].visible, "лаборатория — за вторым люком")
	var deck := r.mesh.surface_get_material(0)
	var shared := false
	for g in r.meshes:
		var m: Mesh = (r.meshes[g] as MeshInstance3D).mesh
		for i in m.get_surface_count():
			shared = shared or m.surface_get_material(i) == deck
	ok(shared, "материалы групп — общие с mesh")
	main.queue_free()
	await frames(1)


## #846, часть 2: модели отсеков (реактор, колбы, кольцо, лебёдка, полки) скрыты вместе с отсеком за закрытым люком;
## то, что выходит за борт (захват, трос, крышка шлюза), — в корне и не прячется.
func test_scene_room_props_hidden_behind_doors() -> void:
	var main: Main = load("res://scenes/main.tscn").instantiate()
	tree.root.add_child(main)
	await frames(1)
	main.step(1.0 / 60.0)
	var r := main.rooms
	var R := ShipLayout.Room
	eq(r.props.keys().size(), 3, "наполнение лаборатории, машинного и трюма")
	ok(r.props[R.ENGINE].is_ancestor_of(r.reactor_rod) and r.props[R.ENGINE].is_ancestor_of(r.valve_wheel),
		"реактор и вентиль — в машинном")
	ok(r.props[R.LAB].is_ancestor_of(r.lab_ring) and r.props[R.LAB].is_ancestor_of(r.journal_text)
		and r.props[R.LAB].is_ancestor_of(r.lab_samples[0]), "кольцо, журнал и колбы — в лаборатории")
	ok(r.props[R.CARGO].is_ancestor_of(r.winch_drum) and r.props[R.CARGO].is_ancestor_of(r.shelf_jars), "лебёдка и полки — в трюме")
	for n: Node in [r.winch_hook, r.winch_cable, r.airlock_cover, r.reactor_light]:
		ok(n.get_parent() == r, "в корне, не прячется: %s" % n.name)
	for room in r.props:
		ok(not (r.props[room] as Node3D).visible, "за закрытым люком не рисуется: %s" % r.props[room].name)
	for i in 3:
		main.layout.doors[i].open = true
	for i in 40:
		main.step(1.0 / 60.0)
	ok(r.props[R.LAB].visible and r.props[R.ENGINE].visible, "люки открыты — лаборатория и машинное видны")
	ok(not r.props[R.CARGO].visible, "трюм — за закрытым люком")
	r.show_from(Vector3(12, 0, 10), main.layout)
	ok(r.props[R.CARGO].visible, "глаз снаружи — видно всё")
	main.queue_free()
	await frames(1)
