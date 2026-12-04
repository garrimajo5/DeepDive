extends SceneTree
## Зонд #2103: где крупные силуэты EcoFarLife в первые 120 с мира у старта (0,-30,95).

func _init() -> void:
	var sp := Vector3(0.0, -30.0, 95.0)
	for t in [0.0, 15.0, 30.0, 45.0, 60.0, 90.0, 120.0]:
		var near: Array[String] = []
		for i in EcoFarLife.schools():
			if not EcoFarLife.is_big(i):
				continue
			var c: Vector3 = EcoFarLife.center(i, t)
			var d := c.distance_to(sp)
			if d < 130.0:
				near.append("  школа %d @ %s (далеко=%.0f, длина рыб %.1f…%.1f)" % [
					i, c, d, EcoFarLife.length_of(i, 0), EcoFarLife.length_of(i, EcoFarLife.size_of(i) - 1)])
		print("t=", t)
		for s in near:
			print(s)
	quit()
