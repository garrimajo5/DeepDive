extends SceneTree
## Зонд #2103: кто подплывает к кораблю на старте за 90 с мира.
## Запуск: godot --headless --path . -s <абсолютный путь>

func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var sp: Vector3 = ship.global_position
	var world = main.eco.world
	print("корабль @ ", sp, " агентов: ", world.agents.size())
	_dump(world, sp, 100.0, "t=0")
	for k in range(9):
		for i in range(100):
			world.step(0.1)
		_dump(world, sp, 60.0, "t=%d" % [(k + 1) * 10])
	quit()


func _dump(world, sp: Vector3, r: float, tag: String) -> void:
	print("=== ", tag, " (r < ", r, " м) ===")
	for a in world.agents:
		var gp: Vector3 = a.p
		var d := gp.distance_to(sp)
		if d < r:
			print("  %s @ %s (далеко=%.1f, big=%s)" % [a.species, gp, d, a.big])
