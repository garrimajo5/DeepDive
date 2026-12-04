extends SceneTree
## Зонд: детали корпуса (HullPlan.parts) и их локальный охват — что даёт коробке ±9,2 по y.

func _init() -> void:
	for p in HullPlan.parts():
		var sh := EcoHull.Shape.new(p)
		var inv: Basis = sh.to_unit.inverse()
		var mn := Vector3(INF, INF, INF)
		var mx := -mn
		for cx in [-0.5, 0.5]:
			for cy in [-0.5, 0.5]:
				for cz in [-0.5, 0.5]:
					var l: Vector3 = sh.pos + inv * Vector3(cx, cy, cz)
					mn = mn.min(l)
					mx = mx.max(l)
		print("PART %s | pos %s | span %s .. %s" % [p.name, sh.pos, mn, mx])
	quit()
