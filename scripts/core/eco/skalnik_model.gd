class_name EcoSkalnikModel
extends RefCounted
## Модель скальника MOD-030 (`models/skalnik.glb`, заказ #2178, приёмка PR #2191, концепт ART-088) в сцене
## вместо процедурной формы SkalnikView (#2107, встройка #2193): 4 584 треугольника — мантия с рогами и
## восемь щупалец одним мешем (поверхность SKIN — кожа с картами цвета и нормалей 1024², эмиссия #1F0805 по
## второму UV; поверхность SUCKERS — 28 чашечек-присосок #A48A7B одним цветом). Оси: pivot (0, 0, 0) на
## грунте под центром мантии, голова в +Z, скелета нет. Щупальца колышет, поджимает у камня, тянет на ходу
## и кладёт на дно шейдер SkalnikView по разметке здесь: в COLOR вершины закодировано: r — доля вдоль
## щупальца (0 у корня, 1 у кончике), g — мягкий вес щупальца (0 — мантия, сетка на границе не рвётся),
## b — номер щупальца / 8, a — ритм колыхания (SkalnikView.arm_rate). Цепочки щупалец (корень → три точки
## → контакт) — из notes MOD-030 («Точки для рига»), порядок: 0–3 левый борт −X спереди назад, 4–7 правый
## +X. Разброс длин и толщин (Б4, EcoVary) вносится в геометрию при сборке меша (растяжение вдоль оси
## корень → контакт и поперёк, нормали — обратным преобразованием); разброс ритма — в COLOR.a.

const GLB := "res://models/skalnik.glb"
## Цепочки щупалец (корень, три точки, контакт у кончика) из notes MOD-030; −X 1…4, затем +X 1…4.
const CHAINS := [
	[Vector3(-0.139, 0.288, 0.409), Vector3(-0.251, 0.304, 0.535), Vector3(-0.325, 0.239, 0.644), Vector3(-0.348, 0.080, 0.770), Vector3(-0.671, 0.0, 0.833)],
	[Vector3(-0.185, 0.283, 0.350), Vector3(-0.360, 0.299, 0.384), Vector3(-0.630, 0.187, 0.443), Vector3(-0.830, 0.071, 0.485), Vector3(-0.993, 0.0, 0.526)],
	[Vector3(-0.189, 0.258, 0.195), Vector3(-0.431, 0.297, 0.229), Vector3(-0.690, 0.186, 0.221), Vector3(-0.860, 0.079, 0.195), Vector3(-0.939, 0.0, 0.033)],
	[Vector3(-0.189, 0.221, 0.087), Vector3(-0.411, 0.302, 0.050), Vector3(-0.608, 0.257, -0.004), Vector3(-0.720, 0.124, -0.097), Vector3(-0.681, 0.0, -0.268)],
	[Vector3(0.139, 0.288, 0.409), Vector3(0.251, 0.304, 0.535), Vector3(0.325, 0.239, 0.644), Vector3(0.348, 0.080, 0.770), Vector3(0.671, 0.0, 0.832)],
	[Vector3(0.185, 0.283, 0.350), Vector3(0.360, 0.299, 0.384), Vector3(0.630, 0.187, 0.443), Vector3(0.830, 0.071, 0.485), Vector3(0.993, 0.0, 0.526)],
	[Vector3(0.189, 0.257, 0.195), Vector3(0.431, 0.299, 0.229), Vector3(0.690, 0.185, 0.221), Vector3(0.860, 0.078, 0.195), Vector3(0.933, 0.0, 0.033)],
	[Vector3(0.189, 0.221, 0.087), Vector3(0.411, 0.303, 0.050), Vector3(0.608, 0.257, -0.004), Vector3(0.720, 0.124, -0.097), Vector3(0.681, 0.0, -0.268)],
]
## Ориентир мантии (notes MOD-030): вершины внутри эллипсоида — тело, им разметка не нужна.
const MANTLE_C := Vector3(0.0, 0.39, 0.03)
const MANTLE_S := Vector3(0.355, 0.26, 0.53)
## Вес вершины щупальца: 1 у цепочки ближе D_IN, спад до 0 на D_OUT (м; калибровано разбором GLB — толщина
## щупалец 0,05…0,10 м, подол мантии дальше 0,17 от цепочек).
const D_IN := 0.05
const D_OUT := 0.16
## Поверхности модели: кожа с картами и чашечки-присоски одним цветом.
const SURF_SKIN := 0
const SURF_SUCKERS := 1

## Массивы по поверхностям [SKIN, SUCKERS]: вершины (после разброса Б4), нормали, тангенсы, развёртки,
## индексы; разметка щупалец — paint (на вершину обеих поверхностей: r — доля вдоль, g — вес, b — номер/8,
## a — ритм).
static var rest := [PackedVector3Array(), PackedVector3Array()]
static var norms := [PackedVector3Array(), PackedVector3Array()]
static var tangs := [PackedFloat32Array(), PackedFloat32Array()]
static var uvs := [PackedVector2Array(), PackedVector2Array()]
static var uv2s := [PackedVector2Array(), PackedVector2Array()]
static var tris := [PackedInt32Array(), PackedInt32Array()]
static var paint := [PackedColorArray(), PackedColorArray()]
static var tris_n := 0
## Карты модели: цвет кожи, нормали, свечение (второй UV). Чашечки — одним цветом (материал GLB).
static var skin: Texture2D = null
static var normal_map: Texture2D = null
static var glow_map: Texture2D = null
static var sucker_color := Color(0.643, 0.541, 0.482)   # #A48A7B из GLB


static func _static_init() -> void:
	var scene: PackedScene = load(GLB)
	var root := scene.instantiate()
	var mi := root as MeshInstance3D
	if mi == null:
		mi = root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	for s in 2:
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		rest[s] = v.duplicate()
		norms[s] = n.duplicate()
		if arr[Mesh.ARRAY_TANGENT] != null:
			tangs[s] = arr[Mesh.ARRAY_TANGENT]
		uvs[s] = arr[Mesh.ARRAY_TEX_UV]
		uv2s[s] = arr[Mesh.ARRAY_TEX_UV2]
		tris[s] = arr[Mesh.ARRAY_INDEX]
		tris_n += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
		if s == SURF_SKIN:
			skin = mat.albedo_texture
			normal_map = mat.normal_texture
			glow_map = mat.emission_texture
		else:
			sucker_color = mat.albedo_color
	root.free()
	_mark_and_vary()


## Разметка обеих поверхност и разброс Б4 в геометрию (один раз при загрузке класса). Работа на новых
## массивах — Packed*Array с CoW, перезапись по индексу общего массива отцепила бы его от rest.
static func _mark_and_vary() -> void:
	for s in 2:
		var src_v: PackedVector3Array = rest[s]
		var src_n: PackedVector3Array = norms[s]
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		v.resize(src_v.size())
		n.resize(src_n.size())
		var p := PackedColorArray()
		p.resize(src_v.size())
		for i in src_v.size():
			var c := _classify(src_v[i])
			p[i] = c
			var pos := src_v[i]
			var nor := src_n[i]
			if c.g > 0.0:
				var varied := _varied(pos, nor, int(c.b * 8.0 + 0.5), c.g)
				pos = varied[0]
				nor = varied[1]
			v[i] = pos
			n[i] = nor
		rest[s] = v
		norms[s] = n
		paint[s] = p


## Разметка вершины p: Color(u, вес, номер щупальца / 8, ритм); мантия и подол — Color(0, 0, 0, 1).
static func _classify(p: Vector3) -> Color:
	var e := (p - MANTLE_C) / MANTLE_S
	if e.length_squared() < 1.0:
		return Color(0.0, 0.0, 0.0, 1.0)
	var best := -1
	var best_d := D_OUT
	var best_u := 0.0
	for a in 8:
		var du := _chain_dist_u(p, CHAINS[a])
		if du.x < best_d:
			best_d = du.x
			best = a
			best_u = du.y
	if best < 0:
		return Color(0.0, 0.0, 0.0, 1.0)
	var w := 1.0 - smoothstep(D_IN, D_OUT, best_d)
	return Color(best_u, w, float(best) / 8.0, SkalnikView.arm_rate(best))


## Расстояние до цепочки и доля вдоль неё (0 у корня, 1 у контакте) — x и y результата.
static func _chain_dist_u(p: Vector3, chain: Array) -> Vector2:
	var total := 0.0
	var lens := PackedFloat32Array()
	for i in chain.size() - 1:
		var l: float = (chain[i + 1] as Vector3).distance_to(chain[i])
		lens.append(l)
		total += l
	var best := INF
	var best_u := 0.0
	var acc := 0.0
	for i in chain.size() - 1:
		var a: Vector3 = chain[i]
		var ab: Vector3 = chain[i + 1] - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
			best_u = (acc + lens[i] * t) / total
		acc += lens[i]
	return Vector2(best, best_u)


## Разброс Б4: [новая позиция, новая нормаль] — длина щупальца × arm_reach вдоль оси корень → контакт,
## толщина × arm_thick поперёк; смешение по весу w, нормаль — обратным диагональным преобразованием.
static func _varied(p: Vector3, n: Vector3, a: int, w: float) -> Array:
	var root: Vector3 = CHAINS[a][0]
	var tip: Vector3 = CHAINS[a][-1]
	var axis := tip - root
	axis.y = 0.0
	axis = axis.normalized()
	var v := p - root
	var along := v.dot(axis)
	var perp := v - axis * along
	var reach := SkalnikView.arm_reach(a)
	var thick := SkalnikView.arm_thick(a)
	var out := root + axis * (along * reach) + perp * thick
	var nn := (axis * (n.dot(axis) / reach) + (n - axis * n.dot(axis)) / thick).normalized()
	return [p.lerp(out, w), n.lerp(nn, w).normalized()]


## Ось щупальца a в горизонтали (корень → контакт, нормированная) — для перпендикуляра колыхания.
static func arm_axis(a: int) -> Vector2:
	var root: Vector3 = CHAINS[a][0]
	var tip: Vector3 = CHAINS[a][-1]
	return Vector2(tip.x - root.x, tip.z - root.z).normalized()


## Меш модели с разметкой щупалец в COLOR для шейдера SkalnikView: поверхность SKIN — кожа (mat_skin),
## SUCKERS — чашечки (mat_suckers, та же разметка — они сидят на щупальцах). Массивы — из GLB (нормали,
## тангенсы, обе развёртки); запас рамки — на колыхание, отставание на ходу и подъём над дном. Собирается
## один раз, общий для пересборок мира (материалы подменяются).
static var _cached: ArrayMesh = null


static func mesh(mat_skin: ShaderMaterial, mat_suckers: ShaderMaterial) -> ArrayMesh:
	if _cached != null:
		_cached.surface_set_material(SURF_SKIN, mat_skin)
		_cached.surface_set_material(SURF_SUCKERS, mat_suckers)
		return _cached
	var out := ArrayMesh.new()
	for s in 2:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = rest[s]
		arrays[Mesh.ARRAY_NORMAL] = norms[s]
		if not tangs[s].is_empty():
			arrays[Mesh.ARRAY_TANGENT] = tangs[s]
		arrays[Mesh.ARRAY_COLOR] = paint[s]
		arrays[Mesh.ARRAY_TEX_UV] = uvs[s]
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s[s]
		arrays[Mesh.ARRAY_INDEX] = tris[s]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(SURF_SKIN, mat_skin)
	out.surface_set_material(SURF_SUCKERS, mat_suckers)
	# колыхание ±0,3, trail до 1,1 назад, подъём над дном — запас к рамке модели (±1,0 × 0,65 × −0,47…0,85)
	out.custom_aabb = AABB(Vector3(-2.4, -0.05, -2.0), Vector3(4.8, 1.6, 4.6))
	_cached = out
	return out


## Сколько вершин щупальца a с весом выше wmin (для тестов разметки).
static func arm_verts(a: int, wmin := 0.5) -> int:
	var n := 0
	for i in paint[SURF_SKIN].size():
		var c: Color = paint[SURF_SKIN][i]
		if int(c.b * 8.0 + 0.5) == a and c.g >= wmin:
			n += 1
	return n


## Горизонтальный вынос от корня самой дальней вершины щупальца a с u > 0,85 (после разброса; для Б4).
static func arm_tip_reach(a: int) -> float:
	var root: Vector3 = CHAINS[a][0]
	var best := 0.0
	for i in paint[SURF_SKIN].size():
		var c: Color = paint[SURF_SKIN][i]
		if int(c.b * 8.0 + 0.5) == a and c.g >= 0.5 and c.r > 0.85:
			var v: Vector3 = rest[SURF_SKIN][i]
			best = maxf(best, Vector2(v.x - root.x, v.z - root.z).length())
	return best


## Вершина i поверхности surf в позе (t — время мира, spread — поджатие 0,55…1, trail — отставание назад в
## осях модели 0…1, floor_h — высота дна под щупальцами относительно позы скальника): то же движение делает
## шейдер SkalnikView (формулы совпадают, сверены тестом). Числа — SkalnikView.WAVE_AMP/TRAIL_MAX.
static func posed(surf: int, i: int, t: float, spread: float, trail: Vector2, floor_h: PackedFloat32Array) -> Vector3:
	var p: Vector3 = rest[surf][i]
	var c: Color = paint[surf][i]
	var w := c.g
	if w <= 0.0:
		return p
	var a := int(c.b * 8.0 + 0.5)
	var u := c.r
	var root: Vector3 = CHAINS[a][0]
	var s := 1.0 - (1.0 - spread) * w * u
	p = Vector3(root.x + (p.x - root.x) * s, p.y, root.z + (p.z - root.z) * s)
	p = Vector3(p.x - trail.x * u * SkalnikView.TRAIL_MAX * w, p.y, p.z - trail.y * u * SkalnikView.TRAIL_MAX * w)
	var axis := arm_axis(a)
	var perp := Vector2(-axis.y, axis.x)
	var wv := sin(t * 2.5 * c.a + float(a) + u * 3.5) * (SkalnikView.WAVE_AMP * u) * w
	p = Vector3(p.x + perp.x * wv, p.y, p.z + perp.y * wv)
	var lift := maxf(0.0, floor_h[a] + 0.06 - p.y) * smoothstep(0.2, 0.6, u) * w
	p.y += lift
	return p
