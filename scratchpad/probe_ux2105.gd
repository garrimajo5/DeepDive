extends SceneTree
## Замер ширины кандидатных строк #2105 настоящим шрифтом игры (fallback).
## Лимиты: плашка обучения — текст не под кнопку «Схема» (test_map_button_wanted_and_place);
## панель пульта — нижняя строка CONTROLS в ширине панели (test_texts_fit).

func _init() -> void:
	var font := ThemeDB.fallback_font
	var bold := FontVariation.new()
	bold.base_font = font
	bold.variation_embolden = 0.7
	# лимит строки плашки рядом с «Схемой»: (m.x - (b.x + TEXT_AT.x)) / TEXT_PX при 2400x1080
	var plate := Rect2((2400.0 - 1360.0) * 0.5, 32.0, 1360.0, 174.0)
	var map_x := plate.end.x - 24.0 - 360.0
	var limit_plate := map_x - (plate.position.x + 40.0)
	print("плашка 40px: лимит %.0f px" % limit_plate)
	var plate_lines := [
		"Пульт энергии: крестовиной меняйте доли",
		"Пульт энергии: свайп вверх-вниз по строке — доля",
		"Пульт энергии: свайп по строке меняет долю",
		"Пульт энергии: свайп вверх-вниз — доля",
	]
	for t: String in plate_lines:
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		print("плашка | %s | %d px | %s" % [t, w, "OK" if w < limit_plate else "НЕ ВЛЕЗЛО"])
	# нижняя строка пульта: 24 px, от x=20, правая кромка W-16=684 -> лимит 664
	var limit_foot := 700.0 - 20.0 - 16.0
	print("пульт 24px: лимит %.0f px" % limit_foot)
	var foot_lines := [
		"Вверх-вниз — система · влево-вправо — доля",
		"Свайп вверх-вниз по строке — доля",
		"Свайп по строке — доля · вверх-вниз — система",
	]
	for t: String in foot_lines:
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		print("пульт  | %s | %d px | %s" % [t, w, "OK" if w < limit_foot else "НЕ ВЛЕЗЛО"])
	quit()
