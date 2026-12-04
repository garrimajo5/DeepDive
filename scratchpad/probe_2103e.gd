extends SceneTree
## Зонд #2103: НЕ-рыбьи агенты в 80 м от корабля на старте, t = 0..120 с.
func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var sp: Vector3 = ship.global_position
	var world = main.eco.world
	_dump(world, sp, "t=0")
	for k in range(12):
		for i in range(100):
			world.step(0.1)
		_dump(world, sp, "t=%d" % [(k + 1) * 10])
	quit()

func _dump(world, sp: Vector3, tag: String) -> void:
	print("=== ", tag, " ===")
	for a in world.agents:
		if a.species == "fish":
			continue
		var gp: Vector3 = a.p
		var d := gp.distance_to(sp)
		if d < 80.0:
			print("  %s @ %s (далеко=%.1f)" % [a.species, gp, d])
