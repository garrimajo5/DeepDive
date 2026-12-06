extends TestCase
## Общие шейдеры живого мира (issue #279): каждый новый шейдер — ~5 программ и доли секунды прогрева на телефоне.
## Одинаковый код — один ресурс, похожие материалы мест и видов — общий код EcoShaders с числами в uniform.

## Сколько разных шейдеров у живого мира — потолок. Вырос — проверить, нельзя ли взять общий из EcoShaders.
## 23 — бахрома колодца 05 (#836, `FringeView`): нить из полос с отводом в базисе экземпляра и следом касания по
## INSTANCE_CUSTOM — ни один общий шейдер этого не умеет.
## 24 — ореол силуэта серпохвоста (Б4, `EcoSilhouette`): второй проход без света сложением у тел GLB — у общих
## шейдеров нет ни скина StandardMaterial3D, ни сложения без тумана.
## 25 — купольник у 07 (#837, `DomeView`): модель MOD-022 со своим PBR-материалом GLB (четыре карты и маска
## фотофоров) — общие шейдеры мира карт нормалей и свечения по маске не берут.
## 26 — огнёвка (#2198, `OgnevkaView`): модель MOD-031 — гребок и колебание усиков по разметке в вершинном
## шейдере (как щупальца скальника MOD-030) — общие шейдеры мира анимации по разметке не умеют.
## 27 — кольчужник (#2186, модель MOD-027, `KrabView`): вершинная анимация шести ног в шейдере (поворот вокруг
## корня ноги по разметке COLOR вершин) плюс карты цвета/нормалей/свечения — общие шейдеры этого не умеют.
## 28 — скальник (#2193): модель MOD-030 — колыхание, поджатие и укладка восьми щупалец по разметке вершин
## в вершинном шейдере (как шаг ног кольчужника MOD-027) — общие шейдеры мира анимации по COLOR-разметке
## не умеют.
const ECO_BUDGET := 28


func test_same_code_same_shader() -> void:
	var a := EcoShaders.shader(EcoShaders.MOSS)
	eq(EcoShaders.shader(EcoShaders.MOSS), a, "тот же код — тот же ресурс")
	ok(EcoShaders.shader(EcoShaders.SPOT) != a, "другой код — другой шейдер")
	var m1 := EcoShaders.stone(Color.RED, 0.3, 0.9, 0.2)
	var m2 := EcoShaders.stone(Color.BLUE, 0.45, 0.95, 0.15)
	eq(m1.shader, m2.shader, "камни с разными числами — один шейдер")
	near(float(m2.get_shader_parameter("fill")), 0.45, 1e-6, "подсветка — в uniform")
	eq(float(m1.get_shader_parameter("flicker")), 0.0, "камень по умолчанию не мерцает")


func test_mist_modes() -> void:
	var a := EcoShaders.mist(EcoShaders.Mist.BELL)
	var b := EcoShaders.mist(EcoShaders.Mist.COLUMN, {"strength": 0.45})
	eq(a.shader, b.shader, "купол и столб света — один шейдер")
	eq(int(a.get_shader_parameter("mode")), EcoShaders.Mist.BELL, "что рисовать — в uniform")
	eq(int(b.get_shader_parameter("mode")), EcoShaders.Mist.COLUMN, "столб — свой режим")
	near(float(b.get_shader_parameter("strength")), 0.45, 1e-6, "числа вида — в uniform")
	# режимы шейдера совпадают с enum: ветки mode == 1…5, остальное — столб
	for m in range(1, EcoShaders.Mist.COLUMN):
		ok(EcoShaders.MIST.contains("mode == %d" % m), "ветка режима %d" % m)
	ok(not EcoShaders.MIST.contains("mode == %d" % EcoShaders.Mist.COLUMN), "столб — последняя ветка")
	ok(EcoShaders.MIST.contains("depth_draw_never") and EcoShaders.MIST.contains("unshaded"), "без света и глубины")


func test_plant_modes() -> void:
	var a := EcoShaders.plant(EcoShaders.Plant.KELP)
	var b := EcoShaders.plant(EcoShaders.Plant.ORGAN, {"shade": 0.45, "spec": 0.1})
	eq(a.shader, b.shader, "лента и орган — один шейдер")
	eq(int(b.get_shader_parameter("mode")), EcoShaders.Plant.ORGAN, "что рисовать — в uniform")
	near(float(b.get_shader_parameter("shade")), 0.45, 1e-6, "числа вида — в uniform")
	# режимы шейдера совпадают с enum: у листа и веера — свои ветки, остальное — цвет вершины; колыхание — по bend (test_eco_sway)
	eq(EcoShaders.Plant.KELP, 0, "лента — режим 0 (качание)")
	ok(EcoShaders.PLANT.contains("mode == %d" % EcoShaders.Plant.LEAF), "ветка листа")
	ok(EcoShaders.PLANT.contains("mode == %d" % EcoShaders.Plant.FAN), "ветка веера")
	ok(not EcoShaders.PLANT.contains("mode == %d" % EcoShaders.Plant.ORGAN), "орган — последняя ветка")
	ok(EcoShaders.PLANT.contains("cull_disabled") and not EcoShaders.PLANT.contains("unshaded"), "со светом, обе стороны")


func test_moss_glow_padded() -> void:
	var g := PackedFloat32Array([0.5, 1.0, 0.25])
	var out := EcoShaders.moss_glow(g)
	eq(out.size(), EcoShaders.MOSS_MAX, "массив по размеру шейдера")
	near(out[1], 1.0, 1e-6, "яркость пятна на месте")
	eq(out[EcoShaders.MOSS_MAX - 1], 0.0, "лишние — ноль")
	eq(g.size(), 3, "исходный массив не тронут")
	ok(EcoShaders.MOSS.contains("glow[%d]" % EcoShaders.MOSS_MAX), "MOSS_MAX совпадает с шейдером")


## Ключ шейдера узла по имени (в ShaderKey.collect у ключа только первые три имени).
func _find(root: Node, who: String) -> String:
	var n := root.find_child(who, true, false)
	if n == null:
		return ""
	return ShaderKey.collect(n).keys()[0] if not ShaderKey.collect(n).is_empty() else ""


func test_scene_world_shares_shaders() -> void:
	var ev: EcoView = await _world()
	ok(ev.moss_view.moss.patches.size() <= EcoShaders.MOSS_MAX, "пятен мха ≤ MOSS_MAX")
	var keys := ShaderKey.collect(ev)
	var moss := _find(ev, "Мох")
	ok(moss != "", "мох найден")
	eq(_find(ev, "Мох на костях"), moss, "мох костей и мох рифа — один шейдер")
	eq(_find(ev, "Мох колодца"), moss, "мох колодца и мох рифа — один шейдер")
	var stone := _find(ev, "Раковина древних")
	ok(stone != "", "раковина найдена")
	eq(_find(ev, "Кости левиафана"), stone, "кости и раковина — один шейдер")
	eq(_find(ev, "Край отмели"), stone, "край отмели и раковина — один шейдер")
	eq(_find(ev, "Порода"), stone, "порода курильщика и раковина — один шейдер")
	var spot := _find(ev, "Споры")
	ok(spot != "", "споры найдены")
	eq(_find(ev, "Ореолы"), spot, "ореолы гребневиков и споры — один шейдер")
	var rims := 0
	for k in keys:
		if "Кромка" in keys[k]:
			rims += 1
	eq(rims, 1, "кромки двух вуалей — один шейдер")
	var mist := _find(ev, "Купола")
	ok(mist != "", "купола найдены")
	eq(_find(ev.find_child("Вуали", true, false), "Щупальца"), mist, "щупальца вуали и купола — один шейдер")
	for who in ["Чернила", "Пузыри", "Марево", "Трещина во льду", "Столб света"]:
		eq(_find(ev, who), mist, "%s и купола — один шейдер прозрачного" % who)
	var plant := _find(ev, "Листья")
	ok(plant != "", "листья найдены")
	for who in ["Веерники", "Трубный орган"]:
		eq(_find(ev, who), plant, "%s и листья — один шейдер растений" % who)
	eq(ShaderKey.of(ev.kelp_view.stalks.multimesh.mesh.surface_get_material(0)), plant, "ленты и листья — один шейдер растений")
	var rock := ev.vent_view.rock.mesh.surface_get_material(0) as ShaderMaterial
	eq(float(rock.get_shader_parameter("flicker")), 1.0, "жерла курильщика мерцают")
	ok(keys.size() <= ECO_BUDGET, "шейдеров мира %d ≤ %d" % [keys.size(), ECO_BUDGET])
	print("  шейдеров живого мира: %d" % keys.size())
	ev.queue_free()
	await frames(1)


## Живой мир без корабля (#1350): вид мира на видимой сетке дна (как в игре, #1386), шаг у старта 00.
func _world() -> EcoView:
	var ev := EcoView.new()
	ev.ground = Seabed.mesh_height
	tree.root.add_child(ev)
	await frames(1)
	var ship := EcoLink.ShipState.new()
	ship.pos = Helm.Ship.START
	ev.step(0.1, ship)
	return ev
