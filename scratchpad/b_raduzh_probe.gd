extends SceneTree
## Зонд: зерно 14 — кто и когда вспыхивает в середине 00 → 01 (стая, участок, курс, расстояние).
## Запуск: godot --headless --path . -s scratchpad/b_raduzh_probe.gd

const SEED := 20261018 + 14 * 7919

func _init() -> void:
	var tool: GDScript = load("res://tools/mid_calm.gd")
	var w := EcoWorld.new()
	w.ground = Seabed.mesh_height
	var preds := w.add(EcoPred.new()) as EcoPred
	var rz := w.add(EcoRaduzh.new()) as EcoRaduzh
	preds.raduzh = rz
	w.reset(SEED)
	var ship := w.ship
	ship.pos = tool.ship_at(tool.PATH[0])
	var dt: float = tool.DT
	for i in int(tool.DARK / dt):
		w.step(dt)
	ship.light_on = true
	ship.light_range = Searchlight.BASE_RANGE
	var t := 0.0
	var was_lit := {}
	var report := func(seg: String) -> void:
		for sw in rz.swarms:
			var on: bool = sw.glow > 0.0
			if on and not was_lit.get(sw.index, false):
				var yaw_dir := Vector3(-sin(ship.yaw), 0, -cos(ship.yaw))
				var to_sw := (sw.c - ship.pos)
				to_sw.y = 0
				print("  %.2f с %s: стая %d зажглась, корабль (%.1f; %.1f), курс %.2f рад, до стаи %.1f м, угол до стаи %.2f рад" % [
					t, seg, sw.index, ship.pos.x, ship.pos.z, ship.yaw, ship.pos.distance_to(sw.c), yaw_dir.signed_angle_to(to_sw.normalized(), Vector3.UP)])
				print("     дом (%.0f; %.0f), центр сейчас (%.1f; %.1f; %.1f)" % [sw.home.x, sw.home.z, sw.c.x, sw.c.y, sw.c.z])
			was_lit[sw.index] = on
	# Ход до середины.
	var tg: Vector2 = tool.PATH[1]
	while Vector2(tg.x - ship.pos.x, tg.y - ship.pos.z).length() >= 0.5 and t < 60.0:
		var d := Vector2(tg.x - ship.pos.x, tg.y - ship.pos.z)
		ship.yaw = atan2(-d.x, -d.y)
		ship.speed = tool.SPEED
		var mv := d.normalized() * minf(tool.SPEED * dt, d.length())
		ship.pos = tool.ship_at(Vector2(ship.pos.x + mv.x, ship.pos.z + mv.y))
		w.step(dt)
		report.call("ход")
		t += dt
	ship.speed = 0.0
	print("  стоянка с %.2f с, корабль (%.1f; %.1f)" % [t, ship.pos.x, ship.pos.z])
	var LOOK := 16
	for k in LOOK:
		ship.yaw = TAU * k / LOOK
		var t0 := t
		for i in int(tool.STOP / LOOK / dt):
			w.step(dt)
			report.call("стоянка курс %.2f" % (TAU * k / LOOK))
			t += dt
		var g: Array = []
		for sw in rz.swarms:
			g.append("%.2f" % sw.glow)
		print("  курс %d/16 (%.2f рад), glow: %s" % [k, TAU * k / LOOK, ", ".join(g)])
		t = t0 + tool.STOP / LOOK
	for ev in w.bus.pending:
		if ev.species == EcoRaduzh.ID:
			print("  событие %s/%s в (%.0f; %.0f; %.0f)" % [ev.species, ev.note, ev.pos.x, ev.pos.y, ev.pos.z])
	quit()
