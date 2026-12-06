class_name EcoSvetlyakModel
extends RefCounted
## Модель светляка-полосника MOD-031 (`models/svetlyak.glb`, заказ #2196, приёмка PR #2197, концепт ART-011)
## в сцене вместо процедурного веретена EcoFishLook (#2107, встройка #2198): 144 треугольника, одна сетка одним
## узлом, один примитив, карты цвета и эмиссии 512². Оси модели: pivot (0, 0, 0) в центре тела, нос (рот-фильтр)
## смотрит в +Z, спина +Y. Скелета нет: хвост-лента гнёт вершинный шейдер FishView бегущей волной к кончику
## (двойник — tail_bend здесь, сверяется тестом), разметка — из notes MOD-031 («Ориентиры для встройки»).
## Полосы и блики глаз выделены в карте эмиссии нейтральной маской: в игре их цвет — маска × цвет стаи
## (EcoFish.COLORS) × яркость тревоги (задаётся шейдером, фактор GLB не используется).

const GLB := "res://models/svetlyak.glb"
## Рот-фильтр (передняя точка, м по +Z) и длина тела с хвостом (м) — приёмка и notes MOD-031.
const MOUTH_Z := 0.267
const LEN := 0.7
## Маска хвоста: переход начинается у границы тела и ленты (Z = −0,30), полная амплитуда у кончика (−0,433).
const TAIL_FROM := -0.30
const TAIL_TIP := -0.433
## Треугольников в меше и габарит (м) по приёмке — сверяет тест.
const TRIS := 144
const SIZE := Vector3(0.141, 0.192, 0.700)

## Массивы единственной поверхности и карты: цвет (тело + полосы), маска полос (эмиссия GLB).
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


## Доля изгиба точки с координатой z (0 впереди TAIL_FROM, 1 у кончика хвоста): квадрат доли пути — как
## tail_bend процедурной формы, разметка по notes. Двойник вершинного шейдера FishView.
static func tail_bend(z: float) -> float:
	var s := clampf((TAIL_FROM - z) / (TAIL_FROM - TAIL_TIP), 0.0, 1.0)
	return s * s


## Меш модели без материала (его ставит FishView — общий шейдер стай): собирается один раз, общий для всех
## стай и пересборок мира. Запас рамки — на волну хвоста, чтобы рыбка не пропадала у края экрана.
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
	out.custom_aabb = AABB(Vector3(-0.3, -0.3, TAIL_TIP - 0.1), Vector3(0.6, 0.6, MOUTH_Z - TAIL_TIP + 0.2))
	_cached = out
	return out
