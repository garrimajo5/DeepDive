class_name KrabView
extends Node3D
## Кольчужник в сцене: нора из пяти приплюснутых камней (#4f4a5c, гранёные) — процедурная, как прежде; тело —
## моделью MOD-027 (EcoKrabModel: панцирь с шестью ногами одним мешем, 2 508 треугольников, карты цвета и
## нормалей 1024², эмиссия щитков #1A0804 по второму UV), клешни — узлы Claw_L/Claw_R модели (поднимаются на
## 0,9 · raise, пивот в корне клешни), иглы ежей на панцире — узлы Spine_01…10 модели (пивот в гнезде): видны
## первые EcoKrab.Crab.spines, вплетённая игла вырастает из гнезда за SPINE_RISE (доля spine_k, по времени
## мира), а не появляется за кадр. Тело в 1,25 раза крупнее (SCALE узлом, как прежняя форма), на ходу
## подпрыгивает до HOP = 3 см — размах по доле хода (hop: полный с HOP_FULL м/с), трогаясь и вставая, шаг
## мельче, а не включается и пропадает за кадр. Муть у дна из-под ног и от клешней (EcoKrabDust) — дочерний
## MultiMesh «Муть» в мировых координатах, общий шейдер EcoShaders.MIST (INK), бурый цвет EcoKrabDust.COLOR/LIT.
## Ноги шагает шейдер по разметке EcoKrabModel (COLOR вершины: тренога × знак борта, вес, номер ноги) — две
## тройки вразнобой до LEG_SWING рад вокруг корня ноги, вперёд — с подъёмом стопы до LEG_LIFT м, ритм HOP_RATE;
## размах — по доле хода, как подскок. Стоит — ноги на месте. Корабль дальше LEG_FAR — ноги не шагают.
## Вызовы отрисовки: нора 1, тело 2 (хитин и воротник), клешни 2, иглы до 10, муть 1.
## «Экономно» (Б6, `set_lite`): модель одна на оба уровня — 3 958 треугольников единственного кольчужника в
## бюджете даже «Экономно» (как гротовик MOD-026 и стеклоуст MOD-025, #2107); флаг хранится, меши и вызовы не
## меняются, сброс мира уровень не теряет. В EcoView.lite_views вид не входит (#1798).
## «Дыхание» (Б3, `breath`): панцирь набирает воду и выталкивает её — высота ± BREATH_H, ширина ± BREATH_W за
## BREATH_T с, длина та же (масштаб узла тела поверх SCALE; клешни и иглы — на теле). Напуган (скальник,
## `EcoKrab.Crab.scared`) — затаил дыхание: HELD размаха; доля `calm` догоняет цель за CALM_T с. По времени
## мира (у гостя то же).
## Свечение — карта эмиссии модели через общий приём eco_bio (EcoGlow, Б1); ободковый свет — uniform rim
## (EcoRim, Б2, «Кольчужник» в CREATURES); шероховатость и блик — uniform rough/spec (EcoSurface, «панцирь»).

const ROCK := Color("4f4a5c")
const SCALE := 1.25
## За сколько секунд вплетённая игла вырастает из гнезда (и уходит, если игл стало меньше).
const SPINE_RISE := 0.6
## Подскок тела на ходу (м), с какой скорости по дну он во весь размах (м/с — ход к норе) и ритм (рад/с).
const HOP := 0.03
const HOP_FULL := 0.8
const HOP_RATE := 8.0
## Шаг ног на ходу (Б3): ноги ходят вперёд-назад вокруг корня двумя тройками вразнобой (передняя и задняя одного
## борта со средней другого) — до LEG_SWING рад, вперёд — с подъёмом стопы до LEG_LIFT м; ритм — HOP_RATE,
## полшага на подскок тела; размах — по доле хода, как подскок. Стоит — ноги на месте. В шейдере (разметка
## EcoKrabModel) — без пересборки меша и лишних вызовов.
const LEG_SWING := 0.35
const LEG_LIFT := 0.05
## Дальше LEG_FAR м от корабля ноги не шагают (их не разглядеть).
const LEG_FAR := 50.0
## Камни норы: смещение (нос норы — наружу от рощи, +Z) и размер 0,8…1,1 м, приплюснуты до 0,6 по высоте.
const ROCKS: Array[Vector3] = [Vector3(-1.3, 0.3, -0.4), Vector3(1.3, 0.3, -0.4), Vector3(0, 0.8, -1.1),
	Vector3(-0.6, 1.3, -0.9), Vector3(0.7, 0.2, -1.6)]
const ROCK_SIZES: Array[float] = [0.95, 1.05, 0.85, 0.9, 1.0]
const ROCK_SEG := Vector2i(5, 3)
## Дыхание панциря: доли высоты и ширины, период (с), размах затаившегося и за сколько секунд доля меняется целиком.
const BREATH_H := 0.035
const BREATH_W := 0.018
const BREATH_T := 5.0
const HELD := 0.25
const CALM_T := 1.0

const _VERT := """
uniform vec3 hips[6];
uniform float phase = 0.0;
uniform float stride = 0.0;

void vertex() {
	float w = COLOR.g;
	if (w > 0.001) {
		int li = int(COLOR.b * 6.0 + 0.5);
		float sx = li < 3 ? -1.0 : 1.0;
		float tri = (COLOR.r * 2.0 - 1.0) * sx;
		float ang = -(COLOR.r * 2.0 - 1.0) * sin(phase) * stride * LEG_SWING_G * w;
		vec3 hip = hips[li];
		vec3 d = VERTEX - hip;
		float c = cos(ang);
		float s = sin(ang);
		VERTEX = hip + vec3(d.x * c + d.z * s, d.y, -d.x * s + d.z * c);
		VERTEX.y += max(0.0, cos(phase) * tri) * stride * LEG_LIFT_G * clamp(length(d.xz) * INV_REACH_G, 0.0, 1.0) * w;
		NORMAL = vec3(NORMAL.x * c + NORMAL.z * s, NORMAL.y, -NORMAL.x * s + NORMAL.z * c);
	}
}
"""

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D glow_map : source_color, filter_linear_mipmap, repeat_disable;
uniform float use_normal = 0.0;
uniform float rough = 0.68;
uniform float spec = 0.5;
// ободковый свет по краю панциря (EcoRim, Б2): сила и доля цвета тела; 0 — «Экономно»
uniform float rim = 0.0;
uniform float rim_tint = 0.0;
""" + EcoGlow.GLSL + """
const float LEG_SWING_G = LEG_SWING_VALUE;
const float LEG_LIFT_G = LEG_LIFT_VALUE;
const float INV_REACH_G = INV_REACH_VALUE;
""" + _VERT + """
void fragment() {
	ALBEDO = texture(skin, UV).rgb;
	if (use_normal > 0.5) {
		NORMAL_MAP = texture(normal_map, UV).rgb;
	}
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = rim;
	RIM_TINT = rim_tint;
	EMISSION = eco_bio(texture(glow_map, UV2).rgb);
}
"""

var krab: EcoKrab
var den: MeshInstance3D
## Узел тела: стоит на позиции краба (+ подскок), повёрнут по курсу, масштаб — дыхание × SCALE.
var body: Node3D
## Меш тела модели (панцирь с ногами и воротником) и его материалы (uniform позы — в них).
var shell: MeshInstance3D
var mat_body: ShaderMaterial
var mat_collar: ShaderMaterial
## Клешни модели (пивот в корне; rotation.x = −raise · 0,9).
var claws_l: MeshInstance3D
var claws_r: MeshInstance3D
## Узлы игл модели (пивот в гнезде): видны первые crab.spines, масштаб — доля роста spine_k.
var spine_nodes: Array[MeshInstance3D] = []
## Сколько игл видно (для тестов) и доля роста каждой 0…1 (1 — во всю длину).
var shown_spines := 0
var spine_k := PackedFloat32Array()
var _spine_t := 0.0
var _spine_fresh := true
## Муть от краба и её MultiMesh; буфер мути — для тестов.
var dust := EcoKrabDust.new()
var dust_view: MultiMeshInstance3D
## Буфер мути (EcoDustBuffer, issue #732).
var dust_buffer: PackedFloat32Array:
	get:
		return _dust.data
var _dust := EcoDustBuffer.new()
## На «Экономно» — флаг уровня; меш один на оба уровня (см. шапку).
var lite := false
## Доля размаха дыхания 0…1 (HELD…1): 1 — спокоен, 0 — затаился; и время прошлого sync.
var calm := 1.0
var _last_t := 0.0
## Последняя поза, отданная шейдеру (для тестов): фаза шага и доля шага.
var pose_phase := 0.0
var pose_stride := 0.0


func _init(system: EcoKrab, on_lite := false) -> void:
	krab = system
	lite = on_lite
	name = "Кольчужник"
	var cr := krab.crab
	den = _mesh("Нора", build_den(), self)
	body = Node3D.new()
	body.name = "Тело"
	add_child(body)
	mat_body = _mat(true)
	mat_collar = _mat(false)
	shell = _mesh("Панцирь", EcoKrabModel.mesh(mat_body, mat_collar), body)
	claws_l = _mesh("КлешняЛ", EcoKrabModel.claw_mesh["Claw_L"], body)
	claws_l.position = EcoKrabModel.CLAW_AT["Claw_L"]
	(claws_l.mesh as ArrayMesh).surface_set_material(0, mat_body)
	claws_r = _mesh("КлешняП", EcoKrabModel.claw_mesh["Claw_R"], body)
	claws_r.position = EcoKrabModel.CLAW_AT["Claw_R"]
	(claws_r.mesh as ArrayMesh).surface_set_material(0, mat_body)
	var spines_root := Node3D.new()   # контейнер игл (обзор сцены и тесты ищут узел «Иглы»)
	spines_root.name = "Иглы"
	body.add_child(spines_root)
	for k in 10:
		var sp := MeshInstance3D.new()
		sp.name = "Spine_%02d" % (k + 1)
		sp.mesh = EcoKrabModel.spine_meshes[k]
		(sp.mesh as ArrayMesh).surface_set_material(0, mat_collar)
		sp.position = EcoKrabModel.spine_at[k]
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.layers = OceanView.LAYER_WORLD
		spines_root.add_child(sp)
		spine_nodes.append(sp)
	dust_view = GrazerView.build_dust(EcoKrabDust.POOL)
	add_child(dust_view)
	visible = cr != null
	if cr:
		den.transform = Transform3D(Basis(Vector3.UP, atan2(cr.out.x, cr.out.z)), cr.den)
	krab.dirty = true
	sync(0.0)


## «Экономно» — модель одна на оба уровня; флаг хранится (сброс мира уровень не теряет), меш не пересобирается.
func set_lite(on: bool) -> void:
	lite = on


## Второго варианта меша нет (см. шапку) — собирать нечего. false — не собирали (EcoView.prefetch_lite).
func prefetch_lite() -> bool:
	return false


## Треугольников в норе, теле и клешнях (без игл; для тестов). У норы нет индексов — по вершинам.
func tris() -> int:
	var n := 0
	for mi in [den, shell, claws_l, claws_r]:
		var m := mi.mesh as ArrayMesh
		for s in m.get_surface_count():
			var idx := m.surface_get_array_index_len(s)
			n += idx / 3 if idx > 0 else m.surface_get_array_len(s) / 3
	return n


## Общий шейдер вида: у тела — карта нормалей (use_normal = 1), у воротника и игл — палитра без нормалей.
func _mat(with_normal: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = EcoShaders.shader(SHADER.replace("LEG_SWING_VALUE", str(LEG_SWING))
			.replace("LEG_LIFT_VALUE", str(LEG_LIFT)).replace("INV_REACH_VALUE", str(1.0 / EcoKrabModel.REACH)))
	mat.set_shader_parameter("skin", EcoKrabModel.skin if with_normal else EcoKrabModel.spine_skin)
	mat.set_shader_parameter("normal_map", EcoKrabModel.normal_map)
	mat.set_shader_parameter("glow_map", EcoKrabModel.glow_map)
	mat.set_shader_parameter("use_normal", 1.0 if with_normal else 0.0)
	mat.set_shader_parameter("hips", PackedVector3Array(EcoKrabModel.HIPS))
	return mat


func _mesh(n: String, m: Mesh, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = m
	mi.layers = OceanView.LAYER_WORLD
	EcoShadows.cast(mi)
	parent.add_child(mi)
	return mi


## Расставить краба в момент t (время мира). ship — корабль (дальше EcoGrazerDust.NEAR муть не поднимается, в
## луче прожектора светлее), flow — течение мира (уносит муть).
func sync(t: float, ship: EcoLink.ShipState = null, flow: Vector3 = Vector3.ZERO) -> void:
	var cr := krab.crab
	if cr == null:
		return
	_sync_dust(t, ship, flow)
	var p := cr.pos
	var speed := Vector2(cr.vel.x, cr.vel.z).length()
	p.y += hop(t, speed)
	var dt := clampf(t - _last_t, 0.0, 0.25)
	_last_t = t
	calm = move_toward(calm, 0.0 if cr.scared > 0.0 else 1.0, dt / CALM_T)
	var yaw := Basis(Vector3.UP, atan2(cr.dir.x, cr.dir.z))
	body.transform = Transform3D(yaw * Basis.from_scale(breath(calm, t) * SCALE), p)
	claws_l.rotation.x = -cr.raise * 0.9
	claws_r.rotation.x = -cr.raise * 0.9
	var far := ship != null and ship.pos.distance_to(cr.pos) > LEG_FAR
	pose_phase = fmod(t * HOP_RATE, TAU)
	pose_stride = 0.0 if far else smoothstep(0.0, 1.0, clampf(speed / HOP_FULL, 0.0, 1.0))
	mat_body.set_shader_parameter("phase", pose_phase)
	mat_body.set_shader_parameter("stride", pose_stride)
	mat_collar.set_shader_parameter("phase", pose_phase)
	mat_collar.set_shader_parameter("stride", pose_stride)
	_grow_spines(t, cr.spines)


## Подскок тела в момент t при скорости по дну speed (м/с): |sin| ритма HOP_RATE, размах — по доле хода до HOP_FULL
## с мягким входом; стоит — 0. Раньше подскок включался по EcoKrab.Crab.moving (ход > 1 см/с): на подходе к ежу и в
## нору краб ползёт 5 см/с и прыгал во весь размах, а встав — опускался на 3 см за кадр.
static func hop(t: float, speed: float) -> float:
	return absf(sin(t * HOP_RATE)) * HOP * smoothstep(0.0, 1.0, clampf(speed / HOP_FULL, 0.0, 1.0))


## Масштаб панциря в момент t при спокойствии calm_k (0 — затаился): вдох — выше и шире, длина та же; затаился — HELD
## размаха.
static func breath(calm_k: float, t: float) -> Vector3:
	var k := lerpf(HELD, 1.0, clampf(calm_k, 0.0, 1.0)) * sin(t * TAU / BREATH_T)
	return Vector3(1.0 + BREATH_W * k, 1.0 + BREATH_H * k, 1.0)


## Ход ноги i (0…5: борт −1 — 0…2, +1 — 3…5) в момент t при скорости speed: x — доля шага −1…1 (вперёд — к носу
## +Z), y — подъём стопы 0…1 (на ходу вперёд). Размах — по доле хода, как hop. То же движение делает шейдер
## (формулы совпадают, сверены тестом EcoKrabModel.posed).
static func leg_step(i: int, t: float, speed: float) -> Vector2:
	var k := smoothstep(0.0, 1.0, clampf(speed / HOP_FULL, 0.0, 1.0))
	if k <= 0.0:
		return Vector2.ZERO
	var ph := t * HOP_RATE + PI * float((int(i / 3.0) + i % 3) % 2)
	return Vector2(sin(ph) * k, maxf(0.0, cos(ph)) * k)


## Угол поворота ноги i вокруг корня (по вертикали) при доле шага s: стопа вперёд к носу при s > 0. Справочно
## (для тестов походки) — в сцене поворот делает шейдер.
static func leg_yaw(i: int, s: float) -> float:
	var sx := -1.0 if i < 3 else 1.0
	return -sx * s * LEG_SWING


## Доли роста игл к моменту t: первые count — к 1, остальные — к 0, за SPINE_RISE. Первый шаг и время назад —
## сразу. Узлы игл: видимость и масштаб от гнезда.
func _grow_spines(t: float, count: int) -> void:
	if spine_k.size() != EcoKrab.SPINE_MAX:
		spine_k.resize(EcoKrab.SPINE_MAX)
		_spine_fresh = true
	var dt := t - _spine_t
	_spine_t = t
	var snap := _spine_fresh or dt < 0.0
	_spine_fresh = false
	for k in EcoKrab.SPINE_MAX:
		var goal := 1.0 if k < count else 0.0
		spine_k[k] = goal if snap else move_toward(spine_k[k], goal, dt / SPINE_RISE)
		var sc := smoothstep(0.0, 1.0, spine_k[k])
		spine_nodes[k].visible = sc > 0.0
		spine_nodes[k].scale = Vector3.ONE * sc
	shown_spines = count


func _sync_dust(t: float, ship: EcoLink.ShipState, flow: Vector3) -> void:
	dust.update(krab, t, ship.pos if ship else Vector3.ZERO)
	_dust.pack(dust.dust, t, flow, ship, EcoKrabDust.COLOR, EcoKrabDust.LIT,
			Seabed.mesh_height)
	_dust.upload(dust_view)   # буфер — только когда изменился (#133), пустой слой спрятан (#849)


## Нора: пять гранёных камней, приплюснутых по высоте.
static func build_den() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ROCKS.size():
		var s: float = ROCK_SIZES[i]
		EcoMM.ellipsoid(st, ROCKS[i], Vector3(s, s * 0.6, s), ROCK_SEG.x, ROCK_SEG.y, ROCK, 0.17 * i)
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	m.surface_set_material(0, mat)
	return m


## Общие процедурные хелперы видов мира (гротовик, эхоловец, монетники, скальник строят ими свои меши) —
## живут здесь со времён процедурного кольчужника.

static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Брусок размером size с серединой at в системе tr.
static func _box(st: SurfaceTool, tr: Transform3D, at: Vector3, size: Vector3, col: Color) -> void:
	var h := size / 2.0
	var v: Array[Vector3] = []
	for k in 8:
		v.append(tr * (at + Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z)))
	var mid := tr * at
	for f in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		EcoMM.tri(st, v[f[0]], v[f[1]], v[f[2]], col, mid)
		EcoMM.tri(st, v[f[0]], v[f[2]], v[f[3]], col, mid)
