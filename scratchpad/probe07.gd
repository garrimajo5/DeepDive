extends SceneTree
## Замер обзора гнезда купольника из кресла пилота макета ART-085 v3 на позе 57,5 м (#1788, п. 0б):
## угол вниз до гнезда против предела нижней кромки центрального порта; для сравнения — нынешний
## корабль на стоянке 37b (62 м, глаз игрока у носового окна).

func _init() -> void:
	var floor_y := GateArch.floor_y()
	var nest := GateDiag.nest_pos(0)
	print("пол арки %.2f · гнездо 0: (%.2f; %.2f; %.2f)" % [floor_y, nest.x, nest.y, nest.z])
	_line("макет v3, поза 57,5 м, глаз пилота (0; 1,33; −11,8)",
		Vector3(-76.9, -57.5, -215.5), deg_to_rad(-63.0), Vector3(0, 1.33, -11.8), nest)
	_line("нынешний корабль, стоянка 37b 62 м, глаз у окна (0,9; 1,65; −2,9)",
		Vector3(-76.9, -62.0, -215.5), deg_to_rad(-63.0), Vector3(0.9, 1.65, -2.9), nest)
	print("предел нижней кромки центрального порта макета: %.1f° (atan(0,55/1,2))" % [
		rad_to_deg(atan2(0.55, 1.2))])
	print("предел при «прильнуть к порту» (глаз z −12,3, 0,5 м вперёд): %.1f° (atan(0,55/0,7))" % [
		rad_to_deg(atan2(0.55, 0.7))])
	quit()


func _line(title: String, ship_pos: Vector3, yaw: float, eye_local: Vector3, nest: Vector3) -> void:
	var eye := ship_pos + eye_local.rotated(Vector3.UP, yaw)
	var d := nest - eye
	var hor := Vector2(d.x, d.z).length()
	print("%s: глаз (%.2f; %.2f; %.2f), до гнезда %.1f м по горизонтали, %.1f м ниже глаза → вниз %.1f°" % [
		title, eye.x, eye.y, eye.z, hor, -d.y, rad_to_deg(atan2(-d.y, hor))])
