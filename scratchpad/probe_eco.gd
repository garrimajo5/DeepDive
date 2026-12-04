extends SceneTree
## Разведка: позиции стаи 4 (у 01) и трёх скребунов после 90 кадров мира (как кадр scena/shot).
func _initialize() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	while main.has_method("warming") and main.warming():
		await process_frame
	for i in 90:
		await process_frame
	var eco = main.get("eco")
	if eco == null:
		print("PROBE: eco is null")
		quit()
		return
	var fs = eco.get("fish")
	if fs and fs.shoals.size() > 4:
		var sh = fs.shoals[4]
		var alive := 0
		for f in sh.members:
			if f.agent.alive:
				alive += 1
		print("PROBE shoal4 center=", sh.center, " alive=", alive, "/", sh.members.size())
	var gr = eco.get("grazers")
	if gr:
		var n := 0
		for g in gr.all:
			if n >= 4:
				break
			if g.agent.alive:
				print("PROBE grazer", n, " p=", g.agent.p)
				n += 1
	quit()
