class_name ToolModels
extends RefCounted
## As espadas e picaretas modeladas em código, em facetas, no estilo dos
## modelos KayKit. Cada peça é uma fila de seções (anéis de pontos) ligadas
## umas às outras (_loft), com a cor pintada em cada face. Há um desenho por
## ToolData.Look: a velha é gasta e enferrujada, a de pedra é lascada e
## amarrada com corda, a de ferro é polida e tem guarda curva.
##
## Todas ficam de pé, com o cabo na origem (onde a mão segura), em metros.

const WOOD := Color("8a5a32")
const LEATHER := Color("5e3823")
const CORD := Color("c9ab76")
const BRASS := Color("d9a441")
const RUST := Color("8a4a2a")
const GEM := Color("c4303a")

## As malhas prontas: os esqueletos e a bancada usam as mesmas.
static var _meshes: Dictionary = {}
static var _metal: StandardMaterial3D
static var _matte: StandardMaterial3D


static func sword(look: ToolData.Look, color: Color) -> Node3D:
	return _model("Sword", "sword%d%s" % [look, color.to_html()], _build_sword.bind(look, color))


static func pickaxe(look: ToolData.Look, color: Color) -> Node3D:
	return _model("Pickaxe", "pickaxe%d%s" % [look, color.to_html()], _build_pickaxe.bind(look, color))


static func _model(node_name: String, key: String, build: Callable) -> Node3D:
	if not _meshes.has(key):
		var metal := SurfaceTool.new()
		var matte := SurfaceTool.new()
		metal.begin(Mesh.PRIMITIVE_TRIANGLES)
		matte.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		build.call(metal, matte, rng)
		metal.set_material(_material(true))
		matte.set_material(_material(false))
		_meshes[key] = matte.commit(metal.commit())
	var root := Node3D.new()
	root.name = node_name
	var piece := MeshInstance3D.new()
	piece.mesh = _meshes[key]
	root.add_child(piece)
	return root


static func _material(shiny: bool) -> StandardMaterial3D:
	if _metal == null:
		_metal = StandardMaterial3D.new()
		_metal.vertex_color_use_as_albedo = true
		_metal.vertex_color_is_srgb = true
		# Pouco metálico: sem reflexos no ambiente, metal demais fica preto.
		_metal.metallic = 0.3
		_metal.roughness = 0.32
		_metal.metallic_specular = 0.8
		_matte = StandardMaterial3D.new()
		_matte.vertex_color_use_as_albedo = true
		_matte.vertex_color_is_srgb = true
		_matte.roughness = 0.85
	return _metal if shiny else _matte


# --- Espadas --------------------------------------------------------------------

static func _build_sword(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator, look: ToolData.Look, color: Color) -> void:
	match look:
		ToolData.Look.STONE:
			_stone_blade(matte, rng, color)
			_grip(matte, rng, -0.07, 0.1, 0.019, WOOD.darkened(0.15), false)
			# A guarda é um galho atravessado, amarrado com corda.
			_loft(matte, rng, [
				_section(Vector3(-0.115, 0.118, 0.0), Vector3.UP, Vector3.BACK, _ring(6, 0.013)),
				_section(Vector3(-0.05, 0.112, 0.0), Vector3.UP, Vector3.BACK, _ring(6, 0.02)),
				_section(Vector3(0.05, 0.114, 0.0), Vector3.UP, Vector3.BACK, _ring(6, 0.021)),
				_section(Vector3(0.12, 0.122, 0.0), Vector3.UP, Vector3.BACK, _ring(6, 0.014)),
			], [WOOD], 0.12)
			for tilt in [-0.035, 0.035]:
				_cord_loop(matte, rng, Vector3(0.0, 0.125, 0.0), Vector3(0.042, tilt, 0.0), Vector3(0.0, 0.0, 0.032))
			for height in [0.158, 0.172, 0.186]:
				_cord_loop(matte, rng, Vector3(0.0, height, 0.0), Vector3(0.041, 0.0, 0.0), Vector3(0.0, 0.0, 0.025))
			_knob(matte, rng, Vector3(0.0, -0.085, 0.0), 0.028, color.darkened(0.15))
		ToolData.Look.IRON:
			_blade(metal, rng, color, 0.76, 0.036, false)
			_guard(metal, rng, color.darkened(0.45), 0.135, 0.045)
			_grip(matte, rng, -0.075, 0.1, 0.018, Color("7a2f2a"), true)
			_knob(metal, rng, Vector3(0.0, -0.1, 0.0), 0.034, BRASS)
			# A pedra vermelha do pomo e a do meio da guarda, dos dois lados.
			for side in [-1.0, 1.0]:
				_knob(metal, rng, Vector3(0.0, -0.1, side * 0.026), 0.015, GEM)
				_knob(metal, rng, Vector3(0.0, 0.122, side * 0.024), 0.014, BRASS)
		_:
			_blade(metal, rng, color, 0.7, 0.031, true)
			_guard(metal, rng, BRASS.darkened(0.2), 0.105, 0.0)
			_grip(matte, rng, -0.065, 0.1, 0.018, LEATHER, true)
			_knob(metal, rng, Vector3(0.0, -0.088, 0.0), 0.03, BRASS.darkened(0.2))


## Lâmina de metal: fio claro dos dois lados, um sulco no meio e a ponta. A
## gasta (`worn`) tem dentes no fio e manchas de ferrugem.
static func _blade(tool: SurfaceTool, rng: RandomNumberGenerator, color: Color, top: float, half_width: float, worn: bool) -> void:
	var base := 0.125
	var steps := 11
	var sections: Array[Dictionary] = []
	for index in range(steps + 1):
		var t := float(index) / float(steps)
		var width := half_width * lerpf(1.0, 0.8, t)
		var left := width
		var right := width
		if worn and index > 1 and index < steps:
			left -= rng.randf_range(0.0, 0.006)
			right -= rng.randf_range(0.0, 0.006)
		# O sulco some antes da ponta.
		var groove := 0.35 if t < 0.72 else 1.0
		sections.append(_section(Vector3(0.0, lerpf(base, top - 0.09, t), 0.0), Vector3.RIGHT, Vector3.BACK, _blade_ring(left, right, 0.011, groove)))
	sections.append(_section(Vector3(0.0, top - 0.035, 0.0), Vector3.RIGHT, Vector3.BACK, _blade_ring(half_width * 0.46, half_width * 0.46, 0.008, 1.0)))
	sections.append(_section(Vector3(0.0, top, 0.0), Vector3.RIGHT, Vector3.BACK, _blade_ring(0.001, 0.001, 0.001, 1.0)))
	var edge := color.lightened(0.45)
	var groove_color := color.darkened(0.28)
	var colors: Array[Color] = [edge, color, groove_color, groove_color, color, edge, edge, color, groove_color, groove_color, color, edge]
	_loft(tool, rng, sections, colors, 0.05, RUST if worn else Color.TRANSPARENT)


## A seção da lâmina: do fio direito, pela frente, ao fio esquerdo e de volta.
static func _blade_ring(left: float, right: float, depth: float, groove: float) -> PackedVector2Array:
	var ring: PackedVector2Array = []
	var half: Array[Vector2] = [Vector2(right, 0.0), Vector2(right * 0.6, depth), Vector2(right * 0.26, depth), Vector2(0.0, depth * groove), Vector2(-left * 0.26, depth), Vector2(-left * 0.6, depth)]
	ring.append_array(half)
	for point: Vector2 in [Vector2(-left, 0.0), Vector2(-left * 0.6, -depth), Vector2(-left * 0.26, -depth), Vector2(0.0, -depth * groove), Vector2(right * 0.26, -depth), Vector2(right * 0.6, -depth)]:
		ring.append(point)
	return ring


## Lâmina de pedra lascada: larga, torta e cheia de facetas.
static func _stone_blade(tool: SurfaceTool, rng: RandomNumberGenerator, color: Color) -> void:
	var widths := [0.034, 0.046, 0.039, 0.05, 0.042, 0.048, 0.037, 0.026, 0.004]
	var sections: Array[Dictionary] = []
	for index in range(widths.size()):
		var width: float = widths[index]
		var depth := minf(width * 0.45, 0.018)
		var ring: PackedVector2Array = []
		for point: Vector2 in [Vector2(width, 0.0), Vector2(width * 0.35, depth), Vector2(-width * 0.4, depth), Vector2(-width, 0.0), Vector2(-width * 0.35, -depth), Vector2(width * 0.4, -depth)]:
			ring.append(point * Vector2(rng.randf_range(0.86, 1.1), rng.randf_range(0.7, 1.15)))
		var height := lerpf(0.12, 0.68, float(index) / float(widths.size() - 1))
		sections.append(_section(Vector3(rng.randf_range(-0.004, 0.004), height, 0.0), Vector3.RIGHT, Vector3.BACK, ring))
	var edge := color.lightened(0.28)
	_loft(tool, rng, sections, [edge, color, edge, edge, color, edge], 0.16)


## A guarda, atravessada; `rise` é quanto as pontas sobem.
static func _guard(tool: SurfaceTool, rng: RandomNumberGenerator, color: Color, reach: float, rise: float) -> void:
	var sections: Array[Dictionary] = []
	for index in range(9):
		var t := float(index) / 4.0 - 1.0
		var end := absf(t)
		# Mais grossa no meio e nas pontas.
		var thick := 0.014 + 0.01 * (1.0 - end) + (0.006 if end > 0.95 else 0.0)
		var depth := 0.017 + 0.012 * (1.0 - end)
		sections.append(_section(Vector3(t * reach, 0.12 + rise * end * end, 0.0), Vector3(-t * rise * 1.5 / reach, 1.0, 0.0).normalized(), Vector3.BACK, _ring(8, thick, depth)))
	_loft(tool, rng, sections, [color], 0.05)


## O cabo, com as voltas da tira de couro (`wrapped`) ou de madeira lisa.
static func _grip(tool: SurfaceTool, rng: RandomNumberGenerator, bottom: float, top: float, radius: float, color: Color, wrapped: bool) -> void:
	var sections: Array[Dictionary] = []
	var steps := 14 if wrapped else 4
	for index in range(steps + 1):
		var t := float(index) / float(steps)
		var size := radius * (1.0 + 0.12 * sin(t * PI))
		if wrapped and index % 2 == 1:
			size *= 1.16
		sections.append(_section(Vector3(0.0, lerpf(bottom, top, t), 0.0), Vector3(1.0, 0.18 if wrapped else 0.0, 0.0), Vector3.BACK, _ring(8, size, size * 0.85)))
	_loft(tool, rng, sections, [color], 0.14)


# --- Picaretas ------------------------------------------------------------------

static func _build_pickaxe(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator, look: ToolData.Look, color: Color) -> void:
	_pickaxe_handle(matte, rng)
	if look == ToolData.Look.STONE:
		_pickaxe_head(matte, rng, color, 0.036, 0.034, true)
		# A cabeça de pedra vai amarrada em X, com umas voltas embaixo.
		for lean in [-1.0, 1.0]:
			_cord_loop(matte, rng, Vector3(0.0, 0.565, 0.0), Vector3(lean * 0.036, 0.05, 0.0), Vector3(0.0, 0.0, 0.043))
			_cord_loop(matte, rng, Vector3(lean * 0.01, 0.565, 0.0), Vector3(lean * 0.04, 0.046, 0.0), Vector3(0.0, 0.0, 0.043))
		for height in [0.488, 0.502, 0.516]:
			_cord_loop(matte, rng, Vector3(0.0, height, 0.0), Vector3(0.028, 0.0, 0.0), Vector3(0.0, 0.0, 0.026))
		return
	_pickaxe_head(metal, rng, color, 0.026, 0.024, false)
	# O olho por onde o cabo passa, com um aro embaixo e um rebite de cada lado.
	var dark := color.darkened(0.42)
	_loft(metal, rng, [
		_section(Vector3(0.0, 0.515, 0.0), Vector3.RIGHT, Vector3.BACK, _ring(8, 0.032, 0.031)),
		_section(Vector3(0.0, 0.53, 0.0), Vector3.RIGHT, Vector3.BACK, _ring(8, 0.046, 0.039)),
		_section(Vector3(0.0, 0.6, 0.0), Vector3.RIGHT, Vector3.BACK, _ring(8, 0.046, 0.039)),
		_section(Vector3(0.0, 0.612, 0.0), Vector3.RIGHT, Vector3.BACK, _ring(8, 0.034, 0.031)),
	], [dark], 0.05)
	for side in [-1.0, 1.0]:
		_knob(metal, rng, Vector3(0.0, 0.565, side * 0.038), 0.013, BRASS)


## O cabo: madeira de oito lados que afina no meio e alarga embaixo, com a
## empunhadura de couro.
static func _pickaxe_handle(tool: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var sections: Array[Dictionary] = []
	for stop: Vector2 in [Vector2(-0.1, 0.02), Vector2(-0.085, 0.028), Vector2(-0.05, 0.022), Vector2(0.1, 0.02), Vector2(0.3, 0.019), Vector2(0.48, 0.022), Vector2(0.63, 0.025), Vector2(0.64, 0.02)]:
		sections.append(_section(Vector3(0.008 * sin(stop.x * 6.0), stop.x, 0.0), Vector3.RIGHT, Vector3.BACK, _ring(8, stop.y, stop.y * 0.9)))
	_loft(tool, rng, sections, [WOOD, WOOD.darkened(0.12)], 0.12)
	_grip(tool, rng, -0.045, 0.12, 0.0235, LEATHER, true)


## A cabeça em arco: um bico de um lado e uma lâmina chata do outro. A de pedra
## (`rough`) é torta e lascada, com dois bicos.
static func _pickaxe_head(tool: SurfaceTool, rng: RandomNumberGenerator, color: Color, thick: float, depth: float, rough: bool) -> void:
	var sections: Array[Dictionary] = []
	var tints: Array[Color] = []
	var steps := 12
	var reach := 0.27 if rough else 0.31
	for index in range(steps + 1):
		var t := float(index) / float(steps) * 2.0 - 1.0
		var end := absf(t)
		var tall := lerpf(thick, 0.004, pow(end, 1.6))
		var wide := lerpf(depth, 0.004, pow(end, 1.8))
		if t < 0.0 and not rough:
			# O lado chato: fino na altura e largo de lado a lado.
			wide = lerpf(depth, 0.036, end)
		var spot := Vector3(t * reach, 0.585 - 0.105 * end * end, 0.0)
		var up := Vector3(t * 0.21 / reach, 1.0, 0.0).normalized()
		var ring := _ring(6 if rough else 8, tall, wide)
		if rough and index > 0 and index < steps:
			for point in range(ring.size()):
				ring[point] *= rng.randf_range(0.8, 1.18)
		sections.append(_section(spot, up, Vector3.BACK, ring))
		# As pontas, afiadas, são mais claras.
		tints.append(color.lightened(0.4) if end > 0.8 else color)
	_loft(tool, rng, sections, [color], 0.16 if rough else 0.06, Color.TRANSPARENT, tints)


# --- Formas ---------------------------------------------------------------------

static func _section(center: Vector3, across: Vector3, side: Vector3, ring: PackedVector2Array) -> Dictionary:
	var points: PackedVector3Array = []
	for point in ring:
		points.append(center + across * point.x + side * point.y)
	return {"center": center, "points": points}


static func _ring(sides: int, across: float, side := -1.0) -> PackedVector2Array:
	var depth := side if side >= 0.0 else across
	var ring: PackedVector2Array = []
	for index in range(sides):
		var angle := TAU * (float(index) + 0.5) / float(sides)
		ring.append(Vector2(cos(angle) * across, sin(angle) * depth))
	return ring


## Liga as seções numa peça fechada. `colors` são as cores em volta do anel (se
## repetem), `vary` quanto cada face clareia ou escurece ao acaso, `stain` uma
## mancha em algumas faces e `tints` a cor por seção no lugar de `colors`.
static func _loft(tool: SurfaceTool, rng: RandomNumberGenerator, sections: Array[Dictionary], colors: Array[Color], vary: float, stain := Color.TRANSPARENT, tints: Array[Color] = []) -> void:
	for index in range(sections.size() - 1):
		var a: PackedVector3Array = sections[index]["points"]
		var b: PackedVector3Array = sections[index + 1]["points"]
		var inside: Vector3 = ((sections[index]["center"] as Vector3) + (sections[index + 1]["center"] as Vector3)) * 0.5
		for point in range(a.size()):
			var next := (point + 1) % a.size()
			var color := colors[point % colors.size()]
			if not tints.is_empty():
				color = tints[index].lerp(tints[index + 1], 0.5)
			color = _vary(rng, color, vary)
			for corners: Array in [[a[point], a[next], b[next]], [a[point], b[next], b[point]]]:
				# A mancha pega meia face, para não virar um xadrez.
				var stained := stain.a > 0.0 and rng.randf() < 0.11
				var paint := color.lerp(stain, rng.randf_range(0.25, 0.6)) if stained else color
				_face(tool, corners[0], corners[1], corners[2], inside, paint)
	# As duas tampas.
	for end: Array in [[0, 1], [sections.size() - 1, sections.size() - 2]]:
		var points: PackedVector3Array = sections[end[0]]["points"]
		var center: Vector3 = sections[end[0]]["center"]
		var color := _vary(rng, colors[0] if tints.is_empty() else tints[end[0]], vary)
		for point in range(points.size()):
			_face(tool, center, points[point], points[(point + 1) % points.size()], sections[end[1]]["center"], color)


static func _vary(rng: RandomNumberGenerator, color: Color, amount: float) -> Color:
	var shade := rng.randf_range(-amount, amount)
	return color.lightened(shade) if shade > 0.0 else color.darkened(-shade)


## Um triângulo virado para longe de `inside`.
static func _face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-16:
		return
	normal = normal.normalized()
	var points := [a, c, b]
	if normal.dot((a + b + c) / 3.0 - inside) < 0.0:
		normal = -normal
		points = [a, b, c]
	for point: Vector3 in points:
		tool.set_normal(normal)
		tool.set_color(color)
		tool.add_vertex(point)


## Uma bolinha facetada: pomo, rebite, pedra.
static func _knob(tool: SurfaceTool, rng: RandomNumberGenerator, center: Vector3, radius: float, color: Color) -> void:
	var sections: Array[Dictionary] = []
	for angle: float in [-80.0, -40.0, 0.0, 40.0, 80.0]:
		var turn := deg_to_rad(angle)
		sections.append(_section(center + Vector3.UP * sin(turn) * radius, Vector3.RIGHT, Vector3.BACK, _ring(8, cos(turn) * radius)))
	_loft(tool, rng, sections, [color], 0.08)


## Uma volta de corda em elipse, com os semieixos `across` e `side`.
static func _cord_loop(tool: SurfaceTool, rng: RandomNumberGenerator, center: Vector3, across: Vector3, side: Vector3) -> void:
	var up := across.cross(side).normalized()
	var sections: Array[Dictionary] = []
	for index in range(13):
		var angle := TAU * float(index) / 12.0
		var out := across * cos(angle) + side * sin(angle)
		sections.append(_section(center + out, out.normalized(), up, _ring(5, 0.0065)))
	_loft(tool, rng, sections, [CORD], 0.16)
