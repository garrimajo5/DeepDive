extends TestCase
## Модель стеклоуста MOD-025 (EcoEelModel, встройка #2107): разбор GLB — две поверхности, бюджет, габариты,
## пасть в +Z; деформация deform — та же формула, что в шейдере EelView (цепь хребта, присоска, вдох).


## Прямая цепь хребта: пасть в +MOUTH_Z, дальше звенья мира через spacing по −z (как у стоящего прямо угря).
static func _straight(spacing := 0.42) -> PackedVector3Array:
	var c := PackedVector3Array()
	c.resize(EcoEelModel.CHAIN)
	c[0] = Vector3(0, 0, EcoEelModel.MOUTH_Z)
	for k in range(1, EcoEelModel.CHAIN):
		c[k] = Vector3(0, 0, -spacing * k)
	return c


func test_model_budget_and_axes() -> void:
	eq(EcoEelModel.tris_n, 5754, "треугольников по разбору GLB")
	ok(EcoEelModel.tris_n <= 6000, "в бюджете заказа MOD-025")
	eq((EcoEelModel.tris[EcoEelModel.OPAQUE] as PackedInt32Array).size() / 3, 2124, "ткани и глаза")
	eq((EcoEelModel.tris[EcoEelModel.SHELL] as PackedInt32Array).size() / 3, 3630, "оболочка с плавниками")
	ok(EcoEelModel.skin != null and EcoEelModel.glow != null and EcoEelModel.membrane != null, "три карты на месте")
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for s in 2:
		for v: Vector3 in EcoEelModel.verts[s]:
			lo = lo.min(v)
			hi = hi.max(v)
	near(hi.z, 0.0, 1e-4, "кромка присоски в z = 0 (pivot)")
	near(lo.z, -EcoEelModel.LEN, 1e-3, "хвост до −5 м")
	ok(hi.x < 0.36 and hi.y < 0.36 and lo.x > -0.36 and lo.y > -0.36, "тело в 0,71 м поперёк")
	for eye in EcoEelModel.EYES:
		ok(eye.z < -0.2 and eye.z > -0.5 and eye.y > 0.0, "глаз сверху на голове: %s" % eye)


## Прямая цепь: боковые смещения вершин сохраняются, ось тела ложится на цепь с растяжкой.
func test_deform_straight_chain() -> void:
	var c := _straight()
	var rim := EcoEelModel.deform(Vector3(0.1, 0.05, 0.0), c, Vector2.ONE, 0.0)
	near(rim.distance_to(c[0] + Vector3(0.1, 0.05, 0.0)), 0.0, 1e-4, "кромка присоски — на пасти, бока на месте")
	var tail := EcoEelModel.deform(Vector3(0.03, 0.0, -EcoEelModel.LEN), c, Vector2.ONE, 0.0)
	near(tail.distance_to(c[EcoEelModel.CHAIN - 1] + Vector3(0.03, 0.0, 0.0)), 0.0, 1e-4,
		"кончик хвоста — на последнем звене")
	var mid := EcoEelModel.deform(Vector3(0.2, -0.1, -2.5), c, Vector2.ONE, 0.0)
	near(mid.x, 0.2, 1e-4, "середина: бок сохранился")
	near(mid.y, -0.1, 1e-4, "высота сохранилась")
	var need := 2.5 * EcoEelModel.chain_len(c) / EcoEelModel.LEN
	near(mid.z, EcoEelModel.MOUTH_Z - need, 1e-3, "ось легла на цепь с растяжкой %.3f" % (need / 2.5))


## Изогнутая цепь: тело следует за изгибом, не остаётся прямым.
func test_deform_bent_chain() -> void:
	var c := _straight()
	for k in range(5, EcoEelModel.CHAIN):
		c[k].x += (k - 4) * 0.3   # хвост уходит вбок
	var tail := EcoEelModel.deform(Vector3(0.0, 0.0, -4.8), c, Vector2.ONE, 0.0)
	ok(tail.x > 1.0, "хвост пошёл за изгибом: x = %.2f" % tail.x)
	var head := EcoEelModel.deform(Vector3(0.1, 0.0, -0.4), c, Vector2.ONE, 0.0)
	near(head.x, 0.1, 0.05, "голова у пасти на месте")


## Присоска на стекле (suck_scale): чаша шире и тоньше, тело ниже чаши не меняется.
func test_deform_sucker_flattens() -> void:
	var c := _straight()
	var bowl := EcoEelModel.deform(Vector3(0.3, 0.3, -0.1), c, Vector2(1.35, 0.5), 0.0)
	near(bowl.x, 0.3 * 1.35, 1e-4, "чаша шире")
	var bowl0 := EcoEelModel.deform(Vector3(0.3, 0.3, -0.1), c, Vector2.ONE, 0.0)
	ok(bowl.z > bowl0.z, "чаша тоньше: край ближе к пасти (%.3f < %.3f)" % [bowl0.z, bowl.z])
	var body := EcoEelModel.deform(Vector3(0.3, 0.3, -2.0), c, Vector2(1.35, 0.5), 0.0)
	var body0 := EcoEelModel.deform(Vector3(0.3, 0.3, -2.0), c, Vector2.ONE, 0.0)
	near(body.distance_to(body0), 0.0, 1e-4, "тело ниже чаши не меняется")


## Вдох головы (breath): голова шире и выше, длина та же, хвост не дышит.
func test_deform_breath() -> void:
	var c := _straight()
	var head := EcoEelModel.deform(Vector3(0.2, 0.1, -0.31), c, Vector2.ONE, 1.0)
	var bw := EcoEelModel.breath_k_at(0.31)
	near(head.x, 0.2 * (1.0 + EcoEelModel.BREATH_W * bw), 1e-4, "голова шире на вдохе")
	near(head.y, 0.1 * (1.0 + EcoEelModel.BREATH_H * bw), 1e-4, "и выше")
	near(head.z, EcoEelModel.deform(Vector3(0.2, 0.1, -0.31), c, Vector2.ONE, 0.0).z, 1e-4, "длина та же")
	var tail := EcoEelModel.deform(Vector3(0.1, 0.1, -4.5), c, Vector2.ONE, 1.0)
	near(tail.distance_to(EcoEelModel.deform(Vector3(0.1, 0.1, -4.5), c, Vector2.ONE, 0.0)), 0.0, 1e-4,
		"хвост не дышит")


## Цепь логова редкая (SEG_HIDE 0,45): модель тянется на неё — кончик хвоста всё равно на последнем звене.
func test_deform_stretches_to_chain() -> void:
	var c := _straight(0.45)
	var tail := EcoEelModel.deform(Vector3(0.0, 0.0, -EcoEelModel.LEN), c, Vector2.ONE, 0.0)
	near(tail.distance_to(c[EcoEelModel.CHAIN - 1]), 0.0, 1e-4, "хвост на месте и на редкой цепи")
	near(EcoEelModel.chain_len(c), EcoEelModel.MOUTH_Z + 0.45 + 12.0 * 0.45, 1e-4, "длина цепи по звеньям")


## Числа поверхностей: ткани — «студень», оболочка — «стекло» EcoSurface (узел «Тело N» один с двумя
## поверхностями, EcoSurface.apply по имени узла их не различает — числа ставит EelView; таблица держит
## только камни логов). Шейдер один на обе (#279), свечение — через общий приём eco_bio (Б1).
func test_body_surface_kinds() -> void:
	var op := EelView._opaque_material()
	near(EcoSurface.read(op).distance_to(EcoSurface.KINDS["студень"]), 0.0, 1e-6, "ткани — студень")
	var sh := EelView._shell_material()
	near(EcoSurface.read(sh).distance_to(EcoSurface.KINDS["стекло"]), 0.0, 1e-6, "оболочка — стекло")
	eq(op.shader, sh.shader, "шейдер один на обе поверхности")
	ok(EcoGlow.has_uniform(op), "свечение через eco_bio")
