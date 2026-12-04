extends SceneTree

func _init() -> void:
	var eye := Vector3(0.169, 0.473, 0.340)
	var rest: PackedVector3Array = EcoSkalnikModel.rest[EcoSkalnikModel.SURF_SKIN]
	var paint: PackedColorArray = EcoSkalnikModel.paint[EcoSkalnikModel.SURF_SKIN]
	var rank := []
	for i in rest.size():
		rank.append([rest[i].distance_to(eye), i])
	rank.sort()
	for k in 5:
		var i: int = rank[k][1]
		var p := rest[i]
		var c := paint[i]
		var e := (p - EcoSkalnikModel.MANTLE_C) / EcoSkalnikModel.MANTLE_S
		var bd := INF
		var ba := -1
		for a in 8:
			var du: Vector2 = EcoSkalnikModel._chain_dist_u(p, EcoSkalnikModel.CHAINS[a])
			if du.x < bd:
				bd = du.x
				ba = a
		print("i=%d p=%s dist_eye=%.3f ell=%.3f w=%.3f arm=%d chain_d=%.3f" % [i, p, rank[k][0], e.length(), c.g, ba, bd])
	quit()
