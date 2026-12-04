extends SceneTree
## Зонд ширины строки приборов настоящим шрифтом (UX, «Прильнуть к порту», #2067).
## Запуск: godot --headless --path . -s scratchpad/ux_port_width.gd

func _init() -> void:
	var font := ThemeDB.fallback_font
	var fs := 24
	var budget := 900.0  # minf(900, ширина − 48) из main._update_ui
	var rows := [
		"За штурвалом · глубина 300 м · ход 2,4 м/с · корпус 100% · энергия 100",
		"За штурвалом · у порта · глубина 300 м · ход 2,4 м/с · корпус 100% · энергия 100",
		"У порта · глубина 300 м · ход 2,4 м/с · корпус 100% · энергия 100",
		"Вы прильнули к порту",
		"Дожмите вниз — прильнуть к порту",
		"Свайп вниз до упора и дожмите — прильнуть к порту",
	]
	for t in rows:
		var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		print("[%s] %.1f px (бюджет %.0f, запас %.1f)" % ["OK " if w <= budget else "ШИРЕ", w, budget, budget - w])
	quit()
