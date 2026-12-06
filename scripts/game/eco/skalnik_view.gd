class_name SkalnikView
extends Node3D
## Скальник в сцене (initSkalnik, skRender в js/creatures.js): тело — моделью MOD-030 (EcoSkalnikModel:
## мантия с рогами и восемь щупалец одним мешем, 4 584 треугольника, карты цвета и нормалей 1024², эмиссия
## #1F0805 по второму UV — то же число, что у прежней формы (0,12, 0,03, 0,02); чашечки-присоски #A48A7B
## второй поверхностью). Щупальца шагает шейдер по разметке EcoSkalnikModel (COLOR вершины: доля вдоль
## щупальца, вес, номер, ритм): колышутся вбок с разным ритмом (Б4), у камня поджаты (spread → ROCK_SPREAD),
## на ходу тянутся за телом (trail до TRAIL_MAX на кончике) и ложатся на дно (подъём до высоты дна под
## щупальцем + 0,06 м). Поджатие и отставание набирают за ARM_RISE с, а не за кадр (Б3): раньше тронулся
## или встал — кончики прыгали на 1,1 м, сжался в камень — на 0,7 м. По времени мира (у гостя то же).
## Маскировка (camo: 1 — камень): альбедо лерпом к камню #4f4a5c, свечение × (1 − camo) — как прежняя форма.
## Вдали (дальше FAR от корабля) неподвижный камень позу не переписывает (uniform не обновляется — стоит).
## «Дыхание» мантии (Б3, breath): масштаб узла тела — высота ± BREATH_H, ширина ± BREATH_W за BREATH_T с,
## подошва на дне; «камень» — ROCK_BREATH размаха, доля по маскировке, без скачков.
## Украденный образец — светящийся октаэдр 0,22 м над мантией между рогами (carry): не прыгает (Б3) — за
## CARRY_MOVE плывёт от захвата лебёдки к месту над мантией, у дома (ближе LOWER_R) опускается к тайнику.
## Муть у дна (EcoSkalnikDust) — дочерний MultiMesh «Муть» в мировых координатах, общий шейдер
## EcoShaders.MIST (INK). Вызовы отрисовки: тело 2 (кожа и чашечки), добыча 1, муть 1.
## «Экономно» (Б6, set_lite): модель одна на оба уровня — 4 584 треугольника единственного скальника в
## бюджете даже «Экономно» (как кольчужник MOD-027 и стеклоуст MOD-025, #2107); флаг хранится, меш и
## вызовы не меняются, неподвижный камень замирает уже дальше FAR_LITE, сброс мира уровень не теряет.
## Свечение — карта эмиссии модели через общий приём eco_bio (EcoGlow, Б1); ободковый свет — uniform rim
## (EcoRim, Б2, «Скальник» в CREATURES); шероховатость и блик — uniform rough/spec (EcoSurface, «камень»).

const ROCK := Color("4f4a5c")
## Добыча: цвет и высота над скальником.
const CARRY := Color("9dffd0")   # светится, как камешки образцов на дне
const CARRY_UP := 1.2
const CARRY_MOVE := 0.4   # с: схваченный образец плывёт от захвата к мантии
const LOWER_R := 3.0      # м до дома: добыча опускается к тайнику
const SAMPLE_LIFT := 0.15 # как Samples.drop: камешек над дном
const ARMS := 8
## Дальше этого от корабля неподвижный камень не шевелит щупальцами (не видно).
const FAR := 80.0
## «Экономно»: дальше этого неподвижный камень позу не переписывает.
const FAR_LITE := 40.0
## Разброс щупалец (Б4): длина и толщина — доли ± (в геометрии, EcoSkalnikModel), ритм колыхания (в COLOR.a).
const ARM_REACH := 0.15
const ARM_THICK := 0.12
const ARM_RATE := 0.2
## Колыхание щупальца: размах на кончике (м); фаза — t · 2,5 · ритм + номер + u · 3,5 (как j · 0,7 прежней
## формы при j = u · 5), направление — поперёк оси щупальца.
const WAVE_AMP := 0.3
## Отставание щупальца на ходу: кончик — до TRAIL_MAX м назад (прежняя форма: j · TRAIL, j до 5).
const TRAIL_MAX := 1.1
## Поджатие щупалец у камня (доля длины) и за сколько секунд доли trail/spread меняются целиком.
const ROCK_SPREAD := 0.55
const ARM_RISE := 0.6
## Дыхание мантии: доли высоты и ширины, период (с), размах «камня» (зоркий заметит).
const BREATH_H := 0.05
const BREATH_W := 0.025
const BREATH_T := 4.5
const ROCK_BREATH := 0.3

const _VERT := """
uniform vec3 arm_roots[8];
uniform vec2 arm_axes[8];
uniform float floor_h[8];
uniform float pose_t = 0.0;
uniform float pose_spread = 1.0;
uniform vec2 pose_trail = vec2(0.0, 0.0);

void vertex() {
	float w = COLOR.g;
	if (w > 0.001) {
		int a = int(COLOR.b * 8.0 + 0.5);
		float u = COLOR.r;
		float s = 1.0 - (1.0 - pose_spread) * w * u;
		vec3 root = arm_roots[a];
		VERTEX.xz = root.xz + (VERTEX.xz - root.xz) * s;
		VERTEX.xz -= pose_trail * (u * TRAIL_MAX_G) * w;
		vec2 axis = arm_axes[a];
		vec2 perp = vec2(-axis.y, axis.x);
		float wv = sin(pose_t * 2.5 * COLOR.a + float(a) + u * 3.5) * (WAVE_AMP_G * u) * w;
		VERTEX.xz += perp * wv;
		float lift = max(0.0, floor_h[a] + 0.06 - VERTEX.y) * smoothstep(0.2, 0.6, u) * w;
		VERTEX.y += lift;
	}
}
"""

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D skin_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D glow_map : source_color, filter_linear_mipmap, repeat_disable;
uniform float use_maps = 1.0;
uniform float use_normal = 0.0;
uniform vec3 flat_color : source_color;
uniform vec3 rock_color : source_color;
uniform float camo = 1.0;
uniform float rough = 0.8;
uniform float spec = 0.25;
// ободковый свет по краю тела (EcoRim, Б2): сила и доля цвета тела; 0 — «Экономно»
uniform float rim = 0.0;
uniform float rim_tint = 0.0;
""" + EcoGlow.GLSL + """
const float TRAIL_MAX_G = TRAIL_MAX_VALUE;
const float WAVE_AMP_G = WAVE_AMP_VALUE;
""" + _VERT + """
void fragment() {
	vec3 tex = use_maps > 0.5 ? texture(skin_tex, UV).rgb : flat_color;
	ALBEDO = mix(tex, rock_color, camo);
	if (use_normal > 0.5) {
		NORMAL_MAP = texture(normal_map, UV).rgb;
	}
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = rim;
	RIM_TINT = rim_tint;
	EMISSION = eco_bio(texture(glow_map, UV2).rgb) * (1.0 - camo) * use_maps;
}
"""

var skalnik: EcoSkalnik
## Узел тела: стоит на позиции скальника, повёрнут по курсу, масштаб — дыхание.
var body: Node3D
## Меш тела модели (мантия со щупальцами и чашечками) и его материалы (uniform позы и маскировки — в них).
var shell: MeshInstance3D
var mat_skin: ShaderMaterial
var mat_suckers: ShaderMaterial
## Украденный образец в щупальцах.
var carry: MeshInstance3D
var _loot_was := -1
var _grab_from := Vector3.ZERO
var _grab_t := -INF
## Сколько раз переписана поза (uniform шейдера; тесты) и сколько раз мерили дно под щупальцами.
var arm_writes := 0
var ground_reads := 0
## Дно под каждым щупальцем (высота мира) и где стоял скальник, когда мерили.
var _floor := PackedFloat32Array()
var _floor_at := Vector3.INF
var _camo := 1.0
## Доли отставания рук на ходу (0…1) и раскрытия (ROCK_SPREAD…1), куда тянутся руки, время прошлой расстановки.
var trail_k := 0.0
var spread_k := 1.0
var _back := Vector3.ZERO
var _arm_t := NAN
var lite := false
## Муть от скальника и её MultiMesh; буфер мути — для тестов.
var dust := EcoSkalnikDust.new()
var dust_view: MultiMeshInstance3D
## Буфер мути (EcoDustBuffer, issue #732).
var dust_buffer: PackedFloat32Array:
	get:
		return _dust.data
var _dust := EcoDustBuffer.new()
## Последняя поза, отданная шейдеру (для тестов): время, поджатие, отставание в осях модели.
var pose_t := 0.0
var pose_spread := 1.0
var pose_trail := Vector2.ZERO


func _init(system: EcoSkalnik, on_lite := false) -> void:
	skalnik = system
	lite = on_lite
	name = "Скальник"
	body = Node3D.new()
	body.name = "Тело"
	add_child(body)
	mat_skin = _mat(true)
	mat_suckers = _mat(false)
	shell = MeshInstance3D.new()
	shell.name = "Кожа"
	shell.mesh = EcoSkalnikModel.mesh(mat_skin, mat_suckers)
	shell.layers = OceanView.LAYER_WORLD
	EcoShadows.cast(shell)
	body.add_child(shell)
	carry = MeshInstance3D.new()
	carry.name = "Добыча"
	carry.mesh = build_carry()
	carry.layers = OceanView.LAYER_WORLD
	carry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = CARRY
	carry.material_override = cm
	carry.visible = false
	add_child(carry)
	dust_view = GrazerView.build_dust(EcoSkalnikDust.POOL)
	add_child(dust_view)
	visible = skalnik.octo != null
	sync(0.0, Vector3(INF, INF, INF), true)


## Длина щупальца a — множитель 1 ± ARM_REACH (в геометрии, EcoSkalnikModel).
static func arm_reach(a: int) -> float:
	return EcoVary.spread(a, EcoVary.SIZE, ARM_REACH)


## Толщина щупальца a — 1 ± ARM_THICK (в геометрии).
static func arm_thick(a: int) -> float:
	return EcoVary.spread(a, EcoVary.WIDTH, ARM_THICK)


## Ритм колыхания щупальца a — 1 ± ARM_RATE (в COLOR.a, читает шейдер).
static func arm_rate(a: int) -> float:
	return EcoVary.spread(a, EcoVary.RATE, ARM_RATE)


## «Экономно» — модель одна на оба уровня; флаг хранится (сброс мира уровень не теряет), меш не пересобирается.
func set_lite(on: bool) -> void:
	lite = on


## Шаг доли к цели через dt: не быстрее 1 / ARM_RISE в секунду (dt больше 0,25 с — как 0,25: после паузы не
## прыгает); snap — сразу к цели (первая расстановка, сброс мира).
static func arm_step(k: float, goal: float, dt: float, snap := false) -> float:
	if snap:
		return goal
	return move_toward(k, goal, minf(dt, 0.25) / ARM_RISE)


## Где добыча: над мантией (CARRY_UP); since с мига захвата меньше CARRY_MOVE — ещё плывёт от from (захват
## лебёдки); stash (не INF) — тайник у дома: ближе LOWER_R добыча опускается к нему и на LOOT_HOME стоит
## ровно там.
static func carry_at(pos: Vector3, home: Vector3, stash: Vector3, from: Vector3, since: float) -> Vector3:
	var at := pos + Vector3(0, CARRY_UP, 0)
	if stash != Vector3.INF:
		var w := clampf((_flat(pos, home) - EcoSkalnik.LOOT_HOME) / (LOWER_R - EcoSkalnik.LOOT_HOME), 0.0, 1.0)
		at = stash.lerp(at, smoothstep(0.0, 1.0, w))
	if since < CARRY_MOVE:
		at = from.lerp(at, smoothstep(0.0, 1.0, maxf(since, 0.0) / CARRY_MOVE))
	return at


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Дальше скольких метров неподвижный камень не шевелит щупальцами.
func still_far() -> float:
	return FAR_LITE if lite else FAR


## Масштаб мантии в момент t при маскировке camo (1 — камень): вдох — выше и шире, «камень» — ROCK_BREATH размаха.
static func breath(camo: float, t: float) -> Vector3:
	var k := lerpf(1.0, ROCK_BREATH, clampf(camo, 0.0, 1.0)) * sin(t * TAU / BREATH_T)
	return Vector3(1.0 + BREATH_W * k, 1.0 + BREATH_H * k, 1.0 + BREATH_W * k)


## Общий шейдер вида: у кожи — карты цвета, нормалей и свечения (use_maps = 1), у чашечек — один цвет.
func _mat(with_maps: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = EcoShaders.shader(SHADER.replace("TRAIL_MAX_VALUE", str(TRAIL_MAX))
			.replace("WAVE_AMP_VALUE", str(WAVE_AMP)))
	mat.set_shader_parameter("use_maps", 1.0 if with_maps else 0.0)
	mat.set_shader_parameter("camo", 1.0)
	if with_maps:
		mat.set_shader_parameter("skin_tex", EcoSkalnikModel.skin)
		mat.set_shader_parameter("normal_map", EcoSkalnikModel.normal_map)
		mat.set_shader_parameter("glow_map", EcoSkalnikModel.glow_map)
		mat.set_shader_parameter("use_normal", 1.0)
	else:
		mat.set_shader_parameter("flat_color", EcoSkalnikModel.sucker_color)
	mat.set_shader_parameter("rock_color", ROCK)
	var roots := PackedVector3Array()
	var axes := PackedVector2Array()
	for a in ARMS:
		roots.append(EcoSkalnikModel.CHAINS[a][0])
		axes.append(EcoSkalnikModel.arm_axis(a))
	mat.set_shader_parameter("arm_roots", roots)
	mat.set_shader_parameter("arm_axes", axes)
	var floor_h := PackedFloat32Array()
	floor_h.resize(ARMS)
	mat.set_shader_parameter("floor_h", floor_h)
	return mat


## Треугольников в теле (для тестов; модель одна на оба уровня).
func tris() -> int:
	var n := 0
	var m := shell.mesh as ArrayMesh
	for s in m.get_surface_count():
		var idx := m.surface_get_array_index_len(s)
		n += idx / 3 if idx > 0 else m.surface_get_array_len(s) / 3
	return n


## Расставить скальника в момент t; ship — центр корабля (вдали камень не шевелится); force — переписать
## всё; info — корабль целиком (муть светлее в луче прожектора), flow — течение мира (уносит муть).
func sync(t: float, ship: Vector3, force := false, info: EcoLink.ShipState = null, flow := Vector3.ZERO) -> void:
	var sk := skalnik.octo
	if sk == null:
		return
	_sync_dust(t, ship, info, flow)
	var yaw := Basis(Vector3.UP, atan2(sk.dir.x, sk.dir.z))
	body.transform = Transform3D(yaw * Basis.from_scale(breath(sk.camo, t)), sk.pos)
	if sk.loot >= 0 and _loot_was < 0:
		# схватил — плывёт от захвата; первая расстановка (гость вошёл, сброс) — сразу на месте
		_grab_t = -INF if force or info == null else t
		_grab_from = info.claw if info else Vector3.ZERO
	_loot_was = sk.loot
	carry.visible = sk.loot >= 0
	if carry.visible:
		var stash := Vector3.INF
		if sk.state == EcoSkalnik.State.LOOT and _flat(sk.pos, sk.home) < LOWER_R:
			stash = EcoSkalnik.stash_point(sk.home, sk.loot)
			var g := skalnik.ground
			stash.y = (float(g.call(stash.x, stash.z)) if g.is_valid() else sk.home.y) + SAMPLE_LIFT
		carry.transform = Transform3D(Basis(Vector3.UP, t * 1.5),
			carry_at(sk.pos, sk.home, stash, _grab_from, t - _grab_t))
	if absf(sk.camo - _camo) > 0.002:
		_camo = sk.camo
		mat_skin.set_shader_parameter("camo", _camo)
		mat_suckers.set_shader_parameter("camo", _camo)
	var moving := sk.vel.length_squared() > 0.01
	var dt := t - _arm_t
	var snap := is_nan(_arm_t) or dt < 0.0
	_arm_t = t
	if moving:
		_back = sk.vel.normalized()
	var spread_goal := ROCK_SPREAD if sk.state == EcoSkalnik.State.ROCK else 1.0
	trail_k = arm_step(trail_k, 1.0 if moving else 0.0, dt, snap)
	spread_k = arm_step(spread_k, spread_goal, dt * (1.0 - ROCK_SPREAD), snap)
	var settled := trail_k == 0.0 and spread_k == spread_goal
	if not force and not moving and settled and sk.state == EcoSkalnik.State.ROCK \
			and sk.pos.distance_to(ship) > still_far():
		return
	_measure_floor(sk)
	pose_t = t
	pose_spread = spread_k
	var back_local := yaw.inverse() * Vector3(_back.x, 0, _back.y)
	pose_trail = Vector2(back_local.x, back_local.z) * trail_k
	var floor_local := PackedFloat32Array()
	floor_local.resize(ARMS)
	for a in ARMS:
		floor_local[a] = _floor[a] - sk.pos.y
	for m in [mat_skin, mat_suckers]:
		m.set_shader_parameter("pose_t", pose_t)
		m.set_shader_parameter("pose_spread", pose_spread)
		m.set_shader_parameter("pose_trail", pose_trail)
		m.set_shader_parameter("floor_h", floor_local)
	arm_writes += 1


func _sync_dust(t: float, ship: Vector3, info: EcoLink.ShipState, flow: Vector3) -> void:
	dust.update(skalnik, t, ship)
	_dust.pack(dust.dust, t, flow, info, EcoSkalnikDust.COLOR, EcoSkalnikDust.LIT,
			Seabed.mesh_height)
	_dust.upload(dust_view)   # буфер — только когда изменился (#133), пустой слой спрятан (#849)


## Дно под кончиками щупалец (в осях мира, по текущему курсу) меряется заново, только когда скальник
## сдвинулся больше чем на 0,25 м (дорого: Seabed.height — шум).
func _measure_floor(sk: EcoSkalnik.Octo) -> void:
	if _floor_at != Vector3.INF and sk.pos.distance_squared_to(_floor_at) < 0.0625:
		return
	_floor_at = sk.pos
	_floor.resize(ARMS)
	var yaw := Basis(Vector3.UP, atan2(sk.dir.x, sk.dir.z))
	var g := skalnik.ground
	for a in ARMS:
		var tip: Vector3 = EcoSkalnikModel.CHAINS[a][-1]
		var w := sk.pos + yaw * tip
		_floor[a] = float(g.call(w.x, w.z)) if g.is_valid() else sk.home.y
	ground_reads += 1


## Октаэдр 0,22 м (OctahedronGeometry(0.22) в браузере) — камешек в щупальцах.
static func build_carry() -> ArrayMesh:
	var st := KrabView._begin()
	var r := 0.22
	var v: Array[Vector3] = [Vector3(r, 0, 0), Vector3(0, 0, r), Vector3(-r, 0, 0), Vector3(0, 0, -r)]
	var top := Vector3(0, r, 0)
	var bot := Vector3(0, -r, 0)
	for k in 4:
		EcoMM.tri(st, v[k], v[(k + 1) % 4], top, Color.WHITE, Vector3.ZERO)
		EcoMM.tri(st, v[(k + 1) % 4], v[k], bot, Color.WHITE, Vector3.ZERO)
	return st.commit()
