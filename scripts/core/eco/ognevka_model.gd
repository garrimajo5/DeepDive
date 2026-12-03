class_name EcoOgnevkaModel
extends RefCounted
## Модель огнёвки MOD-031 (`models/ognevka.glb`, заказ #2196, приёмка PR #2197, концепт ART-011) в сцене вместо
## процедурной капсулы OgnevkaView (#2107, встройка #2198): 100 треугольников, одна сетка одним узлом, один
## примитив, карты цвета и эмиссии 512². Оси модели: pivot (0, 0, 0) в центре тела, нос +Z, спина +Y. Скелета
## нет: гребок (пульсация длины тела) и колебание двух усиков-лент гнёт вершинный шейдер OgnevkaView по
## разметке здесь (основания и кончики усиков, линия бахромы — notes MOD-031, «Ориентиры для встройки»).
## Тёплые пятна на панцире и у оснований усиков выделены в карте эмиссии: в игре свечение #FF8A3C задаётся
## шейдером (фактор GLB не используется — красноватый #FF410C читается как знак хищника).

const GLB := "res://models/ognevka.glb"
## Длина тела с хвостом (м) по оси Z и габарит с усиками (м) — приёмка и notes MOD-031.
const BODY_Z0 := -0.122
const BODY_Z1 := 0.077
const TRIS := 100
const SIZE := Vector3(0.082, 0.113, 0.319)
## Усики-ленты: основания у носа и кончики (левый −X, правый +X) — ось колебания в шейдере.
const ANT_BASE_L := Vector3(-0.0046, 0.0151, 0.0774)
const ANT_BASE_R := Vector3(0.0046, 0.0151, 0.0774)
const ANT_TIP_L := Vector3(-0.0410, 0.0742, 0.1975)
const ANT_TIP_R := Vector3(0.0410, 0.0196, 0.1975)
## Дальний кончик хвоста и линия основания бахромы под корпусом (от носа к хвосту).
const TAIL_TIP := Vector3(0.0049, -0.0389, -0.1218)
const FRINGE: Array[Vector3] = [Vector3(0.0, 0.0, 0.0565), Vector3(0.0, -0.0110, -0.0087), Vector3(0.0, -0.0221, -0.0739)]

## Массивы единственной поверхности и карты: цвет (панцирь, пятна), маска пятен (эмиссия GLB).
static var verts := PackedVector3Array()
static var norms := PackedVector3Array()
static var uvs := PackedVector2Array()
static var tris := PackedInt32Array()
static var skin: Texture2D = null
static var mask: Texture2D = null


static func _static_init() -> void:
	var scene: PackedScene = load(GLB)
	var body := scene.instantiate()
	var mi := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	verts = arr[Mesh.ARRAY_VERTEX]
	norms = arr[Mesh.ARRAY_NORMAL]
	uvs = arr[Mesh.ARRAY_TEX_UV]
	tris = arr[Mesh.ARRAY_INDEX]
	var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
	skin = mat.albedo_texture
	mask = mat.emission_texture
	body.free()


## Вес усика у вершины p: доля пути от основания к кончику ближайшего усика (0 — не усик, 1 — кончик).
## Вершина считается усиком, если её проекция ложится на ось в пределах [0, 1] и недалеко от неё (ленты плоские,
## полуширина ~2 см). Двойник разметки в шейдере OgnevkaView.
static func antenna_k(p: Vector3) -> float:
	var best := 0.0
	for pair in [[ANT_BASE_L, ANT_TIP_L], [ANT_BASE_R, ANT_TIP_R]]:
		var base: Vector3 = pair[0]
		var d: Vector3 = pair[1] - base
		var l := d.length()
		var t := d / l
		var s := (p - base).dot(t) / l
		if s > 0.0 and s <= 1.05 and (p - base - t * (p - base).dot(t)).length() < 0.025:
			best = maxf(best, clampf(s, 0.0, 1.0))
	return best


## Меш модели без материала (его ставит OgnevkaView): собирается один раз, общий для всех станций.
## Запас рамки — на колебание усиков (кончики до z +0,1975 и ±0,02 м колебания) и сжатие гребка.
static var _cached: ArrayMesh = null


static func mesh() -> ArrayMesh:
	if _cached != null:
		return _cached
	var out := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = tris
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.custom_aabb = AABB(Vector3(-0.1, -0.1, BODY_Z0 - 0.05), Vector3(0.2, 0.2, 0.42))
	_cached = out
	return out
