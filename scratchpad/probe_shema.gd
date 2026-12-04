extends SceneTree
## Замер ширин строк схемы корабля шрифтом игры для спецификации кегля (#, очередь docs/ux/kegl.md).

func _init() -> void:
	var font := ThemeDB.fallback_font
	for px in [22, 24, 27]:
		var door := font.get_string_size("Люк закрыт", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var ruler := font.get_string_size("5 м", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		print("px ", px, ": «Люк закрыт» = ", door, ", «5 м» = ", ruler)
	# при 720 (kk = 2/3): отрисованный кегль int(27 * 2/3) = 18
	var d18 := font.get_string_size("Люк закрыт", HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	print("отрисованный 18 px при 720: «Люк закрыт» = ", d18)
	quit()
