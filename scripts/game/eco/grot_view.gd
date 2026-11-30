class_name GrotView
extends Node3D
## Гротовик в сцене (grotGeo, grotLegsGeo, grotReefGeo, grotUpdate в js/creatures.js): тело — моделью MOD-026
## (EcoGrotModel: купол со сланцевыми щитками, риф из 11 кустов огнецвета и мшистых бугров на спине, глаза под
## ободом; 6 635 треугольников, карты цвета/нормалей 1024², эмиссия кончиков и глаз на втором UV), один
## MeshInstance3D «Тело» — один вызов отрисовки вместо четырёх процедурных. Ноги шагает шейдер по разметке
## EcoGrotModel (треноги, как прежняя форма — две тройки вразнобой; размах LEG_SWING под длину ног модели —
## стопа на дне не скользит); ноги спрятаны (испуг, `lift` → 0) — шейдер поджимает их под купол (tuck, как
## прежний масштаб узла ног). Корабль дальше LEG_FAR — ноги стоят (stride = 0), меш не трогаем.
## Муть у дна (EcoGrotDust: облачко у ступни на каждом шаге, панцирь осел — клуб у обода, ноги снова выпущены — у
## ступней) — дочерний MultiMesh «Муть» на общем шейдере мира (+1 вызов).
## «Дыхание» (Б3, `breath`): купол с рифом набирает воду и выталкивает её — шейдер растит тело по высоте
## ± BREATH_H и ширине ± BREATH_W за BREATH_T с (ноги не дышат, как прежде); ноги спрятаны — затаил дыхание:
## HELD размаха; доля по `lift` плавная. По времени мира (у гостя то же).
## «Экономно» (Б6, `set_lite`): модель одна на оба уровня — 6 635 треугольников единственного гротовика в
## бюджете даже «Экономно» (как стеклоуст MOD-025, #2107); флаг хранится, меш и вызовы не меняются, сброс мира
## уровень не теряет. В EcoView.lite_views вид не входит (#1798).
## Свечение — карта эмиссии модели через общий приём eco_bio (EcoGlow, Б1); ободковый свет — uniform rim
## (EcoRim, Б2, «Гротовик» в CREATURES); шероховатость и блик — uniform rough/spec (EcoSurface, «панцирь»).

## Шаг ног (Б3): треноги до LEG_SWING рад вокруг бедра (размах под перепад ноги модели EcoGrotModel.DROP —
## стопа на дне уходит назад со скоростью хода EcoGrot.SPEED, подбор tools-расчётом), подъём стопы до LEG_LIFT м,
## ритм LEG_RATE рад/с (как у процедурной формы); дальше LEG_FAR м ноги не шагают.
const LEG_SWING := 0.26
const LEG_LIFT := 0.12
const LEG_RATE := 2.2
const LEG_FAR := 60.0
## Сжатие ног под купол при спрятанных (как legs.scale прежней формы: 0,35 + 0,65 · lift).
const TUCK := 0.35
const FAR := 160.0
## Дыхание купола: доли высоты и ширины, период (с), размах затаившегося.
const BREATH_H := 0.04
const BREATH_W := 0.02
const BREATH_T := 6.0
const HELD := 0.3

const _VERT := """
uniform vec3 hips[6];
uniform float phase = 0.0;
uniform float stride = 0.0;
uniform float leg_tuck = 1.0;
uniform vec2 breath = vec2(1.0, 1.0);

void vertex() {
	float w = COLOR.g;
	if (w > 0.001) {
		int li = int(COLOR.b * 6.0 + 0.5);
		vec3 hip = hips[li];
		float tri = COLOR.r * 2.0 - 1.0;
		float sx = sin(phase) * tri * stride;
		float sy = max(0.0, cos(phase) * tri) * stride;
		float ang = -sx * LEG_SWING_G * w;
		vec3 d = VERTEX - hip;
		float c = cos(ang);
		float s = sin(ang);
		VERTEX = hip + vec3(d.x, d.y * c - d.z * s, d.y * s + d.z * c);
		VERTEX.y += sy * LEG_LIFT_G * clamp(-d.y * INV_DROP_G, 0.0, 1.0) * w;
		NORMAL = vec3(NORMAL.x, NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c);
		TANGENT = vec3(TANGENT.x, TANGENT.y * c - TANGENT.z * s, TANGENT.y * s + TANGENT.z * c);
		VERTEX.y *= mix(1.0, leg_tuck, w);
	} else {
		VERTEX.x *= breath.x;
		VERTEX.y *= breath.y;
	}
}
"""

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D glow_map : source_color, filter_linear_mipmap, repeat_disable;
uniform float rough = 0.83;
uniform float spec = 0.5;
// ободковый свет по краю купола (EcoRim, Б2): сила и доля цвета тела; 0 — «Экономно»
uniform float rim = 0.0;
uniform float rim_tint = 0.0;
""" + EcoGlow.GLSL + """
const float LEG_SWING_G = LEG_SWING_VALUE;
const float LEG_LIFT_G = LEG_LIFT_VALUE;
const float INV_DROP_G = INV_DROP_VALUE;
""" + _VERT + """
void fragment() {
	ALBEDO = texture(skin, UV).rgb;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = rim;
	RIM_TINT = rim_tint;
	EMISSION = eco_bio(texture(glow_map, UV2).rgb);
}
"""

var grots: EcoGrot
## Узел гротовика: стоит на теле (низ панциря), повёрнут по курсу и склону.
var group: Node3D
## Тело моделью MOD-026 (один вызов отрисовки) и его материал (uniform позы — в нём).
var body: MeshInstance3D
var mat: ShaderMaterial
var dust := EcoGrotDust.new()
var dust_view: MultiMeshInstance3D
## Буфер мути (EcoDustBuffer, issue #732).
var dust_buffer: PackedFloat32Array:
	get:
		return _dust.data
var _dust := EcoDustBuffer.new()
## Последняя поза, отданная шейдеру (для тестов): фаза шага, доля шага, сжатие ног, вдох (x, y).
var pose_phase := 0.0
var pose_stride := 0.0
var pose_tuck := 1.0
var pose_breath := Vector2.ONE

## На «Экономно» — флаг уровня; меш один на оба уровня (см. шапку).
var lite := false


func _init(system: EcoGrot, on_lite := false) -> void:
	grots = system
	lite = on_lite
	name = "Гротовик"
	group = Node3D.new()
	group.name = "Гротовик"
	add_child(group)
	mat = ShaderMaterial.new()
	mat.shader = EcoShaders.shader(SHADER.replace("LEG_SWING_VALUE", str(LEG_SWING))
			.replace("LEG_LIFT_VALUE", str(LEG_LIFT)).replace("INV_DROP_VALUE", str(1.0 / EcoGrotModel.DROP)))
	mat.set_shader_parameter("skin", EcoGrotModel.skin)
	mat.set_shader_parameter("normal_map", EcoGrotModel.normal_map)
	mat.set_shader_parameter("glow_map", EcoGrotModel.glow_map)
	mat.set_shader_parameter("hips", PackedVector3Array(EcoGrotModel.HIPS))
	body = MeshInstance3D.new()
	body.name = "Тело"
	body.mesh = EcoGrotModel.mesh(mat)
	body.layers = OceanView.LAYER_WORLD
	EcoShadows.cast(body)
	group.add_child(body)
	dust_view = GrazerView.build_dust(EcoGrotDust.POOL)
	add_child(dust_view)
	sync(0.0, Vector3.ZERO)


## «Экономно» — модель одна на оба уровня; флаг хранится (сброс мира уровень не теряет), меш не пересобирается.
func set_lite(on: bool) -> void:
	lite = on


## Второго варианта меша нет (см. шапку) — собирать нечего. false — не собирали (EcoView.prefetch_lite).
func prefetch_lite() -> bool:
	return false


## Треугольников в теле (для тестов).
func tris() -> int:
	return (body.mesh as ArrayMesh).surface_get_array_index_len(0) / 3


## Поставить гротовика в момент t (время мира); ship — центр корабля (дальше FAR — спрятан). info — корабль
## целиком (муть светлее в луче прожектора), flow — течение мира (уносит муть).
func sync(t: float, ship: Vector3, info: EcoLink.ShipState = null, flow := Vector3.ZERO) -> void:
	_sync_dust(t, ship, info, flow)
	var gr := grots.grot
	visible = gr != null and Vector3(gr.p.x, gr.body_y, gr.p.z).distance_to(ship) < FAR
	if not visible:
		return
	group.transform = Transform3D(gr.basis(), Vector3(gr.p.x, gr.body_y, gr.p.z))
	var far := Vector3(gr.p.x, gr.body_y, gr.p.z).distance_to(ship) > LEG_FAR
	pose_phase = fmod(t * LEG_RATE, TAU)
	pose_stride = 0.0 if far else gr.stride
	pose_tuck = lerpf(1.0, TUCK, 1.0 - clampf(gr.lift, 0.0, 1.0))
	var b := breath(gr.lift, t)
	pose_breath = Vector2(b.x, b.y)
	mat.set_shader_parameter("phase", pose_phase)
	mat.set_shader_parameter("stride", pose_stride)
	mat.set_shader_parameter("leg_tuck", pose_tuck)
	mat.set_shader_parameter("breath", pose_breath)


## Масштаб купола с рифом в момент t при выпущенных ногах lift (0 — спрятаны): вдох — выше и шире, длина та же;
## ноги спрятаны — HELD размаха.
static func breath(lift: float, t: float) -> Vector3:
	var k := lerpf(HELD, 1.0, clampf(lift, 0.0, 1.0)) * sin(t * TAU / BREATH_T)
	return Vector3(1.0 + BREATH_W * k, 1.0 + BREATH_H * k, 1.0)


## Ход ноги i в момент t при доле шага k: x — доля выноса −1…1 (вперёд — к голове +Z), y — подъём стопы 0…1
## (только на выносе вперёд). Треноги: ноги 0, 2, 4 и 1, 3, 5 — в противофазе. k = 0 — покой.
static func leg_step(i: int, t: float, k: float) -> Vector2:
	k = clampf(k, 0.0, 1.0)
	if k <= 0.0:
		return Vector2.ZERO
	var ph := t * LEG_RATE + PI * float((int(i / 3.0) + i % 3) % 2)
	return Vector2(sin(ph) * k, maxf(0.0, cos(ph)) * k)


## Стопа ноги i в осях гротовика в позе a (на ногу: угол вокруг бедра, подъём стопы в м; как у шейдера) — по
## опорным точкам модели (EcoGrotModel.HIPS/FEET); для тестов походки.
static func foot(i: int, a: PackedFloat32Array) -> Vector3:
	var h: Vector3 = EcoGrotModel.HIPS[i]
	var d: Vector3 = EcoGrotModel.FEET[i] - h
	var ang := a[i * 2]
	var c := cos(ang)
	var sn := sin(ang)
	var out := h + Vector3(d.x, d.y * c - d.z * sn, d.y * sn + d.z * c)
	out.y += a[i * 2 + 1] * clampf(-d.y / EcoGrotModel.DROP, 0.0, 1.0)
	return out


func _sync_dust(t: float, ship: Vector3, info: EcoLink.ShipState, flow: Vector3) -> void:
	dust.update(grots, t, ship)
	_dust.pack(dust.dust, t, flow, info, EcoGrotDust.COLOR, EcoGrotDust.LIT,
			Seabed.mesh_height)
	_dust.upload(dust_view)   # буфер — только когда изменился (#133), пустой слой спрятан (#849)


## Материал с цветом вершин и слабым свечением (для Эхоловца, echo_view).
static func _lit(emission: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	if emission != Color.BLACK:
		mat.emission_enabled = true
		mat.emission = emission
	return mat


## Усечённый конус длиной len в системе tr: от начала (радиус r_top) вниз до −len (r_bottom); up — вверх до +len
## (тогда r_top — на конце, r_bottom — у основания). Для Эхоловца (echo_view).
static func _cone(st: SurfaceTool, tr: Transform3D, r_top: float, r_bottom: float, length: float, seg: int,
		col: Color, up: bool = false) -> void:
	var y_end := length if up else -length
	var r0 := r_bottom if up else r_top
	var r1 := r_top if up else r_bottom
	var mid := tr * Vector3(0, y_end * 0.5, 0)
	for j in seg:
		var a0 := TAU * float(j) / seg
		var a1 := TAU * float(j + 1) / seg
		var p0 := tr * Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p1 := tr * Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var q0 := tr * Vector3(cos(a0) * r1, y_end, sin(a0) * r1)
		var q1 := tr * Vector3(cos(a1) * r1, y_end, sin(a1) * r1)
		EcoMM.tri(st, p0, p1, q0, col, mid)
		EcoMM.tri(st, p1, q1, q0, col, mid)
		EcoMM.tri(st, p0, p1, tr * Vector3.ZERO, col, mid)
		EcoMM.tri(st, q0, q1, tr * Vector3(0, y_end, 0), col, mid)
