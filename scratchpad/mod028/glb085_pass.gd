extends SceneTree
## Приёмка MOD-028 (#2154): проход врат 07 (48 × 22 м) реальной моделью корпуса `kovcheg-7-exterior.glb`.
## Те же прогоны и тот же рулевой, что у `tools/maket085_pass.gd` для макета (PR #1994), — отчёты сопоставимы.
## Отличие: точки поверхности и днища берутся из GLB (сечения через 1 м по z, периметр прямоугольника
## сечения — как Maket.envelope_points: скругления внутри контура). Предел хода — дно + 3 м под полозьями
## (низ GLB y = −4,5 м против −5,0 у макета — формула та же, по килю GLB).
## Headless, без узлов и живого мира. Ничего не переставляет — только отчёт.
##   godot --headless --path . -s scratchpad/mod028/glb085_pass.gd [-- run=<имя прогона>]

const DT := 0.1
const EVERY := 10.0
const ARRIVE := 3.0
const DEPTH_OK := 0.6
const THRUST := 0.6
const AIM := 0.3
const PASS_DEPTH := 58.0
const RIDGE_DEPTH := 38.0
const KEEL := 1.0
const LOOK := 2.5
const PARK := 0.5
const PARK_SPEED := 0.15
const PARK_YAW := 0.02
const PARK_K := 0.4
const SKID_GAP := 3.0      ## как лист 04 v3 / Maket.SKID_GAP

const STAND := [23.1, 24.5, 62.0, -63.0]
const STAND_M := [23.1, 24.5, 57.5, -63.0]
const STAND_L := [18.8, 26.7, 57.5, -63.0]
const STAND_TURN := [0.0, 36.3]

const RUNS := {
	"низом": [
		[0.0, 140.0, 30.0, 0], [0.0, 100.0, RIDGE_DEPTH, 0], [0.0, 25.0, PASS_DEPTH, 0],
		[0.0, -45.0, PASS_DEPTH, 0], [0.0, 25.0, PASS_DEPTH, 1], [0.0, 100.0, RIDGE_DEPTH, 1]],
	"07 → 08": [
		[0.0, 25.0, PASS_DEPTH, 0], [0.0, 25.0, RIDGE_DEPTH, 0], [-150.0, 30.0, 35.0, 0]],
	"08 → 07": [
		[-150.0, 30.0, 35.0, 0], [0.0, 25.0, RIDGE_DEPTH, 0], [0.0, 25.0, PASS_DEPTH, 0], [0.0, -45.0, PASS_DEPTH, 0]],
	"верхом": [
		[0.0, 140.0, 30.0, 0], [0.0, 100.0, 35.0, 0], [0.0, -45.0, 35.0, 0], [0.0, 60.0, 35.0, 1]],
	"к стоянке 37b (глубина макета)": [
		[0.0, 140.0, 30.0, 0], [0.0, 100.0, RIDGE_DEPTH, 0], [STAND_TURN[0], STAND_TURN[1], PASS_DEPTH, 0],
		[STAND_M[0], STAND_M[1], STAND_M[2], 0, STAND_M[3]],
		[STAND_TURN[0], STAND_TURN[1], PASS_DEPTH, 1], [0.0, 100.0, RIDGE_DEPTH, 1]],
	"к точке уровней (57,5 м)": [
		[0.0, 140.0, 30.0, 0], [0.0, 100.0, RIDGE_DEPTH, 0], [STAND_TURN[0], STAND_TURN[1], PASS_DEPTH, 0],
		[STAND_L[0], STAND_L[1], STAND_L[2], 0, STAND_L[3]],
		[STAND_TURN[0], STAND_TURN[1], PASS_DEPTH, 1], [0.0, 100.0, RIDGE_DEPTH, 1]],
}

## Точки поверхности и днища GLB (оси модели: нос −Z, палуба y = 0).
var ENV: Array[Vector3] = []
var KEEL_PTS: Array[Vector3] = []
var BB_MIN := Vector3(INF, INF, INF)
var BB_MAX := -BB_MIN


## Корабль GLB: физика Helm.Ship, предел хода — по днищу GLB (3 м под полозьями).
class GlbShip extends Helm.Ship:
	var floor_cb: Callable
	func floor_at(p: Vector3, y: float) -> float:
		return floor_cb.call(p, y)


func _init() -> void:
	var kv := {}
	for a in OS.get_cmdline_user_args():
		var p := a.split("=", true, 1)
		kv[p[0]] = p[1] if p.size() > 1 else ""
	_load_glb("res://scratchpad/mod028/kovcheg-7-exterior.glb")
	print("Арка 07, середина (%.0f; %.0f), пол %.1f м. Модель MOD-028: габарит %.2f × %.2f × %.2f м (X×Y×Z), точек контура %d, днища %d." % [
			EcoGate.CENTER.x, EcoGate.CENTER.y, -GateArch.floor_y(),
			BB_MAX.x - BB_MIN.x, BB_MAX.y - BB_MIN.y, BB_MAX.z - BB_MIN.z, ENV.size(), KEEL_PTS.size()])
	print("Ход — шагом Helm.Ship.update (%.1f с), тяга вперёд %.1f, течения нет. Наклон — HullMesh.Motion, зазор до арки замерен и для наклонённого корпуса." % [DT, THRUST])
	for run_name: String in RUNS:
		if kv.has("run") and kv["run"] != run_name:
			continue
		print_run(run_name, drive(RUNS[run_name]))
	quit()


func _load_glb(path: String) -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		push_error("GLB не прочитан: " + path)
		return
	var root := doc.generate_scene(state)
	var verts: Array[Vector3] = []
	_collect(root, Transform3D.IDENTITY, verts)
	root.free()
	## Сечения через 1 м по z: прямоугольник (±maxX при min/mid/max Y, ось при min/max Y).
	var slices := {}
	for v in verts:
		BB_MIN = BB_MIN.min(v)
		BB_MAX = BB_MAX.max(v)
		var k := int(floor(v.z))
		var s: Vector4 = slices.get(k, Vector4(INF, -INF, INF, -INF))
		s.x = minf(s.x, v.x)
		s.y = maxf(s.y, v.x)
		s.z = minf(s.z, v.y)
		s.w = maxf(s.w, v.y)
		slices[k] = s
	var keys := slices.keys()
	keys.sort()
	for k in keys:
		var s: Vector4 = slices[k]
		var z := float(k) + 0.5
		if s.y - s.x < 0.1:   # заострённый нос/край
			ENV.append(Vector3((s.x + s.y) / 2.0, (s.z + s.w) / 2.0, z))
			KEEL_PTS.append(Vector3((s.x + s.y) / 2.0, s.z, z))
			continue
		var mid := (s.z + s.w) / 2.0
		for sx in [s.x, s.y]:
			ENV.append(Vector3(sx, s.z, z))
			ENV.append(Vector3(sx, s.w, z))
			ENV.append(Vector3(sx, mid, z))
		ENV.append(Vector3(0.0, s.z, z))
		ENV.append(Vector3(0.0, s.w, z))
		KEEL_PTS.append(Vector3(0.0, s.z, z))
		if s.y > 0.5:
			KEEL_PTS.append(Vector3(0.8 * s.x, s.z, z))
			KEEL_PTS.append(Vector3(0.8 * s.y, s.z, z))


func _collect(n: Node, xf: Transform3D, out: Array[Vector3]) -> void:
	if n is MeshInstance3D and n.mesh != null:
		var mi: MeshInstance3D = n
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in vs:
				out.append(xf * v)
	for c in n.get_children():
		var cx := xf
		if c is Node3D:
			cx = xf * (c as Node3D).transform
		_collect(c, cx, out)


func make_ship() -> GlbShip:
	var s := GlbShip.new()
	s.floor_cb = glb_floor_at
	s.ground = Seabed.height
	s.solid = func(p: Vector3, y: float) -> bool: return glb_arch_hits(p, y)
	return s


static func world(dx: float, dz: float, depth: float) -> Vector3:
	return Vector3(EcoGate.CENTER.x + dx, -depth, EcoGate.CENTER.y + dz)


## Зазор грунта под днищем GLB (точки keel), м.
func ground_gap(ship: Helm.Ship) -> float:
	var c := cos(ship.yaw)
	var sn := sin(ship.yaw)
	var gap := INF
	for q in KEEL_PTS:
		var wx := ship.pos.x + q.x * c + q.z * sn
		var wz := ship.pos.z - q.x * sn + q.z * c
		gap = minf(gap, ship.pos.y + q.y - Seabed.height(wx, wz))
	return gap


## Нижний предел хода: днище GLB не ниже дна + SKID_GAP (как Maket.floor_at, но килем GLB).
func glb_floor_at(pos: Vector3, yaw: float) -> float:
	var cy := cos(yaw)
	var sy := sin(yaw)
	var f := Helm.Ship.DEEP
	for q in KEEL_PTS:
		var wx := pos.x + q.x * cy + q.z * sy
		var wz := pos.z - q.x * sy + q.z * cy
		f = maxf(f, Seabed.height(wx, wz) + SKID_GAP - q.y)
	return f


## Точка модели (нос в −Z) → мир: как Maket.to_world.
static func to_world(p: Vector3, pos: Vector3, yaw: float, pitch: float) -> Vector3:
	var cp := cos(pitch)
	var sp := sin(pitch)
	var y := p.y * cp - p.z * sp
	var z := p.y * sp + p.z * cp
	var cy := cos(yaw)
	var sy := sin(yaw)
	return pos + Vector3(p.x * cy + z * sy, y, -p.x * sy + z * cy)


func glb_arch_hits(pos: Vector3, yaw: float, pitch := 0.0) -> bool:
	if absf(pos.x - EcoGate.CENTER.x) > 120.0 or absf(pos.z - EcoGate.CENTER.y) > 80.0:
		return false
	for p in ENV:
		if GateArch.inside(to_world(p, pos, yaw, pitch)):
			return true
	return false


func glb_arch_gap(pos: Vector3, yaw: float, pitch := 0.0) -> float:
	var q := GateArch.local(pos)
	if absf(q.x) > 120.0 or absf(q.z) > 80.0:
		return INF
	var gap := INF
	for b: AABB in GateArch.boxes():
		for p in ENV:
			var w := GateArch.local(to_world(p, pos, yaw, pitch))
			var dx := maxf(maxf(b.position.x - w.x, w.x - b.end.x), 0.0)
			var dy := maxf(maxf(b.position.y - w.y, w.y - b.end.y), 0.0)
			var dz := maxf(maxf(b.position.z - w.z, w.z - b.end.z), 0.0)
			gap = minf(gap, Vector3(dx, dy, dz).length())
	return gap


## Прогон по точкам — копия maket085_pass.drive с корпусом GLB.
func drive(points: Array) -> Dictionary:
	var ship := make_ship()
	var motion := HullMesh.Motion.new()
	var p0: Array = points[0]
	var p1: Array = points[1]
	ship.pos = world(p0[0], p0[1], p0[2])
	var first := Vector2(p1[0] - p0[0], p1[1] - p0[1])
	if first.length() < 0.5 and points.size() > 2:
		first = Vector2(points[2][0] - p0[0], points[2][1] - p0[1])
		if int(points[2][3]) == 1:
			first = -first
	elif int(p1[3]) == 1:
		first = -first
	ship.yaw = atan2(-first.x, -first.y)
	var out := {"samples": [], "done": true, "legs": [], "bumps": 0, "stuck": 0.0, "min_ground": INF,
			"min_arch": INF, "min_arch_tilt": INF, "max_pitch": 0.0, "min_floor": INF, "path": 0.0,
			"held": 0, "slid": 0, "stands": []}
	for i in range(1, points.size()):
		var a: Array = points[i - 1]
		var b: Array = points[i]
		var from := world(a[0], a[1], a[2])
		var to := world(b[0], b[1], b[2])
		var length := Vector2(to.x - from.x, to.z - from.z).length()
		var back := int(b[3]) == 1
		var park := b.size() > 4
		var park_yaw := deg_to_rad(float(b[4])) if park else 0.0
		var limit := length / 1.0 + 90.0
		var t := 0.0
		var parked := false
		while t < limit:
			var d := Vector2(to.x - ship.pos.x, to.z - ship.pos.z)
			var k := 1.0 if length < 0.5 else clampf(1.0 - d.length() / length, 0.0, 1.0)
			var ahead := ship.pos + ship.nose() * ship.speed * LOOK
			var keep := maxf(ship.floor_at(ship.pos, ship.yaw),
				ship.floor_at(ahead, ship.yaw) if ahead != ship.pos else -INF) + KEEL
			var want_y := maxf(lerpf(from.y, to.y, k), keep)
			var hover := length < 0.5
			if park:
				var yaw_err := wrapf(park_yaw - ship.yaw, -PI, PI)
				if d.length() < PARK and absf(ship.speed) < PARK_SPEED and absf(yaw_err) < PARK_YAW \
						and absf(ship.pos.y - to.y) < DEPTH_OK:
					parked = true
					break
			elif (hover and absf(ship.pos.y - to.y) < DEPTH_OK) or (not hover and d.length() < ARRIVE):
				break
			var near_xz := hover
			ship.in_vert = clampf((want_y - ship.pos.y) * 0.8, -1.0, 1.0)
			if near_xz:
				ship.in_thrust = 0.0
				ship.in_turn = 0.0
			elif park:
				var along := d.dot(Vector2(ship.nose().x, ship.nose().z))
				var close := d.length() < PARK * 4.0
				var aim := park_yaw if close else atan2(-d.x, -d.y)
				var err := wrapf(aim - ship.yaw, -PI, PI)
				ship.in_turn = clampf(-err * 3.0, -1.0, 1.0)
				var want_v := 0.0 if (absf(err) > AIM and not close) else clampf(along * PARK_K, -1.5, THRUST * Helm.Ship.FORWARD / Helm.Ship.DRAG)
				ship.in_thrust = clampf((want_v - ship.speed) * 1.5, -1.0, 1.0)
			else:
				var aim := atan2(d.x, d.y) if back else atan2(-d.x, -d.y)
				var err := wrapf(aim - ship.yaw, -PI, PI)
				ship.in_turn = clampf(-err * 3.0, -1.0, 1.0)
				ship.in_thrust = 0.0 if absf(err) > AIM else (-1.0 if back else THRUST)
			var was := ship.pos
			ship.update(DT)
			motion.update(DT, ship.in_thrust, ship.in_vert, 1.0)
			t += DT
			var moved := Vector2(ship.pos.x - was.x, ship.pos.z - was.z).length()
			var straight := was + ship.nose() * ship.speed * DT
			if ship.in_turn != 0.0 and ship.turn == 0.0:
				out["held"] += 1
			elif Vector2(ship.pos.x - straight.x, ship.pos.z - straight.z).length() > 0.03:
				out["slid"] += 1
			var stuck := absf(ship.speed) > 0.5 and moved < absf(ship.speed) * DT * 0.3
			out["path"] += moved
			var fl := ship.floor_at(ship.pos, ship.yaw)
			var pitch := deg_to_rad(motion.pitch)
			var s := {"at": ship.pos, "yaw": ship.yaw, "speed": ship.speed, "floor": fl,
					"ground": ground_gap(ship), "arch": glb_arch_gap(ship.pos, ship.yaw),
					"arch_tilt": glb_arch_gap(ship.pos, ship.yaw, pitch), "pitch": motion.pitch,
					"bump": ship.bump, "stuck": stuck, "leg": i, "s": out["path"]}
			out["samples"].append(s)
			if ship.bump > 0.0:
				out["bumps"] += 1
			if stuck:
				out["stuck"] += DT
			out["min_ground"] = minf(out["min_ground"], s["ground"])
			out["min_arch"] = minf(out["min_arch"], s["arch"])
			out["min_arch_tilt"] = minf(out["min_arch_tilt"], s["arch_tilt"])
			out["max_pitch"] = maxf(out["max_pitch"], absf(motion.pitch))
			out["min_floor"] = minf(out["min_floor"], ship.pos.y - fl)
		out["legs"].append(t)
		if parked:
			out["stands"].append({"at": ship.pos, "yaw": ship.yaw, "t": t, "arch": glb_arch_gap(ship.pos, ship.yaw)})
		if t >= limit:
			out["done"] = false
			break
	out["end"] = ship.pos
	return out


## Разворот на месте из стоянки корпусом GLB (как maket085_pass.swing).
func swing(pos: Vector3, yaw: float, dir: float) -> float:
	var ship := make_ship()
	ship.pos = pos
	ship.yaw = yaw
	var turned := 0.0
	var still := 0
	while turned < TAU and still < 30:
		var was := ship.yaw
		ship.in_turn = -dir
		ship.in_vert = clampf((pos.y - ship.pos.y) * 0.8, -1.0, 1.0)
		ship.update(DT)
		var step := absf(wrapf(ship.yaw - was, -PI, PI))
		turned += step
		still = still + 1 if step < 1e-5 else 0
	return minf(rad_to_deg(turned), 360.0)


func print_run(run_name: String, r: Dictionary) -> void:
	print("\n«%s»: %s, путь %.0f м за %.0f с. Удары о дно: %d; упор под тягой: %.1f с." % [run_name,
			"дошёл" if r["done"] else "НЕ ДОШЁЛ (отрезок %d)" % r["legs"].size(), r["path"],
			r["samples"].size() * DT, r["bumps"], r["stuck"]])
	print("  наименьшие: грунт под днищем %.1f м, до блоков арки %s (с наклоном %s), запас над нижним пределом хода %.1f м." % [
			r["min_ground"], "—" if r["min_arch"] == INF else "%.1f м" % r["min_arch"],
			"—" if r["min_arch_tilt"] == INF else "%.1f м" % r["min_arch_tilt"], r["min_floor"]])
	print("  наибольший тангаж: %.1f°; откаты поворота у твёрдого: %d шаг., сдвиги вдоль твёрдого: %d шаг." % [
			r["max_pitch"], r["held"], r["slid"]])
	var nest := GateDiag.nest_pos(EcoDome.NEST)
	for st: Dictionary in r["stands"]:
		var sq := GateArch.local(st["at"])
		var at: Vector3 = st["at"]
		print("  стоянка: встал за %.0f с в (%+.1f; %+.1f), мир (%.1f; %.1f), глубина %.1f м, курс %+.1f°; до арки %.1f м, от центра до гнезда купольника %.1f м." % [
				st["t"], sq.x, sq.z, at.x, at.z, -at.y, rad_to_deg(st["yaw"]), st["arch"],
				Vector2(nest.x - at.x, nest.z - at.z).length()])
		print("  разворот на месте со стоянки: влево %.0f°, вправо %.0f° (360 — полный круг)." % [
				swing(at, st["yaw"], 1.0), swing(at, st["yaw"], -1.0)])
