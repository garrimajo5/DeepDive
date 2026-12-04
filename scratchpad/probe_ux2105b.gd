extends SceneTree
## Точная геометрия панели пульта и зон строк для макета #2105 (1600×720 и 2400×1080).

func _init() -> void:
	for size: Vector2 in [Vector2(1600, 720), Vector2(1280, 720), Vector2(2400, 1080)]:
		var l := Touch.Layout.new()
		l.compute(Rect2(Vector2.ZERO, size))
		var b := PowerScreen.box(size, l)
		var s := PowerScreen.k(b)
		print("size %s: box %s" % [size, b])
		for i in Reactor.Sys.size():
			var top := b.position.y + PowerScreen.row_top(i) * s
			var z := Rect2(b.position.x + 9.0 * s, top, (PowerScreen.W - 18.0) * s, PowerScreen.ROW_STEP * s)
			print("  зона %d (%s): %s  высота %.1f px" % [i, Reactor.NAMES[i], z, z.size.y])
		print("  s=%.4f  строка «Схема»-тест: TEXT_PX*d" % s)
	quit()
