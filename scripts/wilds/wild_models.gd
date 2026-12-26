class_name WildModels
extends RefCounted
## Os modelos do lado de fora feitos em código, em facetas (LowPoly), no estilo
## das ferramentas: o machado, a vara de pesca e a flecha, o veado, o coelho, os
## peixes, a colmeia e o tronco cortado. Em metros; as ferramentas ficam de pé,
## com o cabo na origem, e os bichos de pé no chão, olhando para +z.

const WOOD := Color("8a5a32")
const LEATHER := Color("5e3823")
const CORD := Color("c9ab76")
const DEER_COAT := Color("a8713f")
const DEER_BELLY := Color("e6d2b0")
const ANTLER := Color("d9c6a0")
const RABBIT_COAT := Color("a98a6a")
## As cores de cada peixe: o lombo e a barriga.
const FISH_COLORS := {
	"lambari": [Color("8fa3ad"), Color("e9eef0")], "truta": [Color("7a8a58"), Color("e8c8a0")],
	"bagre": [Color("5e5a58"), Color("a8a098")], "tucunare": [Color("8a9a38"), Color("e8b03a")],
	"dourado": [Color("d98a1c"), Color("ffe08a")],
}
const FISH_LENGTHS := {"lambari": 0.2, "truta": 0.42, "bagre": 0.5, "tucunare": 0.5, "dourado": 0.65}


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


# --- Ferramentas ------------------------------------------------------------------

static func axe(look: ToolData.Look, color: Color) -> Node3D:
	return LowPoly.model("Axe", "axe%d%s" % [look, color.to_html()], _build_axe.bind(look, color))


static func _build_axe(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator, look: ToolData.Look, color: Color) -> void:
	LowPoly.tube(matte, rng, [_v(-0.02, -0.12, 0), _v(0.0, -0.05, 0), _v(0.012, 0.15, 0), _v(0.0, 0.4, 0), _v(-0.004, 0.64, 0)], [0.026, 0.021, 0.019, 0.02, 0.022], WOOD, 0.12)
	LowPoly.tube(matte, rng, [_v(0.0, -0.04, 0), _v(0.008, 0.04, 0), _v(0.012, 0.12, 0)], [0.025, 0.026, 0.024], LEATHER, 0.16)
	var stone := look == ToolData.Look.STONE
	var tool := matte if stone else metal
	# A cabeça: grossa no cabo e aberta em leque no fio, em +x.
	var sections: Array[Dictionary] = []
	var tints: Array[Color] = []
	for stop: Array in [[-0.06, 0.036, 0.03], [-0.02, 0.044, 0.036], [0.04, 0.045, 0.03], [0.1, 0.07, 0.018], [0.155, 0.105, 0.009], [0.18, 0.112, 0.002]]:
		var ring := LowPoly.ring(8, float(stop[1]), float(stop[2]))
		if stone:
			for point in range(ring.size()):
				ring[point] *= rng.randf_range(0.86, 1.14)
		sections.append(LowPoly.section(_v(float(stop[0]), 0.55 - maxf(float(stop[0]), 0.0) * 0.12, 0), Vector3.UP, Vector3.BACK, ring))
		tints.append(color.lightened(0.35) if float(stop[0]) > 0.12 else color)
	LowPoly.loft(tool, rng, sections, [color], 0.14 if stone else 0.07, Color("8a4a2a") if look == ToolData.Look.OLD else Color.TRANSPARENT, tints)
	if stone:
		for height: float in [0.5, 0.52, 0.58, 0.6]:
			LowPoly.tube(matte, rng, [_v(-0.03, height, 0.03), _v(0.035, height + 0.01, 0.034)], [0.007, 0.007], CORD)
			LowPoly.tube(matte, rng, [_v(-0.03, height, -0.03), _v(0.035, height + 0.01, -0.034)], [0.007, 0.007], CORD)


static func rod() -> Node3D:
	return LowPoly.model("Rod", "vara", _build_rod)


## A ponta da vara, nas medidas do modelo.
const ROD_TIP := Vector3(0.0, 1.62, -0.03)


static func _build_rod(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	LowPoly.tube(matte, rng, [_v(0, -0.16, 0), _v(0, 0.16, 0)], [0.022, 0.02], LEATHER, 0.14)
	LowPoly.tube(matte, rng, [_v(0, 0.14, 0), _v(0, 0.7, 0), _v(0, 1.2, -0.008), ROD_TIP], [0.015, 0.012, 0.008, 0.004], Color("b98a4a"), 0.1)
	for height: float in [0.32, 0.62, 0.92, 1.22]:
		LowPoly.tube(matte, rng, [_v(0, height, 0), _v(0, height + 0.02, 0)], [0.018, 0.018], WOOD)
	# O carretel, embaixo do cabo.
	LowPoly.tube(metal, rng, [_v(-0.03, 0.2, -0.045), _v(0.03, 0.2, -0.045)], [0.04, 0.04], Color("8a929a"))
	LowPoly.tube(matte, rng, [_v(-0.018, 0.2, -0.045), _v(0.034, 0.2, -0.045)], [0.03, 0.03], CORD)


## As penas de cada flecha.
const FEATHERS := {
	ToolData.Look.OLD: Color("c9372c"), ToolData.Look.STONE: Color("e8dcc4"), ToolData.Look.BRONZE: Color("5a8a4a"),
	ToolData.Look.IRON: Color("a03a34"), ToolData.Look.SILVER: Color("6f8fe0"),
}


static func arrow(tool: ToolData = null) -> Node3D:
	var look := tool.look if tool != null else ToolData.Look.STONE
	var color := tool.color if tool != null else Color("9e9993")
	var burns := tool != null and tool.burns
	return LowPoly.model("Arrow", "flecha%d%s%s" % [look, color.to_html(), burns], _build_arrow.bind(look, color, burns))


## A flecha aponta para -z, com a ponta em z = -0.36.
static func _build_arrow(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator, look: ToolData.Look, color: Color, burns: bool) -> void:
	LowPoly.tube(matte, rng, [_v(0, 0, 0.36), _v(0, 0, -0.3)], [0.008, 0.008], WOOD)
	if burns:
		# Um pano enrolado, com carvão, no lugar da ponta.
		LowPoly.tube(matte, rng, [_v(0, 0, -0.26), _v(0, 0, -0.31), _v(0, 0, -0.35), _v(0, 0, -0.39)], [0.012, 0.026, 0.024, 0.008], Color("4a3026"), 0.2)
	else:
		LowPoly.tube(matte if look == ToolData.Look.STONE else metal, rng, [_v(0, 0, -0.27), _v(0, 0, -0.3), _v(0, 0, -0.4)], [0.012, 0.023, 0.001], color, 0.14 if look == ToolData.Look.STONE else 0.05)
		LowPoly.tube(matte, rng, [_v(0, 0, -0.25), _v(0, 0, -0.28)], [0.012, 0.012], CORD)
	for turn: float in [0.0, TAU / 3.0, TAU / 3.0 * 2.0]:
		var out := _v(sin(turn), cos(turn), 0) * 0.04
		for side: float in [-0.001, 0.001]:
			LowPoly.face(matte, _v(0, 0, 0.34), _v(0, 0, 0.2), out + _v(0, 0, 0.35), Vector3(-out.y, out.x, 0) * side * 1000.0, FEATHERS[look])


# --- Bichos -----------------------------------------------------------------------

## O veado: o corpo, a cabeça ("Head") e as quatro pernas ("Leg0" a "Leg3"), em
## nós separados para andar.
static func deer() -> Node3D:
	var root := LowPoly.model("Deer", "veado", _build_deer_body)
	var head := LowPoly.model("Head", "veado_cabeca", _build_deer_head)
	head.position = _v(0, 0.98, 0.4)
	root.add_child(head)
	_add_legs(root, "veado_perna", _build_deer_leg, _v(0.11, 0.66, 0.32), -0.34)
	return root


static func _add_legs(root: Node3D, key: String, build: Callable, spot: Vector3, back: float) -> void:
	for index in range(4):
		var leg := LowPoly.model("Leg%d" % index, key, build)
		leg.position = _v(spot.x * (1.0 if index % 2 == 0 else -1.0), spot.y, spot.z if index < 2 else back)
		root.add_child(leg)


static func _build_deer_body(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var sections: Array[Dictionary] = []
	for stop: Array in [[-0.52, 0.86, 0.06], [-0.44, 0.84, 0.17], [-0.2, 0.8, 0.2], [0.1, 0.8, 0.2], [0.34, 0.84, 0.19], [0.46, 0.92, 0.12]]:
		sections.append(LowPoly.section(_v(0, stop[1], stop[0]), Vector3.RIGHT, Vector3.UP, LowPoly.ring(8, float(stop[2]) * 0.86, float(stop[2]))))
	LowPoly.loft(matte, rng, sections, [DEER_COAT, DEER_COAT, DEER_COAT, DEER_COAT, DEER_BELLY.lerp(DEER_COAT, 0.4), DEER_BELLY, DEER_BELLY.lerp(DEER_COAT, 0.4), DEER_COAT], 0.07)
	LowPoly.tube(matte, rng, [_v(0, 0.88, 0.36), _v(0, 1.08, 0.48), _v(0, 1.2, 0.52)], [0.12, 0.085, 0.075], DEER_COAT, 0.07)
	LowPoly.tube(matte, rng, [_v(0, 0.9, -0.5), _v(0, 0.86, -0.6)], [0.05, 0.02], DEER_BELLY)
	# As pintas do lombo.
	for index in range(10):
		var side := 1.0 if index % 2 == 0 else -1.0
		LowPoly.knob(matte, rng, _v(side * 0.135, 0.86 + rng.randf_range(-0.02, 0.03), -0.35 + index * 0.065), 0.02, DEER_BELLY)


static func _build_deer_head(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	LowPoly.tube(matte, rng, [_v(0, 0.24, 0.06), _v(0, 0.26, 0.16), _v(0, 0.22, 0.28), _v(0, 0.19, 0.36)], [0.06, 0.09, 0.058, 0.04], DEER_COAT, 0.07)
	LowPoly.knob(matte, rng, _v(0, 0.2, 0.37), 0.028, Color("2b2220"))
	for side: float in [-1.0, 1.0]:
		LowPoly.knob(matte, rng, _v(side * 0.068, 0.27, 0.22), 0.017, Color("1c1614"))
		LowPoly.tube(matte, rng, [_v(side * 0.05, 0.32, 0.12), _v(side * 0.13, 0.36, 0.1), _v(side * 0.19, 0.37, 0.09)], [0.02, 0.035, 0.006], DEER_COAT)
		LowPoly.tube(matte, rng, [_v(side * 0.03, 0.33, 0.14), _v(side * 0.1, 0.46, 0.08), _v(side * 0.16, 0.58, 0.1), _v(side * 0.14, 0.7, 0.16)], [0.016, 0.014, 0.011, 0.004], ANTLER)
		LowPoly.tube(matte, rng, [_v(side * 0.1, 0.46, 0.08), _v(side * 0.1, 0.54, 0.18)], [0.011, 0.003], ANTLER)
		LowPoly.tube(matte, rng, [_v(side * 0.16, 0.58, 0.1), _v(side * 0.24, 0.66, 0.08)], [0.01, 0.003], ANTLER)


static func _build_deer_leg(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	LowPoly.tube(matte, rng, [_v(0, 0.06, 0), _v(0, -0.14, 0.01), _v(0, -0.34, -0.02), _v(0, -0.6, 0.0)], [0.08, 0.055, 0.03, 0.026], DEER_COAT, 0.07)
	LowPoly.tube(matte, rng, [_v(0, -0.59, 0), _v(0, -0.66, 0.015)], [0.03, 0.036], Color("2b2220"))


static func rabbit() -> Node3D:
	var root := LowPoly.model("Rabbit", "coelho", _build_rabbit_body)
	_add_legs(root, "coelho_perna", _build_rabbit_leg, _v(0.055, 0.1, 0.1), -0.08)
	return root


static func _build_rabbit_body(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	LowPoly.tube(matte, rng, [_v(0, 0.14, -0.2), _v(0, 0.17, -0.12), _v(0, 0.17, 0.02), _v(0, 0.16, 0.12)], [0.04, 0.12, 0.11, 0.06], RABBIT_COAT, 0.08)
	LowPoly.tube(matte, rng, [_v(0, 0.2, 0.1), _v(0, 0.25, 0.17), _v(0, 0.23, 0.26)], [0.05, 0.072, 0.03], RABBIT_COAT, 0.08)
	LowPoly.knob(matte, rng, _v(0, 0.17, -0.22), 0.05, Color("efe6d6"))
	LowPoly.knob(matte, rng, _v(0, 0.235, 0.275), 0.014, Color("d98a8a"))
	for side: float in [-1.0, 1.0]:
		LowPoly.knob(matte, rng, _v(side * 0.055, 0.265, 0.2), 0.013, Color("1c1614"))
		LowPoly.tube(matte, rng, [_v(side * 0.028, 0.3, 0.14), _v(side * 0.045, 0.4, 0.1), _v(side * 0.05, 0.48, 0.08)], [0.016, 0.026, 0.006], RABBIT_COAT)


static func _build_rabbit_leg(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	LowPoly.tube(matte, rng, [_v(0, 0.03, 0), _v(0, -0.04, 0), _v(0, -0.085, 0.02), _v(0, -0.09, 0.06)], [0.045, 0.034, 0.022, 0.016], RABBIT_COAT)


## Um peixe deitado no eixo z, com a cabeça em +z.
static func fish(id: String) -> Node3D:
	return LowPoly.model("Fish", "peixe_" + id, _build_fish.bind(id))


static func _build_fish(metal: SurfaceTool, _matte: SurfaceTool, rng: RandomNumberGenerator, id: String) -> void:
	var back: Color = FISH_COLORS[id][0]
	var belly: Color = FISH_COLORS[id][1]
	var size := float(FISH_LENGTHS[id])
	var sections: Array[Dictionary] = []
	for stop: Array in [[-0.36, 0.035], [-0.2, 0.09], [0.05, 0.15], [0.26, 0.13], [0.42, 0.06], [0.5, 0.02]]:
		sections.append(LowPoly.section(_v(0, 0, float(stop[0]) * size), Vector3.RIGHT, Vector3.UP, LowPoly.ring(8, float(stop[1]) * size * 0.55, float(stop[1]) * size)))
	LowPoly.loft(metal, rng, sections, [back, back, back, back, belly, belly, belly, belly], 0.08)
	for fin: Array in [[_v(0, 0, -0.32), _v(0, 0.17, -0.52), _v(0, 0, -0.44)], [_v(0, 0, -0.32), _v(0, -0.17, -0.52), _v(0, 0, -0.44)], [_v(0, 0.13, 0.16), _v(0, 0.24, -0.04), _v(0, 0.12, -0.12)]]:
		for side: float in [-1.0, 1.0]:
			LowPoly.face(metal, fin[0] * size, fin[1] * size, fin[2] * size, _v(side, 0, 0), back.darkened(0.15))
	for side: float in [-1.0, 1.0]:
		LowPoly.knob(metal, rng, _v(side * 0.055, 0.025, 0.36) * size, 0.022 * size, Color("1c1614"))


# --- Da floresta ------------------------------------------------------------------

## A colmeia, pendurada pela origem.
static func hive() -> Node3D:
	return LowPoly.model("Hive", "colmeia", func(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
		LowPoly.tube(matte, rng, [_v(0, 0.05, 0), _v(0, -0.06, 0), _v(0, -0.16, 0), _v(0, -0.28, 0), _v(0, -0.38, 0), _v(0, -0.44, 0)], [0.03, 0.11, 0.17, 0.18, 0.13, 0.05], Color("d99a3a"), 0.12)
		LowPoly.knob(matte, rng, _v(0, -0.3, 0.165), 0.035, Color("3a2414")))


## Uma tora curta, deitada no eixo x, como a que sai da árvore cortada.
static func log_piece() -> Node3D:
	return LowPoly.model("Log", "tora", func(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
		LowPoly.tube(matte, rng, [_v(-0.3, 0, 0), _v(-0.1, 0.008, 0), _v(0.12, -0.006, 0), _v(0.3, 0, 0)], [0.105, 0.11, 0.108, 0.1], Color("5e4430"), 0.14)
		for side: float in [-1.0, 1.0]:
			LowPoly.tube(matte, rng, [_v(side * 0.29, 0, 0), _v(side * 0.312, 0, 0)], [0.092, 0.09], Color("d9b27a"), 0.08)
			LowPoly.tube(matte, rng, [_v(side * 0.3, 0, 0), _v(side * 0.318, 0, 0)], [0.045, 0.042], Color("b98a52"), 0.05))


## A cunha clara que o machado abre no tronco, virada para +z; `depth` é quanto
## da árvore já foi (0 a 1).
static func notch() -> Node3D:
	return LowPoly.model("Notch", "corte", func(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
		for row: Array in [[0.0, 0.022, Color("7a4a26")], [0.034, 0.03, Color("e6c48c")], [-0.034, 0.03, Color("d9b077")], [0.062, 0.012, Color("4a2c1a")], [-0.062, 0.012, Color("4a2c1a")]]:
			LowPoly.loft(matte, rng, [
				LowPoly.section(_v(-0.2, row[0], -0.09), Vector3.UP, Vector3.BACK, LowPoly.ring(6, 0.004)),
				LowPoly.section(_v(-0.1, row[0], -0.02), Vector3.UP, Vector3.BACK, LowPoly.ring(6, float(row[1]) * 0.8, 0.014)),
				LowPoly.section(_v(0.0, row[0], 0.0), Vector3.UP, Vector3.BACK, LowPoly.ring(6, float(row[1]), 0.016)),
				LowPoly.section(_v(0.1, row[0], -0.02), Vector3.UP, Vector3.BACK, LowPoly.ring(6, float(row[1]) * 0.8, 0.014)),
				LowPoly.section(_v(0.2, row[0], -0.09), Vector3.UP, Vector3.BACK, LowPoly.ring(6, 0.004)),
			], [row[2]], 0.07))


## O toco que sobra da árvore cortada.
static func stump() -> Node3D:
	return LowPoly.model("Stump", "toco", func(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
		LowPoly.tube(matte, rng, [_v(0, -0.1, 0), _v(0, 0.05, 0), _v(0.01, 0.34, 0)], [0.34, 0.26, 0.21], Color("5e4430"), 0.14)
		LowPoly.tube(matte, rng, [_v(0.01, 0.33, 0), _v(0.01, 0.355, 0)], [0.19, 0.185], Color("d9b27a"), 0.08)
		LowPoly.tube(matte, rng, [_v(0.01, 0.35, 0), _v(0.01, 0.36, 0)], [0.09, 0.085], Color("b98a52"), 0.05))
