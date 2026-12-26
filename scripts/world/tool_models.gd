class_name ToolModels
extends RefCounted
## As espadas e picaretas modeladas em código, em facetas, no estilo dos
## modelos KayKit. As formas vêm de LowPoly. Há um desenho por
## ToolData.Look: a velha é gasta e enferrujada, a de pedra é lascada e
## amarrada com corda, a de bronze é larga e curta, a de ferro é polida e tem
## guarda curva, e a de prata é comprida, fina e tem pedras azuis.
##
## Todas ficam de pé, com o cabo na origem (onde a mão segura), em metros.

const WOOD := Color("8a5a32")
const LEATHER := Color("5e3823")
const CORD := Color("c9ab76")
const BRASS := Color("d9a441")
const RUST := Color("8a4a2a")
const GEM := Color("c4303a")
const BLUE_GEM := Color("3a6ae0")


static func sword(look: ToolData.Look, color: Color) -> Node3D:
	return LowPoly.model("Sword", "sword%d%s" % [look, color.to_html()], _build_sword.bind(look, color))


static func pickaxe(look: ToolData.Look, color: Color) -> Node3D:
	return LowPoly.model("Pickaxe", "pickaxe%d%s" % [look, color.to_html()], _build_pickaxe.bind(look, color))


## O bastão: um porrete de madeira nodosa, ou com anéis e cravos de ferro.
static func club(look: ToolData.Look, color: Color) -> Node3D:
	return LowPoly.model("Club", "club%d%s" % [look, color.to_html()], _build_club.bind(look, color))


## O cajado de uma magia (Magic.SPELLS), com o que brilha na ponta.
static func staff(spell: String, color: Color) -> Node3D:
	var root := LowPoly.model("Staff", "staff_" + spell, _build_staff.bind(spell, color))
	var gem := Node3D.new()
	gem.name = "Gem"
	gem.position = STAFF_TIP
	root.add_child(gem)
	match spell:
		"fogo":
			gem.add_child(SpellFx.orb(0.05, Color(1.0, 0.7, 0.16), Color(1.0, 0.3, 0.03), 1.1, 0.3))
			SpellFx.flames(gem, Vector3.ZERO, 0.02, 0.09, 12).local_coords = true
		"gelo":
			SpellFx.particles(gem, {"amount": 10, "life": 1.0, "size": 0.05, "look": SpellFx.Look.SPARK, "radius": 0.06, "speed": [0.02, 0.12], "colors": SpellFx.ICE, "gravity": Vector3(0.0, -0.1, 0.0)})
		"trovao":
			gem.add_child(SpellFx.orb(0.042, Color(0.95, 0.9, 0.6), Color(0.15, 0.22, 1.0), 1.0, 0.25))
			SpellFx.particles(gem, {"amount": 8, "life": 0.22, "size": 0.1, "look": SpellFx.Look.SPARK, "radius": 0.06, "speed": [0.0, 0.1], "colors": [Color(1.3, 1.25, 0.9), Color(0.5, 0.6, 1.6, 0.0)]})
		_:
			SpellFx.particles(gem, {"amount": 9, "life": 1.3, "size": 0.05, "look": SpellFx.Look.SPARK, "radius": 0.08, "speed": [0.02, 0.1], "colors": SpellFx.MOON})
	SpellFx.light(gem, Magic.color_of(spell), 0.5, 1.6, 0.0)
	return root


## Onde a magia brilha e de onde ela sai.
const STAFF_TIP := Vector3(0.0, 0.7, 0.0)


# --- Bastão e cajados -------------------------------------------------------------

static func _build_club(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator, look: ToolData.Look, color: Color) -> void:
	var wood := WOOD if look != ToolData.Look.IRON else Color("5a4034")
	var sections: Array[Dictionary] = []
	for stop: Vector2 in [Vector2(-0.12, 0.018), Vector2(-0.1, 0.03), Vector2(-0.07, 0.022), Vector2(0.12, 0.022), Vector2(0.3, 0.034), Vector2(0.46, 0.054), Vector2(0.58, 0.064), Vector2(0.66, 0.056), Vector2(0.69, 0.03)]:
		var ring := LowPoly.ring(8, stop.y)
		if stop.x > 0.2:
			for point in range(ring.size()):
				ring[point] *= rng.randf_range(0.9, 1.1)
		sections.append(LowPoly.section(Vector3(0.012 * sin(stop.x * 7.0), stop.x, 0.0), Vector3.RIGHT, Vector3.BACK, ring))
	LowPoly.loft(matte, rng, sections, [wood, wood.darkened(0.12), wood], 0.13)
	_grip(matte, rng, -0.065, 0.13, 0.025, LEATHER, true)
	if look != ToolData.Look.IRON:
		# Nós da madeira e uma volta de corda.
		for spot: Vector3 in [Vector3(0.05, 0.42, 0.02), Vector3(-0.055, 0.54, 0.02), Vector3(0.02, 0.6, 0.058), Vector3(-0.01, 0.48, -0.052)]:
			LowPoly.knob(matte, rng, spot, 0.02, wood.darkened(0.22))
		for height: float in [0.2, 0.214, 0.228]:
			_cord_loop(matte, rng, Vector3(0.012, height, 0.0), Vector3(0.031, 0.0, 0.0), Vector3(0.0, 0.0, 0.031))
		return
	for height: float in [0.4, 0.62]:
		var wide := 0.053 if height < 0.5 else 0.067
		LowPoly.loft(metal, rng, [
			LowPoly.section(Vector3(0.004, height - 0.022, 0.0), Vector3.RIGHT, Vector3.BACK, LowPoly.ring(8, wide)),
			LowPoly.section(Vector3(0.004, height, 0.0), Vector3.RIGHT, Vector3.BACK, LowPoly.ring(8, wide + 0.006)),
			LowPoly.section(Vector3(0.004, height + 0.022, 0.0), Vector3.RIGHT, Vector3.BACK, LowPoly.ring(8, wide)),
		], [color], 0.06)
	for row in range(2):
		for index in range(6):
			var turn := TAU * (float(index) + 0.5 * float(row)) / 6.0
			var out := Vector3(cos(turn), 0.0, sin(turn))
			var foot := Vector3(0.0, 0.47 + 0.075 * float(row), 0.0) + out * 0.05
			LowPoly.tube(metal, rng, [foot, foot + out * 0.055], [0.015, 0.001], color.lightened(0.3))


static func _build_staff(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator, spell: String, color: Color) -> void:
	var wood: Color = {"fogo": Color("6b3f26"), "gelo": Color("8f8a8a"), "trovao": Color("453b44"), "lua": Color("d9d6de")}.get(spell, WOOD)
	var bend := 0.0 if spell == "lua" else 0.014
	var points: Array[Vector3] = []
	var radii: Array[float] = []
	for index in range(9):
		var t := float(index) / 8.0
		points.append(Vector3(sin(t * 9.0) * bend, lerpf(-0.42, 0.58, t), cos(t * 7.0) * bend * 0.6))
		radii.append(lerpf(0.017, 0.022, t))
	LowPoly.tube(matte, rng, points, radii, wood, 0.12)
	_grip(matte, rng, -0.02, 0.16, 0.024, LEATHER if spell != "lua" else Color("2a3560"), true)
	var top := STAFF_TIP
	match spell:
		"fogo":
			# Raízes que se fecham em volta da brasa.
			for index in range(4):
				var out := Vector3(cos(TAU * index / 4.0 + 0.4), 0.0, sin(TAU * index / 4.0 + 0.4))
				LowPoly.tube(matte, rng, [Vector3(0, 0.55, 0), Vector3(0, 0.6, 0) + out * 0.055, Vector3(0, 0.69, 0) + out * 0.08, Vector3(0, 0.78, 0) + out * 0.04, Vector3(0, 0.81, 0) + out * 0.055], [0.018, 0.016, 0.013, 0.008, 0.002], wood, 0.12)
		"gelo":
			LowPoly.tube(metal, rng, [Vector3(0, 0.54, 0), Vector3(0, 0.58, 0), Vector3(0, 0.6, 0)], [0.03, 0.036, 0.028], Color("b9c4cc"))
			for spike: Array in [[Vector3(0, 0.87, 0), 0.042], [Vector3(0.1, 0.76, 0.02), 0.026], [Vector3(-0.09, 0.78, 0.03), 0.026], [Vector3(0.02, 0.74, -0.09), 0.024], [Vector3(-0.03, 0.72, 0.09), 0.022]]:
				var tip: Vector3 = spike[0]
				var foot := Vector3(0, 0.58, 0)
				LowPoly.tube(metal, rng, [foot, foot.lerp(tip, 0.55), tip], [float(spike[1]) * 0.6, float(spike[1]), 0.002], color.lightened(0.35), 0.16)
		"trovao":
			# Uma forquilha de ferro com a faísca presa no meio.
			for side: float in [-1.0, 1.0]:
				LowPoly.tube(metal, rng, [Vector3(0, 0.55, 0), Vector3(side * 0.07, 0.61, 0), Vector3(side * 0.095, 0.71, 0), Vector3(side * 0.055, 0.8, 0), Vector3(side * 0.075, 0.86, 0)], [0.018, 0.017, 0.014, 0.01, 0.001], Color("8d98a6"))
			LowPoly.tube(metal, rng, [Vector3(0, 0.52, 0), Vector3(0, 0.57, 0)], [0.031, 0.031], BRASS)
		_:
			# Uma lua crescente de prata com a pedra no meio.
			var moon: Array[Vector3] = []
			var thick: Array[float] = []
			for index in range(13):
				var t := float(index) / 12.0
				var turn := lerpf(-2.3, 2.3, t) - PI * 0.5
				moon.append(top + Vector3(cos(turn) * 0.115, sin(turn) * 0.115, 0.0))
				thick.append(0.004 + 0.024 * sin(t * PI))
			LowPoly.tube(metal, rng, moon, thick, Color("dfe8ff"))
			LowPoly.knob(metal, rng, top, 0.036, color)
			LowPoly.tube(metal, rng, [Vector3(0, 0.53, 0), Vector3(0, 0.565, 0)], [0.03, 0.034], Color("dfe8ff"))


# --- Espadas --------------------------------------------------------------------

static func _build_sword(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator, look: ToolData.Look, color: Color) -> void:
	match look:
		ToolData.Look.STONE:
			_stone_blade(matte, rng, color)
			_grip(matte, rng, -0.07, 0.1, 0.019, WOOD.darkened(0.15), false)
			# A guarda é um galho atravessado, amarrado com corda.
			LowPoly.loft(matte, rng, [
				LowPoly.section(Vector3(-0.115, 0.118, 0.0), Vector3.UP, Vector3.BACK, LowPoly.ring(6, 0.013)),
				LowPoly.section(Vector3(-0.05, 0.112, 0.0), Vector3.UP, Vector3.BACK, LowPoly.ring(6, 0.02)),
				LowPoly.section(Vector3(0.05, 0.114, 0.0), Vector3.UP, Vector3.BACK, LowPoly.ring(6, 0.021)),
				LowPoly.section(Vector3(0.12, 0.122, 0.0), Vector3.UP, Vector3.BACK, LowPoly.ring(6, 0.014)),
			], [WOOD], 0.12)
			for tilt in [-0.035, 0.035]:
				_cord_loop(matte, rng, Vector3(0.0, 0.125, 0.0), Vector3(0.042, tilt, 0.0), Vector3(0.0, 0.0, 0.032))
			for height in [0.158, 0.172, 0.186]:
				_cord_loop(matte, rng, Vector3(0.0, height, 0.0), Vector3(0.041, 0.0, 0.0), Vector3(0.0, 0.0, 0.025))
			LowPoly.knob(matte, rng, Vector3(0.0, -0.085, 0.0), 0.028, color.darkened(0.15))
		ToolData.Look.BRONZE:
			_blade(metal, rng, color, 0.66, 0.045, false)
			_guard(metal, rng, color.darkened(0.3), 0.095, -0.02)
			_grip(matte, rng, -0.07, 0.1, 0.02, LEATHER, true)
			LowPoly.knob(metal, rng, Vector3(0.0, -0.092, 0.0), 0.036, color.darkened(0.2))
		ToolData.Look.SILVER:
			_blade(metal, rng, color, 0.84, 0.032, false)
			_guard(metal, rng, color.darkened(0.2), 0.15, 0.06)
			_grip(matte, rng, -0.085, 0.1, 0.018, Color("2a3560"), true)
			LowPoly.knob(metal, rng, Vector3(0.0, -0.108, 0.0), 0.032, color)
			for side in [-1.0, 1.0]:
				LowPoly.knob(metal, rng, Vector3(0.0, -0.108, side * 0.025), 0.015, BLUE_GEM)
				LowPoly.knob(metal, rng, Vector3(0.0, 0.122, side * 0.024), 0.017, BLUE_GEM)
		ToolData.Look.IRON:
			_blade(metal, rng, color, 0.76, 0.036, false)
			_guard(metal, rng, color.darkened(0.45), 0.135, 0.045)
			_grip(matte, rng, -0.075, 0.1, 0.018, Color("7a2f2a"), true)
			LowPoly.knob(metal, rng, Vector3(0.0, -0.1, 0.0), 0.034, BRASS)
			# A pedra vermelha do pomo e a do meio da guarda, dos dois lados.
			for side in [-1.0, 1.0]:
				LowPoly.knob(metal, rng, Vector3(0.0, -0.1, side * 0.026), 0.015, GEM)
				LowPoly.knob(metal, rng, Vector3(0.0, 0.122, side * 0.024), 0.014, BRASS)
		_:
			_blade(metal, rng, color, 0.7, 0.031, true)
			_guard(metal, rng, BRASS.darkened(0.2), 0.105, 0.0)
			_grip(matte, rng, -0.065, 0.1, 0.018, LEATHER, true)
			LowPoly.knob(metal, rng, Vector3(0.0, -0.088, 0.0), 0.03, BRASS.darkened(0.2))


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
		sections.append(LowPoly.section(Vector3(0.0, lerpf(base, top - 0.09, t), 0.0), Vector3.RIGHT, Vector3.BACK, _blade_ring(left, right, 0.011, groove)))
	sections.append(LowPoly.section(Vector3(0.0, top - 0.035, 0.0), Vector3.RIGHT, Vector3.BACK, _blade_ring(half_width * 0.46, half_width * 0.46, 0.008, 1.0)))
	sections.append(LowPoly.section(Vector3(0.0, top, 0.0), Vector3.RIGHT, Vector3.BACK, _blade_ring(0.001, 0.001, 0.001, 1.0)))
	var edge := color.lightened(0.45)
	var groove_color := color.darkened(0.28)
	var colors: Array[Color] = [edge, color, groove_color, groove_color, color, edge, edge, color, groove_color, groove_color, color, edge]
	LowPoly.loft(tool, rng, sections, colors, 0.05, RUST if worn else Color.TRANSPARENT)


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
		sections.append(LowPoly.section(Vector3(rng.randf_range(-0.004, 0.004), height, 0.0), Vector3.RIGHT, Vector3.BACK, ring))
	var edge := color.lightened(0.28)
	LowPoly.loft(tool, rng, sections, [edge, color, edge, edge, color, edge], 0.16)


## A guarda, atravessada; `rise` é quanto as pontas sobem.
static func _guard(tool: SurfaceTool, rng: RandomNumberGenerator, color: Color, reach: float, rise: float) -> void:
	var sections: Array[Dictionary] = []
	for index in range(9):
		var t := float(index) / 4.0 - 1.0
		var end := absf(t)
		# Mais grossa no meio e nas pontas.
		var thick := 0.014 + 0.01 * (1.0 - end) + (0.006 if end > 0.95 else 0.0)
		var depth := 0.017 + 0.012 * (1.0 - end)
		sections.append(LowPoly.section(Vector3(t * reach, 0.12 + rise * end * end, 0.0), Vector3(-t * rise * 1.5 / reach, 1.0, 0.0).normalized(), Vector3.BACK, LowPoly.ring(8, thick, depth)))
	LowPoly.loft(tool, rng, sections, [color], 0.05)


## O cabo, com as voltas da tira de couro (`wrapped`) ou de madeira lisa.
static func _grip(tool: SurfaceTool, rng: RandomNumberGenerator, bottom: float, top: float, radius: float, color: Color, wrapped: bool) -> void:
	var sections: Array[Dictionary] = []
	var steps := 14 if wrapped else 4
	for index in range(steps + 1):
		var t := float(index) / float(steps)
		var size := radius * (1.0 + 0.12 * sin(t * PI))
		if wrapped and index % 2 == 1:
			size *= 1.16
		sections.append(LowPoly.section(Vector3(0.0, lerpf(bottom, top, t), 0.0), Vector3(1.0, 0.18 if wrapped else 0.0, 0.0), Vector3.BACK, LowPoly.ring(8, size, size * 0.85)))
	LowPoly.loft(tool, rng, sections, [color], 0.14)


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
	LowPoly.loft(metal, rng, [
		LowPoly.section(Vector3(0.0, 0.515, 0.0), Vector3.RIGHT, Vector3.BACK, LowPoly.ring(8, 0.032, 0.031)),
		LowPoly.section(Vector3(0.0, 0.53, 0.0), Vector3.RIGHT, Vector3.BACK, LowPoly.ring(8, 0.046, 0.039)),
		LowPoly.section(Vector3(0.0, 0.6, 0.0), Vector3.RIGHT, Vector3.BACK, LowPoly.ring(8, 0.046, 0.039)),
		LowPoly.section(Vector3(0.0, 0.612, 0.0), Vector3.RIGHT, Vector3.BACK, LowPoly.ring(8, 0.034, 0.031)),
	], [dark], 0.05)
	for side in [-1.0, 1.0]:
		LowPoly.knob(metal, rng, Vector3(0.0, 0.565, side * 0.038), 0.013, BLUE_GEM if look == ToolData.Look.SILVER else BRASS)


## O cabo: madeira de oito lados que afina no meio e alarga embaixo, com a
## empunhadura de couro.
static func _pickaxe_handle(tool: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var sections: Array[Dictionary] = []
	for stop: Vector2 in [Vector2(-0.1, 0.02), Vector2(-0.085, 0.028), Vector2(-0.05, 0.022), Vector2(0.1, 0.02), Vector2(0.3, 0.019), Vector2(0.48, 0.022), Vector2(0.63, 0.025), Vector2(0.64, 0.02)]:
		sections.append(LowPoly.section(Vector3(0.008 * sin(stop.x * 6.0), stop.x, 0.0), Vector3.RIGHT, Vector3.BACK, LowPoly.ring(8, stop.y, stop.y * 0.9)))
	LowPoly.loft(tool, rng, sections, [WOOD, WOOD.darkened(0.12)], 0.12)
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
		var ring := LowPoly.ring(6 if rough else 8, tall, wide)
		if rough and index > 0 and index < steps:
			for point in range(ring.size()):
				ring[point] *= rng.randf_range(0.8, 1.18)
		sections.append(LowPoly.section(spot, up, Vector3.BACK, ring))
		# As pontas, afiadas, são mais claras.
		tints.append(color.lightened(0.4) if end > 0.8 else color)
	LowPoly.loft(tool, rng, sections, [color], 0.16 if rough else 0.06, Color.TRANSPARENT, tints)


## Uma volta de corda em elipse, com os semieixos `across` e `side`.
static func _cord_loop(tool: SurfaceTool, rng: RandomNumberGenerator, center: Vector3, across: Vector3, side: Vector3) -> void:
	var up := across.cross(side).normalized()
	var sections: Array[Dictionary] = []
	for index in range(13):
		var angle := TAU * float(index) / 12.0
		var out := across * cos(angle) + side * sin(angle)
		sections.append(LowPoly.section(center + out, out.normalized(), up, LowPoly.ring(5, 0.0065)))
	LowPoly.loft(tool, rng, sections, [CORD], 0.16)
