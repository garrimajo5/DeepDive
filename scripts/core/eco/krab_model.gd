class_name EcoKrabModel
extends RefCounted
## Модель кольчужника MOD-027 (`models/kolchuzhnik.glb`, заказ #2161, приёмка PR #2166, концепт ART-087) в сцене
## вместо процедурной формы KrabView (#2107, встройка #2186): 3 958 треугольников — тело с шестью ногами одним
## мешем (поверхность BODY — хитин с картами цвета и нормалей 1024², поверхность COLLAR — воротник гнёзд игл с
## палитрой 12×2; эмиссия верхних щитков #1A0804 и кончиков игл #8CF2FF — по второму UV), клешни Claw_L/Claw_R
## и десять игл Spine_01…10 — дочерними узлами с пивотами в корнях и гнёздах (notes MOD-027). Оси: pivot
## (0, 0, 0) на грунте под центром панциря, клешни смотрят в +Z, скелета нет. Игровой множитель ×1,25 —
## KrabView.SCALE узлом, как прежняя форма. Ноги шагает шейдер KrabView по разметке здесь: в COLOR вершины
## (байты 0…1) закодировано: r — (тренога × знак борта ±1 + 1) / 2, g — мягкий вес ноги (0 — панцирь и
## воротник, сетка на границе не рвётся), b — номер ноги / 6; поворот вокруг вертикали через корень ноги
## (HIPS), как leg_yaw прежней формы. Вес вершины: 1 у оси «корень → стопа» ближе LEG_D_IN, спад до 0 на
## LEG_D_OUT; выше LEG_TOP ног нет (воротник чист — проверено разбором GLB).
## Клешни поднимает узел (rotation.x = −raise · 0,9, как прежняя форма), иглы — узлы (видимость по
## EcoKrab.Crab.spines, рост масштабом от гнезда).

const GLB := "res://models/kolchuzhnik.glb"
## Бёдра (корни) и стопы ног из notes MOD-027 (порядок вида: 0–2 левый борт −X спереди назад, 3–5 правый +X).
const HIPS: Array[Vector3] = [
	Vector3(-0.343, 0.226, 0.146), Vector3(-0.352, 0.218, 0.010), Vector3(-0.330, 0.226, -0.160),
	Vector3(0.343, 0.226, 0.146), Vector3(0.352, 0.218, 0.009), Vector3(0.331, 0.227, -0.160)]
const FEET: Array[Vector3] = [
	Vector3(-0.722, 0.0, 0.349), Vector3(-0.891, 0.0, 0.053), Vector3(-0.887, 0.0, -0.267),
	Vector3(0.722, 0.0, 0.349), Vector3(0.890, 0.0, 0.054), Vector3(0.887, 0.0, -0.267)]
## Верх ног по высоте (выше — панцирь и воротник) и вес у оси ноги: 1 ближе LEG_D_IN, 0 дальше LEG_D_OUT (м).
const LEG_TOP := 0.24
const LEG_D_IN := 0.06
const LEG_D_OUT := 0.12
## Вынос ноги от корня до стопы по горизонтали (м) — нормировка подъёма стопы (как reach прежней формы).
const REACH := 0.55
## Поверхности тела: хитин с ногами и воротник гнёзд (буртики).
const SURF_BODY := 0
const SURF_COLLAR := 1
## Корни клешней в осях модели (пивоты узлов Claw_L/Claw_R, notes MOD-027) — ось подъёма клешни.
const CLAW_AT := {"Claw_L": Vector3(-0.294, 0.170, 0.282), "Claw_R": Vector3(0.295, 0.170, 0.282)}

## Массивы тела по поверхностям [BODY, COLLAR]: вершины, нормали, тангенсы (если есть), развёртки, индексы;
## разметка ног — legs (на вершину поверхности BODY: тренога×борт ±1 в x, вес 0…1 в y, номер ноги в z).
static var rest := [PackedVector3Array(), PackedVector3Array()]
static var norms := [PackedVector3Array(), PackedVector3Array()]
static var tangs := [PackedFloat32Array(), PackedFloat32Array()]
static var uvs := [PackedVector2Array(), PackedVector2Array()]
static var uv2s := [PackedVector2Array(), PackedVector2Array()]
static var tris := [PackedInt32Array(), PackedInt32Array()]
static var legs := PackedVector3Array()
static var tris_n := 0
## Клешни и иглы: меши (без материалов) и пивоты узлов GLB (корень клешни, гнездо иглы).
static var claw_mesh := {}        # "Claw_L"/"Claw_R" → ArrayMesh
static var spine_meshes: Array[ArrayMesh] = []   # по номеру гнезда 0…9 (Spine_01…10)
static var spine_at: Array[Vector3] = []
## Карты модели: цвет тела и клешней, нормали тела, свечение (второй UV), палитра игл и воротника.
static var skin: Texture2D = null
static var normal_map: Texture2D = null
static var glow_map: Texture2D = null
static var spine_skin: Texture2D = null


static func _static_init() -> void:
	var scene: PackedScene = load(GLB)
	var root := scene.instantiate()
	var all: Array = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		all.push_front(root)
	var spine_nodes := {}
	for mi in all:
		var n := String(mi.name)
		if mi.mesh.get_surface_count() == 2:
			_read_body(mi)
		elif n in CLAW_AT:
			claw_mesh[n] = _read_part(mi)
		elif n.begins_with("Spine_"):
			spine_nodes[n] = mi
	spine_meshes.resize(10)
	spine_at.resize(10)
	for n in spine_nodes:
		var k := int(n.trim_prefix("Spine_")) - 1
		spine_meshes[k] = _read_part(spine_nodes[n])
		spine_at[k] = (spine_nodes[n] as Node3D).position
	root.free()


## Тело: две поверхности, карты материалов, разметка ног по осям HIPS → FEET (только поверхность BODY —
## воротник выше LEG_TOP, ему разметка не нужна).
static func _read_body(mi: MeshInstance3D) -> void:
	for s in 2:
		var arr := mi.mesh.surface_get_arrays(s)
		rest[s] = arr[Mesh.ARRAY_VERTEX]
		norms[s] = arr[Mesh.ARRAY_NORMAL]
		if arr[Mesh.ARRAY_TANGENT] != null:
			tangs[s] = arr[Mesh.ARRAY_TANGENT]
		uvs[s] = arr[Mesh.ARRAY_TEX_UV]
		uv2s[s] = arr[Mesh.ARRAY_TEX_UV2]
		tris[s] = arr[Mesh.ARRAY_INDEX]
		tris_n += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
		if s == SURF_BODY:
			skin = mat.albedo_texture
			normal_map = mat.normal_texture
		else:
			spine_skin = mat.albedo_texture
		if glow_map == null:
			glow_map = mat.emission_texture
	legs.resize(rest[SURF_BODY].size())
	for i in rest[SURF_BODY].size():
		legs[i] = _classify(rest[SURF_BODY][i])


## Меш части (клешня, игла) — одна поверхность, массивы как есть (COLOR с нулевой разметкой добавляет вид,
## чтобы общий шейдер не читал COLOR=vec4(1)).
static func _read_part(mi: MeshInstance3D) -> ArrayMesh:
	var arr := mi.mesh.surface_get_arrays(0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = arr[Mesh.ARRAY_VERTEX]
	arrays[Mesh.ARRAY_NORMAL] = arr[Mesh.ARRAY_NORMAL]
	arrays[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
	arrays[Mesh.ARRAY_TEX_UV2] = arr[Mesh.ARRAY_TEX_UV2]
	arrays[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	var zero := PackedColorArray()
	zero.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	arrays[Mesh.ARRAY_COLOR] = zero
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Разметка вершины p: (тренога × знак борта, вес, номер ноги) или нули — панцирь (выше LEG_TOP и вне осей).
static func _classify(p: Vector3) -> Vector3:
	if p.y >= LEG_TOP:
		return Vector3.ZERO
	var best := -1
	var best_d := LEG_D_OUT
	for k in 6:
		var d := _axis_dist(p, HIPS[k], FEET[k])
		if d < best_d:
			best_d = d
			best = k
	if best < 0:
		return Vector3.ZERO
	var sx := -1.0 if best < 3 else 1.0
	return Vector3(sx * float(tripod(best)), 1.0 - smoothstep(LEG_D_IN, LEG_D_OUT, best_d), float(best))


## Тренога ноги k: противофаза чётных (0, 2, 4) и нечётных (1, 3, 5) — как leg_step вида.
static func tripod(k: int) -> int:
	return 1 if (int(k / 3.0) + k % 3) % 2 == 0 else -1


## Расстояние от p до отрезка a — b (ось ноги корень → стопа).
static func _axis_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Меш тела с разметкой ног в COLOR для шейдера KrabView: поверхность BODY — хитин (mat_body), поверхность
## COLLAR — воротник (mat_collar, разметки нет — нулевой COLOR, чтобы шейдер не читал COLOR=vec4(1)).
## Массивы — из GLB (нормали, тангенсы, обе развёртки); запас рамки — на шаг ног. Собирается один раз, общий
## для пересборок мира (материалы подменяются).
static var _cached: ArrayMesh = null


static func mesh(mat_body: ShaderMaterial, mat_collar: ShaderMaterial) -> ArrayMesh:
	if _cached != null:
		_cached.surface_set_material(SURF_BODY, mat_body)
		_cached.surface_set_material(SURF_COLLAR, mat_collar)
		return _cached
	var out := ArrayMesh.new()
	for s in 2:
		var n: int = rest[s].size()
		var paint := PackedColorArray()
		paint.resize(n)
		if s == SURF_BODY:
			for i in n:
				var l := legs[i]
				paint[i] = Color(l.x * 0.5 + 0.5, l.y, l.z / 6.0, 1.0)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = rest[s]
		arrays[Mesh.ARRAY_NORMAL] = norms[s]
		if not tangs[s].is_empty():
			arrays[Mesh.ARRAY_TANGENT] = tangs[s]
		arrays[Mesh.ARRAY_COLOR] = paint
		arrays[Mesh.ARRAY_TEX_UV] = uvs[s]
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s[s]
		arrays[Mesh.ARRAY_INDEX] = tris[s]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(SURF_BODY, mat_body)
	out.surface_set_material(SURF_COLLAR, mat_collar)
	# ноги шагают в шейдере (размах ±0,2 м, подъём стопы) — запас к рамке модели (габарит ±0,91 × 0,57 × ±0,5)
	out.custom_aabb = AABB(Vector3(-1.05, -0.05, -0.65), Vector3(2.1, 0.8, 1.3))
	_cached = out
	return out


## Сколько вершин с весом ноги выше wmin (для тестов разметки).
static func leg_verts(k: int, wmin := 0.5) -> int:
	var n := 0
	for i in legs.size():
		if int(legs[i].z + 0.5) == k and legs[i].y >= wmin:
			n += 1
	return n


## Вершина i поверхности BODY в позе (phase — фаза шага t · KrabView.HOP_RATE, stride — доля шага 0…1):
## то же движение делает шейдер KrabView (формулы совпадают, сверены тестом). swing/lift — KrabView.LEG_SWING/
## LEG_LIFT. Поворот вокруг вертикали через корень ноги (как leg_yaw прежней формы), подъём стопы
## пропорционален горизонтальному выносу от корня (out / REACH).
static func posed(i: int, phase: float, stride: float, swing: float, lift_h: float) -> Vector3:
	var r: Vector3 = rest[SURF_BODY][i]
	var l := legs[i]
	var w := l.y
	if w <= 0.0:
		return r
	var k := int(l.z + 0.5)
	var sx := -1.0 if k < 3 else 1.0
	var tri := l.x * sx
	var s := sin(phase) * tri * stride
	var ang := -sx * s * swing * w
	var h: Vector3 = HIPS[k]
	var d := r - h
	var c := cos(ang)
	var sn := sin(ang)
	var out := h + Vector3(d.x * c + d.z * sn, d.y, -d.x * sn + d.z * c)
	var lift := maxf(0.0, cos(phase) * tri) * stride
	out.y += lift * lift_h * clampf(Vector2(d.x, d.z).length() / REACH, 0.0, 1.0) * w
	return out
