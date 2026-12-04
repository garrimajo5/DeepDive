extends SceneTree
## Зонд: коробка корпуса (EcoHull.box) в осях корабля — для перекалибровки eco-тестов под MOD-028.

func _init() -> void:
	var b0 := EcoHull.box(0.0)
	print("box(0)  pos=%s end=%s size=%s" % [b0.position, b0.end, b0.size])
	var bt := EcoHull.box(EcoFringe.TOUCH_R)
	print("box(TOUCH_R=%.2f) pos=%s end=%s size=%s" % [EcoFringe.TOUCH_R, bt.position, bt.end, bt.size])
	quit()
