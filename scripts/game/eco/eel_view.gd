class_name EelView
extends Node3D
## Стеклоусты в сцене (initEels/eelRender в js/creatures.js; ART-006, `docs/concept-art/stekloust-skrebun.md`):
## камни логов (бурые, гранёные, MultiMesh), тело — моделью MOD-025 (EcoEelModel: один MeshInstance3D на
## стеклоуста, две поверхности — непрозрачные ткани с глазами и прозрачная оболочка; тело гнёт шейдер по цепи
## хребта мира: пасть + segs[1..13], формула — EcoEelModel.deform), глаза вдали — красное пятно лицом к камере
## (#970), муть у дна (EcoEelDust) — дочерний MultiMesh «Муть» в мировых координатах, общий шейдер
## EcoShaders.MIST (INK). Стоит на слое отмели (OceanView.LAYER_WORLD).
## Виляние тела (WAG), дыхание головы (BREATH_*) и расплющивание присоски на стекле (RING_FLAT) — те же доли,
## что у процедурной формы (wag_k, ring_k, breath_k): их несут uniform-ы шейдера (chain, ratio, suck_scale,
## breath); числа деформации в шейдере совпадают с константами EcoEelModel (держать равными).
## «Экономно» (`set_lite`, Б6): модель одна на оба уровня — 5 754 треугольника одной особи в бюджете даже
## «Экономно», а перерисовка прозрачной оболочки меньше прежних 13 перекрывающихся сфер; флаг хранится,
## меш и вызовы не меняются, сброс мира уровень не теряет. Второго варианта меша нет — в EcoView.lite_views
## вид не входит (#1798).

## На ходу тело виляет: смещение звеньев вбок sin(10t − 0,9k) · 0,05k · доля виляния (волну несёт цепь хребта).
const WAG := 0.05
## Доля виляния набирается и гаснет за WAG_RISE с (плавный шаг smoothstep): выплыл из логова, лёг на стекло —
## хвост раскачивается или успокаивается. Своё у каждого стеклоуста, считает вид по времени мира (у гостя — то
## же); время назад — сразу к цели.
const WAG_RISE := 0.5
## Присоска расплющивается по стеклу (RING_FLAT) и собирается обратно за RING_RISE с (Б3). Доля — `ring_k`,
## тем же шагом, что виляние.
const RING_RISE := 0.4
## «Дыхание» (Б3, `breath`): пасть-присоска стеклоуста набирает воду и выталкивает её — голова шире на ± BREATH_W
## и выше на ± BREATH_H за BREATH_T с (ритм ± BREATH_SPREAD и фаза — у каждого свои, `EcoVary`); длина та же.
## Дышит, пока стоит (в логове или на стекле): на ходу размах гаснет вместе с ростом виляния (1 − доля виляния).
## На стекле присоска сосёт: голова дышит в SUCK раз сильнее, кольцо в такт шире на ± RING_PULSE. По времени
## мира (у гостя то же); шейдеру масштаб даром, и на «Экономно».
const BREATH_T := 4.0
const BREATH_SPREAD := 0.15
const SUCK := 1.6
const RING_PULSE := 0.08
## Присоска на стекле: шире в 1,35 раза и вдвое тоньше (была у процедурного кольца, та же у чаши модели).
const RING_FLAT := Vector3(1.35, 1.35, 0.5)
## Запись экземпляра с цветом: трансформ и RGBA (буферы камней и пятен глаз).
const STRIDE := 12
const CSTRIDE := 16
const ROCK := Color("5f586c")

## Числа деформации в шейдерах — константы EcoEelModel (SUCK_Z, LEN, BREATH_W/H): держать равными.
const _VERT := """
uniform vec3 chain[14];
uniform float ratio = 1.0;
uniform vec2 suck_scale = vec2(1.0, 1.0);
uniform float breath = 0.0;

void vertex() {
	vec3 v = VERTEX;
	float suck = smoothstep(-0.300, -0.176, v.z);
	v.xy *= mix(1.0, suck_scale.x, suck);
	v.z *= mix(1.0, suck_scale.y, suck);
	float dm = clamp(-v.z, 0.0, 5.0);
	float bw = 1.0 - smoothstep(0.0, 0.8, dm);
	v.x *= 1.0 + breath * 0.06 * bw;
	v.y *= 1.0 + breath * 0.04 * bw;
	float need = dm * ratio;
	vec3 at = chain[0];
	vec3 dir = normalize(chain[0] - chain[1] + vec3(0.0, 0.0, 1e-6));
	for (int k = 0; k < 13; k++) {
		vec3 d = chain[k + 1] - chain[k];
		float len = length(d);
		if (need <= len || k == 12) {
			float f = len > 1e-5 ? clamp(need / len, 0.0, 1.0) : 0.0;
			at = mix(chain[k], chain[k + 1], f);
			vec3 t0 = len > 1e-5 ? -d / len : vec3(0.0, 0.0, 1.0);
			vec3 t1 = normalize(chain[k] - chain[min(k + 2, 13)] + vec3(0.0, 0.0, 1e-6));
			dir = normalize(mix(t1, t0, f) + vec3(0.0, 0.0, 1e-6));
			break;
		}
		need -= len;
	}
	vec3 side = abs(dir.y) < 0.98 ? cross(vec3(0.0, 1.0, 0.0), dir) : cross(vec3(1.0, 0.0, 0.0), dir);
	side = normalize(side);
	vec3 up = cross(dir, side);
	VERTEX = at + side * v.x + up * v.y;
	NORMAL = normalize(side * NORMAL.x + up * NORMAL.y + dir * NORMAL.z);
}
"""

## Ткани и оболочка — один шейдер на обе поверхности (#279: каждый шейдер — ~5 программ прогрева на
## телефоне; бюджет ECO_BUDGET). Различия — в uniform-ах: у тканей glow_k = 1 (свечение радужек по маске,
## emissiveFactor GLB, уже linear), у оболочки — своё слабое свечение shell_glow (как SHELL_GLOW прежней
## формы, #16323a к #9AD9E8); альфа — из карт (у тканей везде 1, у оболочки 0,26–0,37). Глубину не пишет
## никто: существо прозрачное по замыслу (#2124), оболочка глубины не писала и в процедурной форме.
## Свечение — через общий приём eco_bio (EcoGlow, Б1), шероховатость и блик — uniform-ы EcoSurface.
const SHADER_BODY := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D glow_mask : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 glow_color = vec3(0.7681511, 0.0742136, 0.0802198);
uniform float glow_k = 0.0;
uniform float shell_glow = 0.0;
uniform float rough = 0.5;
uniform float spec = 0.5;
""" + EcoGlow.GLSL + _VERT + """
void fragment() {
	vec4 tex = texture(skin, UV);
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = eco_bio(texture(glow_mask, UV).rgb * glow_color * glow_k + tex.rgb * shell_glow);
}
"""

var eels: EcoEel
## Доля виляния каждого стеклоуста 0…1 и время мира прошлой расстановки (NAN — ещё не было).
var wag_k := PackedFloat32Array()
## Доля «присоска расплющена» каждого стеклоуста 0…1 (RING_RISE).
var ring_k := PackedFloat32Array()
var _wag_t := NAN
## «Экономно» (set_lite): флаг уровня; меш один на оба уровня (см. шапку).
var lite := false
var rocks: MultiMeshInstance3D
## Тело каждого стеклоуста — MeshInstance3D с моделью; материалы поверхностей (своя цепь хребта) — в mats.
var bodies: Array[MeshInstance3D] = []
var mats: Array = []
## Последняя цепь хребта каждого стеклоуста в осях головы (для тестов и пятна глаз).
var chains: Array[PackedVector3Array] = []
## Последняя доля вдоха каждого стеклоуста (для eye_at).
var breaths := PackedFloat32Array()
## Глаза вдали (#970): мягкое красное пятно лицом к камере на каждом глазу (EcoEel.glint), общий шейдер мути
## EcoShaders.MIST (INK) — своего шейдера нет. Корабль ближе GLINT_NEAR или дальше GLINT_OFF — узел скрыт.
## Цвет пятна ярче единицы (GLINT_GAIN): туман воды на 45 м смешивает его с цветом воды, и обычный красный
## становится розовой точкой на светлом песке; с запасом красный остаётся красным, а на устройстве ещё и светится
## (bloom). Сложение цвета (SPOT) не годится: в луче прожектора песок почти белый, к белому красное не прибавить.
var glints: MultiMeshInstance3D
var glint_buffer := PackedFloat32Array()
## Пятно ярче самого глаза: в мути у дна вода съедает часть красного.
const GLINT_COLOR := Color(1.0, 0.16, 0.12)
const GLINT_GAIN := 4.0
const GLINT_ALPHA := 0.95
## Пятно чуть впереди глаза к кораблю, чтобы голова его не закрывала.
const GLINT_LIFT := 0.25
## Муть от угрей и её MultiMesh; буфер мути — для тестов.
var dust := EcoEelDust.new()
var dust_view: MultiMeshInstance3D
## Буфер мути (EcoDustBuffer, issue #732).
var dust_buffer: PackedFloat32Array:
	get:
		return _dust.data
var _dust := EcoDustBuffer.new()


func _init(system: EcoEel, lite_on := false) -> void:
	eels = system
	name = "Стеклоусты"
	lite = lite_on
	var n := eels.eels.size()
	rocks = EcoMM.instance(self, "Камни логов", build_rock(), n * EcoEel.ROCKS.size(), false)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = EcoShaders.mist(EcoShaders.Mist.INK)
	glints = EcoMM.instance(self, "Глаза вдали", quad, n * EcoEelModel.EYES.size(), true)
	var body_mesh := EcoEelModel.mesh()
	for e in eels.eels:
		var mi := MeshInstance3D.new()
		mi.name = "Тело %d" % e.index
		mi.layers = OceanView.LAYER_WORLD
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.mesh = body_mesh
		var pair := [_opaque_material(), _shell_material()]
		mi.set_surface_override_material(EcoEelModel.OPAQUE, pair[0])
		mi.set_surface_override_material(EcoEelModel.SHELL, pair[1])
		add_child(mi)
		bodies.append(mi)
		mats.append(pair)
		chains.append(PackedVector3Array())
	dust_view = GrazerView.build_dust(EcoEelDust.POOL)
	add_child(dust_view)
	_place_rocks()
	sync(0.0)


## «Экономно»: меш один на оба уровня — только запомнить флаг (см. шапку).
func set_lite(on: bool) -> void:
	lite = on


## Ткани и глаза: модель, красные радужки светятся сами (единственный свет вида). Шероховатость и блик —
## «студень» EcoSurface (бывшие «Внутренности»; узел один, EcoSurface.apply по имени не ставит — числа здесь).
static func _opaque_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = EcoShaders.shader(SHADER_BODY)
	mat.set_shader_parameter("skin", EcoEelModel.skin)
	mat.set_shader_parameter("glow_mask", EcoEelModel.glow)
	mat.set_shader_parameter("glow_k", 1.0)
	mat.set_shader_parameter("rough", EcoSurface.KINDS["студень"].x)
	mat.set_shader_parameter("spec", EcoSurface.KINDS["студень"].y)
	return mat


## Прозрачная оболочка с плавниками (шейдер общий с тканями, #279): «стекло» EcoSurface, как прежняя
## «Оболочка»; своё свечение — как SHELL_GLOW процедурной формы (#16323a к #9AD9E8).
static func _shell_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = EcoShaders.shader(SHADER_BODY)
	mat.set_shader_parameter("skin", EcoEelModel.membrane)
	mat.set_shader_parameter("glow_mask", EcoEelModel.glow)
	mat.set_shader_parameter("shell_glow", 0.06)
	mat.set_shader_parameter("rough", EcoSurface.KINDS["стекло"].x)
	mat.set_shader_parameter("spec", EcoSurface.KINDS["стекло"].y)
	return mat


## Камень логова: гранёный шар радиуса 1 (додекаэдр с неровностями 0,18, как G.jitter в js/world.js) — вершины
## сдвинуты по направлению от середины на ±18 % по хешу направления, грани плоские.
static func build_rock() -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radial_segments = 7
	sm.rings = 4
	var arr := sm.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in idx.size():
		var p := v[idx[i]]
		var h := sin(p.x * 12.9898 + p.y * 78.233 + p.z * 37.719) * 43758.5453
		st.add_vertex(p * (1.0 + (h - floor(h) - 0.5) * 0.36))
	st.generate_normals()
	var m := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = ROCK
	mat.roughness = 1.0
	m.surface_set_material(0, mat)
	return m


func _place_rocks() -> void:
	var buf := PackedFloat32Array()
	buf.resize(rocks.multimesh.instance_count * STRIDE)
	var n := 0
	for e in eels.eels:
		for r in e.rocks:
			var b := Basis.from_euler(Vector3(n * 1.7, n * 2.3, 0.0)).scaled(Vector3.ONE * r.w)
			EcoMM.put(buf, n * STRIDE, Transform3D(b, Vector3(r.x, r.y, r.z)))
			n += 1
	rocks.multimesh.buffer = buf
	var pts := PackedVector3Array()
	for e in eels.eels:
		for r in e.rocks:
			pts.append(Vector3(r.x, r.y, r.z))
	EcoMM.fit([rocks], pts, ROCK_GROW)


## Доля виляния через dt: к 1 на ходу, к 0 в логове и на стекле, не быстрее 1 / rise в секунду (dt больше
## 0,25 с — как 0,25: после паузы не прыгает); snap — сразу к цели (первая расстановка, сброс мира). Присоска —
## тем же шагом с RING_RISE.
static func wag_step(k: float, on: bool, dt: float, snap := false, rise := WAG_RISE) -> float:
	var goal := 1.0 if on else 0.0
	if snap:
		return goal
	return move_toward(k, goal, minf(dt, 0.25) / rise)


## Масштаб присоски по доле ring_k: от круглой (1) к расплющенной RING_FLAT, мягко.
static func ring_scale(k: float) -> Vector3:
	return Vector3.ONE.lerp(RING_FLAT, wag_amp(k))


## Доля дыхания стеклоуста i в момент t: −1…1 · размах (BREATH_T, ритм и фаза — EcoVary); wag — доля виляния (на
## ходу не дышит), ring — доля «на стекле» (сосёт, SUCK).
static func breath_k(i: int, t: float, wag: float, ring: float) -> float:
	var rate := EcoVary.spread(i, EcoVary.RATE, BREATH_SPREAD)
	var ph := EcoVary.unit(i, EcoVary.SHADE) * TAU
	var amp := (1.0 - wag_amp(wag)) * lerpf(1.0, SUCK, wag_amp(ring))
	return sin(t * TAU / BREATH_T * rate + ph) * amp


## Множитель размера головы по доле дыхания: шире и выше, длина та же.
static func head_scale(k: float) -> Vector3:
	return Vector3(1.0 + EcoEelModel.BREATH_W * k, 1.0 + EcoEelModel.BREATH_H * k, 1.0)


## Множитель кольца присоски: на стекле (ring) — в такт дыханию шире, вне стекла — круглое как было.
static func ring_pulse(k: float, ring: float) -> Vector3:
	var w := 1.0 + RING_PULSE * k * wag_amp(ring)
	return Vector3(w, w, 1.0)


## Размах виляния по доле: мягкий вход и выход (smoothstep).
static func wag_amp(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)


## Запас рамки камней логов (#849): камни неподвижны, запас — их размер. Тело угря выплывает к кораблю —
## ему рамка на всю отмель.
const ROCK_GROW := 3.0


## Расставить тела в момент t (время мира); ship — корабль (муть дальше EcoGrazerDust.NEAR не поднимается, в луче
## прожектора светлее), flow — течение мира (уносит муть), ground — дно мира (след у дна).
func sync(t: float, ship: EcoLink.ShipState = null, flow := Vector3.ZERO, ground := Callable()) -> void:
	_sync_dust(t, ship, flow, ground)
	var n := eels.eels.size()
	glint_buffer.resize(n * EcoEelModel.EYES.size() * CSTRIDE)
	var lit := false
	var dt := t - _wag_t
	var snap := is_nan(_wag_t) or dt < 0.0 or wag_k.size() != n
	_wag_t = t
	wag_k.resize(n)
	ring_k.resize(n)
	breaths.resize(n)
	for e in eels.eels:
		var segs := e.segs
		wag_k[e.index] = wag_step(wag_k[e.index], e.moving(), dt, snap)
		ring_k[e.index] = wag_step(ring_k[e.index], e.latched(), dt, snap, RING_RISE)
		var amp := wag_amp(wag_k[e.index])
		var hb := _look(e.face)
		var inv := hb.inverse()
		var chain := PackedVector3Array()
		chain.resize(EcoEelModel.CHAIN)
		chain[0] = Vector3(0, 0, EcoEelModel.MOUTH_Z)   # пасть впереди точки головы (процедурное кольцо было там)
		for k in range(1, EcoEel.SEGS):
			var dir := segs[k - 1] - segs[k]
			if dir.length_squared() < 1e-6:
				dir = e.face
			dir = dir.normalized()
			var side := Vector3(dir.z, 0.0, -dir.x)
			side = side.normalized() if side.length_squared() > 1e-6 else Vector3.RIGHT
			var pos := segs[k] + side * (sin(t * 10.0 - k * 0.9) * WAG * k * amp)
			chain[k] = inv * (pos - segs[0])
		var bk := breath_k(e.index, t, wag_k[e.index], ring_k[e.index])
		breaths[e.index] = bk
		var rs := ring_scale(ring_k[e.index]) * ring_pulse(bk, ring_k[e.index])
		var ratio := EcoEelModel.chain_len(chain) / EcoEelModel.LEN
		chains[e.index] = chain
		for m: ShaderMaterial in mats[e.index]:
			m.set_shader_parameter("chain", chain)
			m.set_shader_parameter("ratio", ratio)
			m.set_shader_parameter("suck_scale", Vector2(rs.x, rs.z))
			m.set_shader_parameter("breath", bk)
		bodies[e.index].transform = Transform3D(hb, segs[0])
		for j in EcoEelModel.EYES.size():
			var eye := eye_at(e, j)
			var g := Vector2.ZERO
			var to := Vector3.ZERO
			if ship:
				to = ship.pos - eye
				g = EcoEel.glint(to.length())
			lit = lit or g.y > 0.0
			var o := (e.index * EcoEelModel.EYES.size() + j) * CSTRIDE
			EcoMM.put(glint_buffer, o, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * g.x * 2.0),
				eye + to.normalized() * GLINT_LIFT))
			glint_buffer[o + STRIDE] = GLINT_COLOR.r * GLINT_GAIN
			glint_buffer[o + STRIDE + 1] = GLINT_COLOR.g * GLINT_GAIN
			glint_buffer[o + STRIDE + 2] = GLINT_COLOR.b * GLINT_GAIN
			glint_buffer[o + STRIDE + 3] = GLINT_ALPHA * g.y
	glints.visible = lit
	if lit:
		EcoMM.send(glints, glint_buffer)


func _sync_dust(t: float, ship: EcoLink.ShipState, flow: Vector3, ground: Callable) -> void:
	dust.update(eels, t, ship.pos if ship else Vector3(1e6, 0, 1e6), ground)
	_dust.pack(dust.dust, t, flow, ship, EcoEelDust.COLOR, EcoEelDust.LIT, Seabed.mesh_height)
	_dust.upload(dust_view)   # буфер — только когда изменился (#133), пустой слой спрятан (#849)


## Глаз j стеклоуста e в мире: центр из notes MOD-025, деформирован теми же цепью, присоской и вдохом,
## что шейдер (EcoEelModel.deform).
func eye_at(e: EcoEel.Eel, j: int) -> Vector3:
	var p := EcoEelModel.deform(EcoEelModel.EYES[j], chains[e.index], flat_of(e.index), breaths[e.index])
	return Transform3D(_look(e.face), e.segs[0]) * p


## Сдвиг точки хребта k (1..13) от виляния, м — для тестов плавности.
func wag_off(e: EcoEel.Eel, k: int) -> float:
	var inv := _look(e.face).inverse()
	return (chains[e.index][k] - inv * (e.segs[k] - e.segs[0])).length()


## Ширина и толщина присоски стеклоуста i (uniform шейдера): (1, 1) — круглая, (1,35…, 0,5) — на стекле.
func flat_of(i: int) -> Vector2:
	return mats[i][0].get_shader_parameter("suck_scale")


## Доля вдоха стеклоуста i (uniform шейдера) — для тестов дыхания.
func breath_of(i: int) -> float:
	return mats[i][0].get_shader_parameter("breath")


## Поворот, у которого +Z смотрит вдоль dir (голова — пастью вперёд).
static func _look(dir: Vector3) -> Basis:
	var up := Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT
	return Basis.looking_at(dir, up, true)


## Расстановка экземпляра n из буфера.
static func transform_at(buf: PackedFloat32Array, n: int, stride := STRIDE) -> Transform3D:
	var i := n * stride
	return Transform3D(Vector3(buf[i], buf[i + 4], buf[i + 8]), Vector3(buf[i + 1], buf[i + 5], buf[i + 9]),
		Vector3(buf[i + 2], buf[i + 6], buf[i + 10]), Vector3(buf[i + 3], buf[i + 7], buf[i + 11]))
