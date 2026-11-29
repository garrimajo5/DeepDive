class_name EcoEelModel
extends RefCounted
## Модель стеклоуста MOD-025 (`models/stekloust.glb`, заказ #2124, приёмка PR #2128) в сцене вместо процедурных
## сфер EelView (#2107): 5 754 треугольника из 6 000 по заказу, один узел, два примитива — «ткани и глаза»
## (2 124, непрозрачные; эмиссия только у радужек — #E34D50) и оболочка с плавниками (3 630, прозрачная).
## Оси модели: пасть-присоска смотрит в +Z (кромка в z = 0), хвост до z = −5,0, pivot на кромке присоски.
## Скелета нет: тело гнёт шейдер EelView по цепи звеньев мира (пасть + segs[1..13]) — формула та же, что
## `deform` здесь (сверяется тестом); присоска расплющивается у стекла (flat), голова дышит (breath).
## Пасть впереди точки головы мира (segs[0] — середина головы): процедурное кольцо присоски стояло в +0,56 м
## (RING_AT) — цепь хребта в шейдере начинается с пасти (MOUTH_Z), чтобы модель встала ртом туда же.

const GLB := "res://models/stekloust.glb"
## Длина тела от кромки присоски до кончика хвоста (м) и зона чаши присоски по −z (notes MOD-025).
const LEN := 5.0
const SUCK_Z := 0.176
## Пасть впереди точки головы мира (как RING_AT процедурной формы).
const MOUTH_Z := 0.56
## Центры глаз в осях модели (notes MOD-025) — для пятна глаз вдали (EelView).
const EYES: Array[Vector3] = [Vector3(-0.2665, 0.1279, -0.3105), Vector3(0.2716, 0.132, -0.3161)]
## Свечение радужек — emissiveFactor GLB (#E34D50, уже linear).
const EYE_GLOW := Color(0.7681511, 0.0742136, 0.0802198)
## Точек хребта в шейдере: пасть + segs[1..13] мира.
const CHAIN := 14
## Ширина (BREATH_W) и высота (BREATH_H) вдоха головы и длина затухания от пасти (м) — как в шейдере.
const BREATH_W := 0.06
const BREATH_H := 0.04
const BREATH_LEN := 0.8
## Поверхности меша: непрозрачная (ткани, глаза) и оболочка (прозрачная).
const OPAQUE := 0
const SHELL := 1

## Массивы вершин/нормалей/развёртки/индексов по поверхностям [OPAQUE, SHELL] и треугольников всего.
static var verts: Array = []
static var norms: Array = []
static var uvs: Array = []
static var tris: Array = []
static var tris_n := 0
## Карты модели: цвет тканей, маска радужек, цвет и альфа оболочки.
static var skin: Texture2D = null
static var glow: Texture2D = null
static var membrane: Texture2D = null


static func _static_init() -> void:
	var scene: PackedScene = load(GLB)
	var body := scene.instantiate()
	var mi := body.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	verts.resize(2)
	norms.resize(2)
	uvs.resize(2)
	tris.resize(2)
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var mat := mi.mesh.surface_get_material(s) as StandardMaterial3D
		var slot := SHELL if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else OPAQUE
		verts[slot] = arr[Mesh.ARRAY_VERTEX]
		norms[slot] = arr[Mesh.ARRAY_NORMAL]
		uvs[slot] = arr[Mesh.ARRAY_TEX_UV]
		tris[slot] = arr[Mesh.ARRAY_INDEX]
		tris_n += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		if slot == SHELL:
			membrane = mat.albedo_texture
		else:
			skin = mat.albedo_texture
			glow = mat.emission_texture
	body.free()


## Доля чаши присоски у вершины модели: 1 внутри чаши (z ≥ −SUCK_Z), мягкий спад до 0 за 0,12 м ниже.
static func suck_k(z: float) -> float:
	return smoothstep(-SUCK_Z - 0.124, -SUCK_Z, z)


## Вес вдоха головы: 1 у пасти, мягкий спад до 0 на BREATH_LEN м вдоль тела.
static func breath_k_at(dm: float) -> float:
	return 1.0 - smoothstep(0.0, BREATH_LEN, dm)


## Длина цепи хребта (м) — по ней растяжка модели (chain длиннее тела — тело тянется).
static func chain_len(chain: PackedVector3Array) -> float:
	var out := 0.0
	for k in CHAIN - 1:
		out += chain[k].distance_to(chain[k + 1])
	return out


## Вершина v модели (оси GLB) на цепи хребта chain (оси головы: chain[0] — пасть, дальше — segs[1..13] мира):
## то же движение делает шейдер EelView (формулы совпадают, сверены тестом). flat — (ширина, толщина)
## расплющенной присоски, breath — доля вдоха головы (−1,6…1,6).
static func deform(v: Vector3, chain: PackedVector3Array, flat: Vector2, breath: float) -> Vector3:
	var p := v
	var suck := suck_k(v.z)
	p.x *= lerpf(1.0, flat.x, suck)
	p.y *= lerpf(1.0, flat.x, suck)
	p.z *= lerpf(1.0, flat.y, suck)
	var dm := clampf(-p.z, 0.0, LEN)
	var bw := breath_k_at(dm)
	p.x *= 1.0 + breath * BREATH_W * bw
	p.y *= 1.0 + breath * BREATH_H * bw
	var need := dm * chain_len(chain) / LEN
	var at := chain[0]
	var dir := (chain[0] - chain[1]).normalized()
	for k in CHAIN - 1:
		var d := chain[k + 1] - chain[k]
		var len := d.length()
		if need <= len or k == CHAIN - 2:
			var f := clampf(need / len, 0.0, 1.0) if len > 1e-5 else 0.0
			at = chain[k].lerp(chain[k + 1], f)
			var t0 := -d / len if len > 1e-5 else Vector3(0, 0, 1)
			var t1 := (chain[k] - chain[mini(k + 2, CHAIN - 1)]).normalized()
			dir = (t1 + (t0 - t1) * f).normalized()
			break
		need -= len
	var side := Vector3.UP.cross(dir) if absf(dir.y) < 0.98 else Vector3.RIGHT.cross(dir)
	side = side.normalized()
	var up := dir.cross(side)
	return at + side * p.x + up * p.y


## Меш модели из двух поверхностей без материалов (их ставит EelView — у каждого стеклоуста свои параметры
## цепи): собирается один раз, общий для всех видов и пересборок мира. Запас рамки — на изгиб хвоста и
## расплющенную присоску, чтобы тело не пропадало у края экрана.
static var _cached: ArrayMesh = null


static func mesh() -> ArrayMesh:
	if _cached != null:
		return _cached
	var out := ArrayMesh.new()
	for s in 2:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts[s]
		arrays[Mesh.ARRAY_NORMAL] = norms[s]
		arrays[Mesh.ARRAY_TEX_UV] = uvs[s]
		arrays[Mesh.ARRAY_INDEX] = tris[s]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.custom_aabb = AABB(Vector3(-4.0, -3.0, -7.0), Vector3(8.0, 6.0, 8.5))
	_cached = out
	return out
