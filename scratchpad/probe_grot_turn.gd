extends SceneTree
## Зонд: разворот рядом с гротовиком при оболочке MOD-028 — на каком курсе встаёт (#2109, этап 2).

func _init() -> void:
	var w := EcoWorld.new()
	w.ground = func(_x: float, _z: float) -> float: return -40.0
	var g := w.add(EcoGrot.new()) as EcoGrot
	g.grot.shy = 1e9
	for dx: float in [8.0, 7.0, 6.0, 5.5]:
		for dz: float in [14.0, 12.0, 10.0]:
			var s := Helm.Ship.new()
			s.ground = w.ground
			s.solid = func(p: Vector3, yaw: float) -> bool: return EcoLink.solid(w.systems, p, yaw)
			s.pos = Vector3(g.grot.p.x - dx, -37.0, g.grot.p.z - dz)
			s.yaw = 0.0
			var free0 := not g.blocks(s.pos, s.yaw)
			s.in_turn = -1.0
			var dt := 1.0 / 60.0
			var hit_at := -1.0
			for i in 600:
				s.update(dt)
				if g.blocks(s.pos, s.yaw):
					hit_at = i * dt
					break
			print("dx=%.1f dz=%.1f | свободно0=%s | итог yaw=%.3f | вошёл=%.2f" % [dx, dz, free0, s.yaw, hit_at])
	quit()
