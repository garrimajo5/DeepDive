class_name MothView
extends Node3D
## Ледяная моль у Светового колодца 05 в сцене (#836, часть 2; ART-080): все рачки — один MultiMesh карточек атласа
## `models/ledyanaya-mol-atlas.png` (2×2 ракурса, не кадры), лицом к камере, обычное альфа-смешение, без теней и
## без своего свечения: панцирь светит только отражённым светом — в луче прожектора бликует (#D9EDF2), без света
## тонет в темноте (правило `test_eco_lit`). Буфер (место и INSTANCE_CUSTOM.x — клетка атласа) переписывается каждый
## кадр, пока корабль у колодца
## (`EcoMoth.near`); дальше узел скрыт и ничего не пишет. «Экономно» — первые COUNT_LITE рачков. Слой отмели.
## Моль на стекле (#836, часть 4) — тот же MultiMesh: после рачков в воде идут сидящие на наружном стекле (до GLASS),
## место — из осей корабля в мир (`Swarm.glass_world`); корабль их не освещает изнутри — на светлой воде они тёмные
## точки, в луче — блики. Сидящий садится и слетает размером карточки (`Swarm.glass_k`), клетка атласа у места на
## стекле своя и не прыгает, когда слетел сосед; корабль ушёл от колодца — рисуются только слетающие со стекла
## (рамка — вокруг корабля).
## Рачки кувыркаются (Б3, `glint`): панцирь то ловит свет, то отворачивается — карточка плавно вспыхивает и гаснет
## до GLINT_LOW яркости, у каждого свой ритм и фаза (INSTANCE_CUSTOM.y), время мира — uniform `world_t` (у гостя то же).
## Шейдеров и вызовов не прибавилось, и на «Экономно».
## Рачки не клоны (Б4, `EcoVary`): у каждого свой размер (±SIZE_SPREAD) и яркость панциря (±SHADE_SPREAD,
## INSTANCE_CUSTOM.z) — по номеру рачка (сидящий на стекле — COUNT + место), мир и его случай не меняются.
## Муть на стекле (#2211; бестиарий: «облепляет стекло — обзор пилота мутнеет»; мутность ART-080: ≈ 10 % в середине,
## до 25 % у краёв): молочная плёнка на носовом окне изнутри (квад у квада стекла мостика), видна из кресла — сами
## карточки рачков снаружи за стеклом с места пилота не различимы. Сила — доля сидящих, профиль — MURK_COLS колонок
## поперёк окна по местам посадки (вес — `Swarm.glass_k`): рачки гуще у стоек (EDGE_POW) — муть у кромки, центр
## окна свободен. Рой слетел (свет погас, ход, уход от колодца) — плёнка тает вместе с ним. Дымка без своего света
## (узел «Муть» — прозрачная дымка в GLOW `test_eco_lit`), один вызов отрисовки и только у колодца.

const ATLAS := "res://models/ledyanaya-mol-atlas.png"
## Карточка, м: рачок 5 мм с лапками; на экране телефона он был бы меньше пикселя, поэтому карточка крупнее
## (как хлопья взвеси ART-058) — моль читается россыпью бликов в луче; тело рачка — около половины карточки.
const SIZE := 0.18
## Дальше этого карточки гаснут (м от камеры).
const FADE_FAR := 32.0
## Цвет панциря — блик моли из палитры ART-080.
const TINT := Color("d9edf2")
## Чисел на экземпляр: transform 3 × 4 и свои данные (4).
const STRIDE := 16
const CUSTOM := 12
## Блик кувырка: ритм, рад/с (плюс до GLINT_SPREAD по фазе), острота вспышки и яркость отвернувшегося.
const GLINT_RATE := 1.6
const GLINT_SPREAD := 1.2
const GLINT_SHARP := 3.0
const GLINT_LOW := 0.45
## Разброс особей: размер карточки и яркость панциря.
const SIZE_SPREAD := 0.15
const SHADE_SPREAD := 0.2

## Муть на стекле (#2211): колонок профиля поперёк окна; колонка насыщена, когда в ней сидит MURK_COL_FULL рачков
## (вес `Swarm.glass_k`); полная сила, когда сидит glass_max · MURK_SIT. Плёнка — в осях корабля: размер квада
## стекла мостика, на 2 см ближе к пилоту (у стекла — BridgePlan.NOSE_INNER − 0,05). Тон — молочная взвесь ART-080.
const MURK_COLS := 16
const MURK_COL_FULL := 6.0
const MURK_SIT := 0.75
const MURK_Y := (BridgePlan.WINDOW_TOP + BridgePlan.WINDOW_BOTTOM) * 0.5
const MURK_Z := BridgePlan.NOSE_INNER - 0.03
const MURK_TINT := Color("d5dedd")

## Плёнка мути (молочная, без своего света): альфа — сила × (0,07 + 0,38 · колонка) — при полном рое читается у
## кромки на фоне светлой воды (ART-080 «≈ 10 % в середине, до 25 % у краёв» оказалось ниже порога заметности из
## кресла — #2211); лёгкое статичное пятно, чтобы не читалось ровным градиентом; мягкая кромка квада — на случай
## доли миллиметра расхождения с рамой окна.
const MURK_CODE := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled, unshaded;
uniform vec3 tint : source_color;
uniform float strength = 0.0;
uniform float cols[16];
float murk_hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}
void fragment() {
	float u = clamp(UV.x, 0.0, 0.9999) * 16.0;
	int i0 = int(u);
	float c = mix(cols[i0], cols[min(i0 + 1, 15)], fract(u));
	vec2 gv = UV * vec2(9.0, 4.0);
	vec2 gi = floor(gv);
	vec2 gf = fract(gv);
	gf = gf * gf * (3.0 - 2.0 * gf);
	float n = mix(mix(murk_hash(gi), murk_hash(gi + vec2(1.0, 0.0)), gf.x),
			mix(murk_hash(gi + vec2(0.0, 1.0)), murk_hash(gi + vec2(1.0, 1.0)), gf.x), gf.y);
	float a = strength * (0.07 + 0.38 * c) * (0.7 + 0.6 * n);
	a *= smoothstep(0.0, 0.03, UV.x) * (1.0 - smoothstep(0.97, 1.0, UV.x))
		* smoothstep(0.0, 0.05, UV.y) * (1.0 - smoothstep(0.95, 1.0, UV.y));
	ALBEDO = tint;
	ALPHA = a;
}
"""

const CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color;
uniform float fade_far = 32.0;
uniform float world_t = 0.0;
uniform float glint_rate = 1.6;
uniform float glint_spread = 1.2;
uniform float glint_sharp = 3.0;
uniform float glint_low = 0.45;
varying float fade;
varying float glint;
varying float shade;
varying vec2 cell;
void vertex() {
	float ph = INSTANCE_CUSTOM.y;
	float w = 0.5 + 0.5 * sin(world_t * (glint_rate + glint_spread * fract(ph * 0.159155)) + ph);
	glint = mix(glint_low, 1.0, pow(w, glint_sharp));
	shade = INSTANCE_CUSTOM.z;
	vec3 o = MODEL_MATRIX[3].xyz;
	float s = length(MODEL_MATRIX[0].xyz);
	float c = INSTANCE_CUSTOM.x;
	cell = vec2(mod(c, 2.0), floor(c / 2.0));
	float far = length((VIEW_MATRIX * vec4(o, 1.0)).xyz);
	fade = clamp(1.0 - far / fade_far, 0.0, 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s,
		vec4(o, 1.0));
}
void fragment() {
	// клетка 128² из 256², UV зажаты внутри клетки (поля 32 px) — без подтекания соседа на мипах
	vec2 uv = (cell + clamp(UV, vec2(0.02), vec2(0.98))) * 0.5;
	vec4 t = texture(atlas, uv);
	ALBEDO = tint * t.rgb * glint * shade;
	ROUGHNESS = 0.35;
	SPECULAR = 0.7 * glint;
	ALPHA = t.a * fade * 0.9;
}
"""

## Рамка роя у колодца: круг ACTIVE с запасом на корпус; вдали — SHIP_BOX вокруг корабля (слетают со стекла).
const WELL_BOX := AABB(Vector3(EcoMoth.WELL.x - EcoMoth.ACTIVE - 20.0, -80.0, EcoMoth.WELL.y - EcoMoth.ACTIVE - 20.0),
		Vector3((EcoMoth.ACTIVE + 20.0) * 2.0, 80.0, (EcoMoth.ACTIVE + 20.0) * 2.0))
const SHIP_BOX := 30.0

var moth: EcoMoth
var cards: MultiMeshInstance3D
var material: ShaderMaterial
## Плёнка мути на окне (#2211) и её материал; профиль колонок — в `_murk_cols` (переиспользуется, не аллоцируется).
var murk: MeshInstance3D
var murk_mat: ShaderMaterial
var _murk_cols := PackedFloat32Array()
## Последний буфер (для тестов) и сколько раз его писали.
var buffer := PackedFloat32Array()
var writes := 0


func _init(system: EcoMoth) -> void:
	moth = system
	name = "Ледяная моль"
	cards = MultiMeshInstance3D.new()
	cards.name = "Рачки моли"
	cards.layers = OceanView.LAYER_WORLD
	cards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = build_mesh()
	material = mm.mesh.material as ShaderMaterial
	mm.instance_count = moth.swarm.pos.size() + EcoMoth.GLASS
	cards.multimesh = mm
	# рой ходит у колодца, стекло — с кораблём ближе ACTIVE: рамка — круг ACTIVE с запасом на корпус
	cards.custom_aabb = WELL_BOX
	add_child(cards)
	buffer.resize(mm.instance_count * STRIDE)
	for i in mm.instance_count:
		var b := i * STRIDE
		buffer[b] = 1.0
		buffer[b + 5] = 1.0
		buffer[b + 10] = 1.0
		buffer[b + CUSTOM] = float(i % 4)
		buffer[b + CUSTOM + 1] = phase_of(i)
		buffer[b + CUSTOM + 2] = moth_shade(i)
	murk = MeshInstance3D.new()
	murk.name = "Муть"
	var q := QuadMesh.new()
	q.size = Vector2(2.0 * BridgePlan.WINDOW_HALF, BridgePlan.WINDOW_TOP - BridgePlan.WINDOW_BOTTOM)
	murk.mesh = q
	murk_mat = EcoShaders.material(MURK_CODE, {"tint": MURK_TINT})
	murk.material_override = murk_mat
	murk.layers = OceanView.LAYER_WORLD
	murk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	murk.visible = false
	add_child(murk)
	_murk_cols.resize(MURK_COLS)
	visible = false


static func build_mesh() -> QuadMesh:
	var m := QuadMesh.new()
	m.size = Vector2.ONE * SIZE
	m.material = EcoShaders.material(CODE, {"atlas": load(ATLAS), "tint": TINT, "fade_far": FADE_FAR,
			"glint_rate": GLINT_RATE, "glint_spread": GLINT_SPREAD, "glint_sharp": GLINT_SHARP, "glint_low": GLINT_LOW})
	return m


## Фаза кувырка карточки i, рад (золотое сечение — соседи вразнобой).
static func phase_of(i: int) -> float:
	return fposmod(i * 0.618034, 1.0) * TAU


## Размер рачка с номером id (доля SIZE): свой у каждого, один и тот же при каждом вызове.
static func moth_scale(id: int) -> float:
	return EcoVary.spread(id, EcoVary.SIZE, SIZE_SPREAD)


## Яркость панциря рачка с номером id (множитель цвета в шейдере).
static func moth_shade(id: int) -> float:
	return EcoVary.spread(id, EcoVary.SHADE, SHADE_SPREAD)


## Яркость блика рачка с фазой ph в момент t (двойник шейдера): 1 — панцирь к свету, GLINT_LOW — отвернулся.
static func glint(t: float, ph: float) -> float:
	var w := 0.5 + 0.5 * sin(t * (GLINT_RATE + GLINT_SPREAD * fposmod(ph * 0.159155, 1.0)) + ph)
	return lerpf(GLINT_LOW, 1.0, pow(w, GLINT_SHARP))


## Рой у колодца — места в буфер; корабль далеко — узел скрыт. t — время мира (блик кувырка).
func sync(ship: EcoLink.ShipState, t := 0.0) -> void:
	var sw := moth.swarm
	var at_well := EcoMoth.near(ship)
	if not at_well and sw.on_glass == 0:
		visible = false
		return
	visible = true
	material.set_shader_parameter("world_t", t)
	var mm := cards.multimesh
	if mm.instance_count != sw.pos.size() + EcoMoth.GLASS:
		return
	var n := 0
	if at_well:
		cards.custom_aabb = WELL_BOX
		for i in sw.active:
			_put(i, sw.pos[i], 1.0, i % 4, i)
		n = sw.active
	else:
		cards.custom_aabb = AABB(ship.pos - Vector3.ONE * SHIP_BOX, Vector3.ONE * SHIP_BOX * 2.0)
	for k in sw.glass_max:
		if sw.glass_life[k] > 0.0:
			_put(n, sw.glass_world(ship, k), sw.glass_k(k), (EcoMoth.COUNT + k) % 4, EcoMoth.COUNT + k)
			n += 1
	mm.buffer = buffer
	mm.visible_instance_count = n
	writes += 1
	_sync_murk(ship)


## Муть на стекле (#2211): профиль по колонкам окна из мест посадки (вес — `Swarm.glass_k`; севший за краем окна —
## в крайнюю колонку: его плёнка читается у кромки), сила — доля сидящих от glass_max · MURK_SIT; плёнка следует за
## кораблём (те же оси, что у `Swarm.glass_world`). Сидящих почти нет — плёнка скрыта, uniform не пишется.
func _sync_murk(ship: EcoLink.ShipState) -> void:
	var sw := moth.swarm
	var total := 0.0
	for i in MURK_COLS:
		_murk_cols[i] = 0.0
	for k in sw.glass_max:
		if sw.glass_life[k] <= 0.0:
			continue
		var w := sw.glass_k(k)
		if w <= 0.0:
			continue
		var x := clampf(sw.glass[k].x, -BridgePlan.WINDOW_HALF + 1e-3, BridgePlan.WINDOW_HALF - 1e-3)
		_murk_cols[int((x + BridgePlan.WINDOW_HALF) / (2.0 * BridgePlan.WINDOW_HALF) * MURK_COLS)] += w
		total += w
	murk.visible = total > 0.05
	if not murk.visible:
		return
	for i in MURK_COLS:
		_murk_cols[i] = minf(_murk_cols[i] / MURK_COL_FULL, 1.0)
	# соседние колонки подмешиваются: полоса мути шире одной колонки, из кресла читается (#2211)
	var smoothed := PackedFloat32Array(_murk_cols)
	for i in MURK_COLS:
		var l := _murk_cols[maxi(i - 1, 0)]
		var r := _murk_cols[mini(i + 1, MURK_COLS - 1)]
		smoothed[i] = minf(0.5 * _murk_cols[i] + 0.25 * (l + r), 1.0)
	murk_mat.set_shader_parameter("strength", clampf(total / (sw.glass_max * MURK_SIT), 0.0, 1.0))
	murk_mat.set_shader_parameter("cols", smoothed)
	murk.global_transform = Transform3D(Basis(Vector3.UP, ship.yaw),
			ship.pos + Vector3(0.0, MURK_Y, MURK_Z).rotated(Vector3.UP, ship.yaw))


## Карточка i: место, доля размера s, клетка атласа cell; фаза кувырка, размер и яркость — по номеру рачка id
## (свои у рачка, не у места в буфере).
func _put(i: int, p: Vector3, s: float, cell: int, id: int) -> void:
	var b := i * STRIDE
	buffer[b + CUSTOM + 1] = phase_of(id)
	buffer[b + CUSTOM + 2] = moth_shade(id)
	s *= moth_scale(id)
	buffer[b] = s
	buffer[b + 5] = s
	buffer[b + 10] = s
	buffer[b + CUSTOM] = float(cell)
	buffer[b + 3] = p.x
	buffer[b + 7] = p.y
	buffer[b + 11] = p.z


## Место, размер и клетка атласа карточки n из буфера.
func scale_at(n: int) -> float:
	return buffer[n * STRIDE]


func cell_at(n: int) -> int:
	return int(buffer[n * STRIDE + CUSTOM])


func phase_at(n: int) -> float:
	return buffer[n * STRIDE + CUSTOM + 1]


func shade_at(n: int) -> float:
	return buffer[n * STRIDE + CUSTOM + 2]


## Место рачка n из буфера.
func origin_at(n: int) -> Vector3:
	var b := n * STRIDE
	return Vector3(buffer[b + 3], buffer[b + 7], buffer[b + 11])
