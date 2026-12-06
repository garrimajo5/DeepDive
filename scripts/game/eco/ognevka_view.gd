class_name OgnevkaView
extends Node3D
## Огнёвки в сцене (js/creatures.js initStations): один MultiMesh на всех рачков всех станций, тело вытянуто по ходу.
## Форма — модель MOD-031 (`EcoOgnevkaModel`, встройка #2198: 100 треугольников, карты цвета и маски пятен; была —
## процедурная капсула 0,06 × 0,2 м, MeshBasicMaterial #FFA040). Стоит на слое отмели (OceanView.LAYER_WORLD).
## Свечение тёплых пятен панциря и оснований усиков — маской модели × #FF8A3C в шейдере через eco_bio (фактор GLB
## #FF410C красноват — красный у нас знак хищника); тело — картой модели, освещается.
## Рачки обирают веерник пустой станции — у кружева облачка взвеси (EcoOgnevkaDust): дочерний MultiMesh «Муть»
## в мировых координатах на общем шейдере EcoShaders.MIST, +1 вызов.
## «Экономно» (Б6, `set_lite`): на каждой станции рисуется половина рачков (10 → 5, LITE_KEEP — и у вершины, и на
## веернике): видимые — в начале буфера (`slot`), `visible_instance_count` отрезает остальных, скрытые не
## пересчитываются. Мир (рой на хищнике, кормёжка на веернике, укрытие) не меняется; облачка мути — как были.
## Модель одна на оба уровня (100 треуг. в бюджете обоих); колебание усиков гаснет sway_k = 0 (EcoShaders.follow).
## Рачок гребёт (Б3, `stroke`): толчком короче и толще (на STROKE_SHORT длины за четверть гребка) и плавно
## распрямляется, STROKE_RATE гребков в секунду (у каждого чуть свой ритм и фаза); висящий у вершины гребёт на
## STROKE_STILL размаха, бросок к хищнику — во весь. Гребок и колебание двух усиков-лент — вершинным шейдером по
## разметке notes MOD-031 (двойники — `stroke`/`stroke_amp` здесь и `EcoOgnevkaModel.antenna_k`), по времени мира
## (uniform sway_t — EcoShaders.set_sway_time, у гостя в такт хосту); размах гребка — в INSTANCE_CUSTOM.x буфера,
## фаза — в .y (переписываются только у шагнувших рачков, как прежняя поза).
## Рачки не клоны (Б4, «Вариативность в MultiMesh»): у каждого свой размер (±SIZE_SPREAD), яркость (±SHADE_SPREAD) и
## оттенок от красно-оранжевого до янтарного (±HUE_SPREAD) — хешем `EcoVary` от номера рачка, мир и его случай не
## меняются, у гостя тот же вид. Цвет — цвет экземпляра MultiMesh (в буфере линейный); шейдер делит на базовый
## COLOR — текстура модели видна сквозь вариацию, без двойного тонирования.

const COLOR := Color("ffa040")
## Свечение пятен в игре (#FF8A3C, не фактор GLB) — uniform glow_color.
const GLOW := Vector3(1.0, 0.5412, 0.2353)
## Гребок: сколько в секунду, на какую долю короче и толще в толчке, доля гребка на толчок, размах у висящего.
const STROKE_RATE := 2.2
const STROKE_SHORT := 0.18
const STROKE_WIDE := 0.08
const STROKE_HIT := 0.25
const STROKE_STILL := 0.35
## Колебание усиков-лент (шейдер, по разметке EcoOgnevkaModel): размах кончика (м), частота (рад/с), сдвиг фаз
## левого и правого (рад) — машут вразнобой, как грудные плавники пестрянок.
const ANT_AMP := 0.02
const ANT_RATE := 3.0
const ANT_SKEW := 1.2
## Разброс по рачкам: размер, яркость, сдвиг тона (доля круга цветов).
const SIZE_SPREAD := 0.15
const SHADE_SPREAD := 0.2
const HUE_SPREAD := 0.035
## Чисел на рачка в буфере: матрица 3×4, цвет, INSTANCE_CUSTOM (размах гребка, фаза).
const STRIDE := 20

const SHADER := """
shader_type spatial;
render_mode cull_disabled;   // модель MOD-031 двусторонняя (усики-ленты и бахрома)
""" + EcoGlow.GLSL + """
uniform sampler2D skin_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D mask_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 glow_color : source_color;
uniform float rough = 0.4;
uniform float spec = 0.55;
// время мира (EcoShaders.set_sway_time, у гостя в такт хосту); «Экономно» гасит колебание усиков (sway_k = 0)
uniform float sway_t = 0.0;
uniform float sway_k = 1.0;
// базовый цвет рачка (линейный COLOR): цвет экземпляра делится на него — вариация поверх текстуры модели
const vec3 BASE = vec3(%s, %s, %s);
const float S_RATE = %s;
const float S_SHORT = %s;
const float S_WIDE = %s;
const float S_HIT = %s;
const float ANT_AMP_G = %s;
const float ANT_RATE_G = %s;
const float ANT_SKEW_G = %s;
// усики-ленты: основания и кончики — разметка notes MOD-031 (двойник EcoOgnevkaModel.antenna_k)
const vec3 ANT_BL = vec3(%s, %s, %s);
const vec3 ANT_TL = vec3(%s, %s, %s);
const vec3 ANT_BR = vec3(%s, %s, %s);
const vec3 ANT_TR = vec3(%s, %s, %s);

float antenna_seg(vec3 p, vec3 base, vec3 tip) {
	vec3 d = tip - base;
	float l = length(d);
	vec3 t = d / l;
	float s = dot(p - base, t) / l;
	float on = step(0.0, s) * step(s, 1.05) * step(length(p - base - t * dot(p - base, t)), 0.025);
	return clamp(s, 0.0, 1.0) * on;
}

void vertex() {
	float ph = INSTANCE_CUSTOM.y;
	float amp = INSTANCE_CUSTOM.x;
	// колебание усиков — вес по разметке (до сжатия гребком)
	float w = max(antenna_seg(VERTEX, ANT_BL, ANT_TL), antenna_seg(VERTEX, ANT_BR, ANT_TR));
	VERTEX.y += sin(sway_t * ANT_RATE_G + ph * 6.2831853 + sign(VERTEX.x) * ANT_SKEW_G) * ANT_AMP_G * w * sway_k;
	// гребок — двойник OgnevkaView.stroke по времени мира: короче по оси тела, толще поперёк
	float rate = S_RATE * (0.85 + 0.3 * fract(ph * 3.7));
	float k = fract(sway_t * rate + ph);
	float c = k < S_HIT ? sin(k / S_HIT * 1.5707963) : 0.5 + 0.5 * cos(3.1415926 * (k - S_HIT) / (1.0 - S_HIT));
	c *= amp;
	VERTEX.z *= 1.0 - S_SHORT * c;
	VERTEX.xy *= 1.0 + S_WIDE * c;
}

void fragment() {
	ALBEDO = texture(skin_tex, UV).rgb * (COLOR.rgb / BASE);
	ROUGHNESS = rough;
	SPECULAR = spec;
	EMISSION = eco_bio(glow_color * texture(mask_tex, UV).r) * (COLOR.r / BASE.r);
}
"""

## Код шейдера с числами гребка и разметки усиков из констант и EcoOgnevkaModel.
static func shader_code() -> String:
	var b := COLOR.srgb_to_linear()
	var m := EcoOgnevkaModel
	return SHADER % [_f(b.r), _f(b.g), _f(b.b), _f(STROKE_RATE), _f(STROKE_SHORT), _f(STROKE_WIDE), _f(STROKE_HIT),
		_f(ANT_AMP), _f(ANT_RATE), _f(ANT_SKEW),
		_f(m.ANT_BASE_L.x), _f(m.ANT_BASE_L.y), _f(m.ANT_BASE_L.z),
		_f(m.ANT_TIP_L.x), _f(m.ANT_TIP_L.y), _f(m.ANT_TIP_L.z),
		_f(m.ANT_BASE_R.x), _f(m.ANT_BASE_R.y), _f(m.ANT_BASE_R.z),
		_f(m.ANT_TIP_R.x), _f(m.ANT_TIP_R.y), _f(m.ANT_TIP_R.z)]


static func _f(x: float) -> String:
	return "%.5f" % x

var ognevka: EcoOgnevka
var mesh: MultiMeshInstance3D
## Последние места рачков (для тестов — сервер отрисовки без экрана экземпляры не хранит).
var placed: Array[Transform3D] = []
var _buffer := PackedFloat32Array()
## Время мира прошлого `sync` (гребок при пересборке на «Экономно»).
var _t := 0.0

## Облачка у веерника (EcoOgnevkaDust); буфер — для тестов.
var dust := EcoOgnevkaDust.new()
var dust_view: MultiMeshInstance3D
var dust_buffer: PackedFloat32Array:
	get:
		return _dust.data
var _dust := EcoDustBuffer.new()

## «Экономно»: у станции рисуются рачки с номерами k < LITE_KEEP.
const LITE_KEEP := EcoOgnevka.PER_STATION / 2
var lite := false


func _init(system: EcoOgnevka, on_lite := false) -> void:
	ognevka = system
	name = "Огнёвки"
	mesh = MultiMeshInstance3D.new()
	mesh.name = "Рачки"
	mesh.layers = OceanView.LAYER_WORLD
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true   # размах и фаза гребка — вершинному шейдеру
	mm.mesh = build()
	mm.instance_count = maxi(1, ognevka.leeches.stations.size() * EcoOgnevka.PER_STATION)
	mesh.multimesh = mm
	mesh.custom_aabb = AABB(Vector3(-400, -200, -400), Vector3(800, 400, 800))
	add_child(mesh)
	dust_view = GrazerView.build_dust(EcoOgnevkaDust.POOL)
	add_child(dust_view)
	if on_lite:
		set_lite(true)
	else:
		sync(true)


## «Экономно» — половина рачков каждой станции; буфер переписывается целиком сразу.
func set_lite(on: bool) -> void:
	if lite == on:
		return
	lite = on
	var n := ognevka.leeches.stations.size()
	mesh.multimesh.visible_instance_count = lite_count(n) if on else -1
	sync(true)


## Рисуется ли на «Экономно» рачок номер k своей станции: первые LITE_KEEP — в них и чётные (кружат у вершины), и
## нечётные (кормятся на веернике пустой станции), так что на «Экономно» рачки остаются в обоих местах.
static func lite_shown(k: int) -> bool:
	return k < LITE_KEEP


## Сколько рачков рисуется на «Экономно» у n станций.
static func lite_count(n: int) -> int:
	return n * LITE_KEEP


## Место рачка номер i (n станций) в буфере: на «Экономно» видимые — в начале, по станциям.
static func slot(i: int, n: int, on_lite: bool) -> int:
	if not on_lite:
		return i
	var st := i / EcoOgnevka.PER_STATION
	var k := i % EcoOgnevka.PER_STATION
	if lite_shown(k):
		return st * LITE_KEEP + k
	return n * LITE_KEEP + st * (EcoOgnevka.PER_STATION - LITE_KEEP) + k - LITE_KEEP


## Сколько рачков рисуется сейчас.
func drawn() -> int:
	var v := mesh.multimesh.visible_instance_count
	return mesh.multimesh.instance_count if v < 0 else v


## Меш рачка — модель MOD-031 (`EcoOgnevkaModel.mesh`, кэш общий на пересборки мира); материал — свой шейдер
## (гребок и усики по разметке, свечение пятен через eco_bio), миром времени и «Экономно» — EcoShaders.follow.
static func build() -> ArrayMesh:
	var mesh := EcoOgnevkaModel.mesh()
	if mesh.surface_get_material(0) == null:
		var mat := ShaderMaterial.new()
		mat.shader = EcoShaders.shader(shader_code())
		mat.set_shader_parameter("skin_tex", EcoOgnevkaModel.skin)
		mat.set_shader_parameter("mask_tex", EcoOgnevkaModel.mask)
		mat.set_shader_parameter("glow_color", GLOW)
		mesh.surface_set_material(0, EcoShaders.follow(mat))
	return mesh


## Сжатие рачка в гребке (0 — распрямлён, 1 — толчок во весь размах) в момент t: фаза phase, ход speed, м/с.
## Толчок — за STROKE_HIT гребка, распрямление — плавно остаток; ритм — STROKE_RATE ±15 % по фазе.
## Двойник вершинного шейдера модели (#2198): кривая — от времени мира sway_t, размах — из INSTANCE_CUSTOM.x.
static func stroke(t: float, phase: float, speed: float) -> float:
	var rate := STROKE_RATE * (0.85 + 0.3 * fposmod(phase * 3.7, 1.0))
	var k := fposmod(t * rate + phase / TAU, 1.0)
	var c := sin(k / STROKE_HIT * PI * 0.5) if k < STROKE_HIT \
			else 0.5 + 0.5 * cos(PI * (k - STROKE_HIT) / (1.0 - STROKE_HIT))
	return c * stroke_amp(speed)


## Размах гребка при ходе speed, м/с: висящий — STROKE_STILL, бросок DART — во весь. Уезжает в INSTANCE_CUSTOM.x.
static func stroke_amp(speed: float) -> float:
	return clampf(STROKE_STILL + (1.0 - STROKE_STILL) * speed / EcoOgnevka.DART, 0.0, 1.0)


## Размер рачка номер i (множитель капсулы).
static func shrimp_scale(i: int) -> float:
	return EcoVary.spread(i, EcoVary.SIZE, SIZE_SPREAD)


## Цвет рачка номер i: COLOR со сдвигом тона и яркости (sRGB, цвет экземпляра).
static func shrimp_color(i: int) -> Color:
	var c := COLOR
	c.h = fposmod(c.h + (EcoVary.unit(i, EcoVary.HUE) * 2.0 - 1.0) * HUE_SPREAD, 1.0)
	var k := EcoVary.spread(i, EcoVary.SHADE, SHADE_SPREAD)
	return Color(c.r * k, c.g * k, c.b * k, 1.0)


## Цвет рачка в буфере на месте slot (sRGB, для тестов).
func color_at(slot: int) -> Color:
	var o := slot * STRIDE + 12
	return Color(_buffer[o], _buffer[o + 1], _buffer[o + 2], _buffer[o + 3]).linear_to_srgb()


## Тело вдоль хода рачка: нос модели (+Z) — по направлению dir, спина (+Y) — вверх; size — размер рачка
## (shrimp_scale). Гребок не в расстановке — он в вершинном шейдере по времени мира (#2198); t не нужен.
static func place(s: EcoOgnevka.Shrimp, t := 0.0, size := 1.0) -> Transform3D:
	var z := s.dir
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 1e-6:
		x = Vector3.RIGHT
	x = x.normalized()
	return Transform3D(Basis(x * size, z.cross(x) * size, z * size), s.p)


## Переписывает только рачков, шагнувших в этом шаге мира (EcoOgnevka шагает их половинами); all — всех;
## t — время мира (гребок; меньше нуля — прошлое). На «Экономно» скрытые рачки не пересчитываются.
func sync(all := false, t := -1.0) -> void:
	if t < 0.0:
		t = _t
	_t = t
	var mm := mesh.multimesh
	var n := mini(ognevka.shrimp.size(), mm.instance_count)
	if placed.size() != n or _buffer.size() != mm.instance_count * STRIDE:
		placed.resize(n)
		_buffer.resize(mm.instance_count * STRIDE)
		_buffer.fill(0.0)
		all = true
	var from := 0 if all else ognevka.moved_half()
	var stride := 1 if all else 2
	var stations := ognevka.leeches.stations.size()
	for i in range(from, n, stride):
		if lite and not lite_shown(i % EcoOgnevka.PER_STATION):
			continue
		var s := ognevka.shrimp[i]
		var x := place(s, t, shrimp_scale(i))
		placed[i] = x
		var b := x.basis
		var o := slot(i, stations, lite) * STRIDE
		var col := shrimp_color(i).srgb_to_linear()
		_buffer[o + 12] = col.r; _buffer[o + 13] = col.g; _buffer[o + 14] = col.b; _buffer[o + 15] = 1.0
		# размах и фаза гребка вершинному шейдеру (двойник stroke по времени мира — там)
		_buffer[o + 16] = stroke_amp(s.v.length())
		_buffer[o + 17] = fposmod(s.phase / TAU, 1.0)
		_buffer[o] = b.x.x; _buffer[o + 1] = b.y.x; _buffer[o + 2] = b.z.x; _buffer[o + 3] = x.origin.x
		_buffer[o + 4] = b.x.y; _buffer[o + 5] = b.y.y; _buffer[o + 6] = b.z.y; _buffer[o + 7] = x.origin.y
		_buffer[o + 8] = b.x.z; _buffer[o + 9] = b.y.z; _buffer[o + 10] = b.z.z; _buffer[o + 11] = x.origin.z
	mm.buffer = _buffer


## Облачка у веерников в момент t (время мира); flow — течение (сносит облачка).
func sync_dust(t: float, ship: EcoLink.ShipState, flow := Vector3.ZERO) -> void:
	dust.update(ognevka, t, ship.pos if ship != null else Vector3.ZERO)
	_dust.pack(dust.dust, t, flow, ship, EcoOgnevkaDust.COLOR, EcoOgnevkaDust.LIT)
	_dust.upload(dust_view)   # буфер — только когда изменился (#133), пустой слой спрятан (#849)
