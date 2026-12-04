extends SceneTree
## Зонд #2103: все системы живого мира и их позиции, конус вниз-вперёд-влево от мостика, t=0..600.
## Игрок: ship (0, -3), глаз 1.65 м, взгляд yaw +40° (влево), pitch -40° (вниз).
const EYE_OFF := Vector3(0.0, 1.65, -3.0)
const YAW := deg_to_rad(40.0)
const PITCH := deg_to_rad(-40.0)

func _init() -> void:
	var ps := load("res://scenes/main.tscn") as PackedScene
	var main = ps.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var ship: Node3D = main.get_node("Корабль")
	var eye: Vector3 = ship.global_transform * EYE_OFF
	var dir := Vector3(-sin(YAW) * cos(PITCH), sin(PITCH), -cos(YAW) * cos(PITCH))
	dir = (ship.global_transform.basis * dir).normalized()
	print("глаз @ ", eye, " взгляд ", dir)
	var eco = main.eco
	var world = eco.world
	print("систем мира: ", world.systems.size() if "systems" in world else "?")
	_dump(world, eco, eye, dir, 0.0)
	for k in range(30):
		for i in range(200):
			world.step(0.1)
		_dump(world, eco, eye, dir, (k + 1) * 20.0)
	quit()

func _dump(world, eco, eye: Vector3, dir: Vector3, t: float) -> void:
	var hits: Array[String] = []
	for a in world.agents:
		if a.species == "fish":
			continue
		_check(a.species, a.p, eye, dir, hits)
	# скальник и прочие системы вне agents
	if eco.skalnik and eco.skalnik.octo:
		_check("СКАЛЬНИК", eco.skalnik.octo.pos, eye, dir, hits)
	if hits.size() > 0:
		print("t=%.0f: %s" % [t, " | ".join(hits)])

func _check(name: String, p: Vector3, eye: Vector3, dir: Vector3, hits: Array[String]) -> void:
	var rel := p - eye
	var d := rel.length()
	if d > 70.0 or d < 1.0:
		return
	var ang := rad_to_deg(acos(clampf(rel.normalized().dot(dir), -1.0, 1.0)))
	if ang < 45.0:  # в конусе обзора ±45° от оси взгляда
		hits.append("%s @ %s (д=%.1f, угол=%.0f°)" % [name, p, d, ang])
