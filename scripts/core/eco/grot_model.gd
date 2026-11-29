class_name EcoGrotModel
extends RefCounted
## Модель гротовика MOD-026 (`models/grotovik.glb`, заказ #2140, приёмка PR #2157, концепт ART-086) в сцене вместо
## процедурной формы GrotView (#2107): 6 635 треугольников, один меш, карты цвета и нормалей 1024², эмиссия 8×2
## на втором UV-канале (кончики огнецвета #F6AE55, глаза #EFC768). Оси модели совпадают с формой: y вверх от
## подошв, голова в +Z, pivot в центре купола на уровне кромки — это «низ панциря» мира (EcoGrot.body_y),
## basis/origin Walker подходят без пересчёта. Скелета нет: ноги шагает шейдер GrotView по разметке здесь —
## в цвете вершины (цвета меша — байты 0…1, поэтому закодировано): COLOR.r = (тренога ±1 + 1) / 2 (как leg_step
## процедурной формы), COLOR.g = мягкий вес ноги (0 — тело; граница нога/купол гнума частично, сетка не рвётся),
## COLOR.b = номер ноги / 6; поворот вокруг бедра (HIPS из notes MOD-026).
## Вес вершины: 1 у оси «корень → стопа» своей ноги ближе LEG_D_IN, спад до 0 на LEG_D_OUT (ниже LEG_TOP — выше
## только купол и риф). Голова под передним ободом в ноги не попадает (проверено разбором: 0 вершин z > 2,3).

const GLB := "res://models/grotovik.glb"
## Верх ног по высоте (выше — только купол и риф) и вес у оси ноги: 1 ближе LEG_D_IN, 0 дальше LEG_D_OUT (м).
const LEG_TOP := 0.30
const LEG_D_IN := 0.18
const LEG_D_OUT := 0.32
## Перепад бедро → подошва (м) — для подъёма стопы пропорционально глубине под бедром (как inv_drop формы).
const DROP := 1.25
## Бёдра ног из notes MOD-026 (порядок вида: 0–2 левый борт −X спереди назад, 3–5 правый +X) — оси поворота.
const HIPS: Array[Vector3] = [
	Vector3(-1.431, 0.116, 1.449), Vector3(-1.704, 0.129, 0.266), Vector3(-1.422, 0.146, -1.263),
	Vector3(1.589, 0.119, 1.227), Vector3(1.733, 0.130, 0.260), Vector3(1.530, 0.131, -1.248)]
## Стопы тех же ног (центры нижнего сечения по notes) — оси для разметки и опорные точки для тестов.
const FEET: Array[Vector3] = [
	Vector3(-1.931, -1.075, 2.183), Vector3(-2.578, -1.128, 0.060), Vector3(-2.029, -1.070, -1.978),
	Vector3(2.371, -1.134, 1.428), Vector3(2.606, -1.077, 0.088), Vector3(2.288, -1.131, -1.750)]

## Массивы модели: вершины, нормали, тангенсы, развёртки цвета и эмиссии, индексы; разметка — в legs
## (на вершину: тренога ±1 в x, вес 0…1 в y, номер ноги в z; тело — нули).
static var rest := PackedVector3Array()
static var norms := PackedVector3Array()
static var tangs := PackedFloat32Array()
static var uvs := PackedVector2Array()
static var uv2s := PackedVector2Array()
static var tris := PackedInt32Array()
static var legs := PackedVector3Array()
static var tris_n := 0
## Карты модели: цвет, нормали и свечение (второй UV) — в шейдер GrotView.
static var skin: Texture2D = null
static var normal_map: Texture2D = null
static var glow_map: Texture2D = null


static func _static_init() -> void:
	var scene: PackedScene = load(GLB)
	var body := scene.instantiate()
	var mi := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	rest = arr[Mesh.ARRAY_VERTEX]
	norms = arr[Mesh.ARRAY_NORMAL]
	if arr[Mesh.ARRAY_TANGENT] != null:
		tangs = arr[Mesh.ARRAY_TANGENT]
	uvs = arr[Mesh.ARRAY_TEX_UV]
	uv2s = arr[Mesh.ARRAY_TEX_UV2]
	tris = arr[Mesh.ARRAY_INDEX]
	tris_n = tris.size() / 3
	var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
	skin = mat.albedo_texture
	normal_map = mat.normal_texture
	glow_map = mat.emission_texture
	legs.resize(rest.size())
	for i in rest.size():
		legs[i] = _classify(rest[i])
	body.free()


## Разметка вершины p: (тренога, вес, номер ноги) или нули — тело (купол, риф, голова, глаза).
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
	return Vector3(float(tripod(best)), 1.0 - smoothstep(LEG_D_IN, LEG_D_OUT, best_d), float(best))


## Тренога ноги k: противофаза чётных (0, 2, 4) и нечётных (1, 3, 5) — как leg_step вида.
static func tripod(k: int) -> int:
	return 1 if (int(k / 3.0) + k % 3) % 2 == 0 else -1


## Расстояние от p до отрезка a — b (ось ноги бедро → стопа).
static func _axis_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Сколько вершин с весом ноги выше wmin (для тестов разметки).
static func leg_verts(k: int, wmin := 0.5) -> int:
	var n := 0
	for i in legs.size():
		if int(legs[i].z + 0.5) == k and legs[i].y >= wmin:
			n += 1
	return n


## Меш модели с разметкой в COLOR для шейдера GrotView (mat — общий материал вида). Массивы — из GLB
## (нормали, тангенсы, обе развёртки), плюс COLOR с разметкой (цвета вершин — байты 0…1: тренога (x + 1) / 2,
## вес как есть, номер ноги / 6); запас рамки — на шаг ног и вдох купола.
static var _cached: ArrayMesh = null


static func mesh(mat: ShaderMaterial) -> ArrayMesh:
	if _cached != null:
		_cached.surface_set_material(0, mat)
		return _cached
	var n := rest.size()
	var paint := PackedColorArray()
	paint.resize(n)
	for i in n:
		var l := legs[i]
		paint[i] = Color(l.x * 0.5 + 0.5, l.y, l.z / 6.0, 1.0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = rest
	arrays[Mesh.ARRAY_NORMAL] = norms
	if not tangs.is_empty():
		arrays[Mesh.ARRAY_TANGENT] = tangs
	arrays[Mesh.ARRAY_COLOR] = paint
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = tris
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, mat)
	# ноги шагают в шейдере (размах ±0,35 м, подъём стопы), купол дышит — запас к рамке модели
	out.custom_aabb = AABB(Vector3(-3.3, -1.35, -3.5), Vector3(6.6, 3.0, 7.0))
	_cached = out
	return out


## Вершина i модели в позе (phase — фаза шага t·LEG_RATE, stride — доля шага 0…1, tuck — сжатие спрятанных ног,
## breath — масштаб вдоха купола (x, y)) — то же движение делает шейдер GrotView (формулы совпадают, сверены
## тестом). swing/lift — GrotView.LEG_SWING/LEG_LIFT.
static func posed(i: int, phase: float, stride: float, tuck: float, breath: Vector2, swing: float,
		lift_h: float) -> Vector3:
	var r := rest[i]
	var l := legs[i]
	var w := l.y
	if w <= 0.0:
		return Vector3(r.x * breath.x, r.y * breath.y, r.z)
	var k := int(l.z + 0.5)
	var sx := sin(phase) * l.x * stride
	var sy := maxf(0.0, cos(phase) * l.x) * stride
	var ang := -sx * swing * w
	var h: Vector3 = HIPS[k]
	var d := r - h
	var c := cos(ang)
	var sn := sin(ang)
	var out := h + Vector3(d.x, d.y * c - d.z * sn, d.y * sn + d.z * c)
	out.y += sy * lift_h * clampf(-d.y / DROP, 0.0, 1.0) * w
	out.y *= lerpf(1.0, tuck, w)
	return out
