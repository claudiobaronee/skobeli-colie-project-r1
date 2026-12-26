class_name WildModels
extends RefCounted
## Os modelos do lado de fora feitos em código, em facetas (LowPoly): o veado, o
## coelho, a colmeia e o tronco cortado. Em metros; os bichos ficam de pé no chão,
## olhando para +z. As ferramentas vêm do Blender (Crafted).

const WOOD := Color("8a5a32")
const LEATHER := Color("5e3823")
const CORD := Color("c9ab76")
const DEER_COAT := Color("a8713f")
const DEER_BELLY := Color("e6d2b0")
const ANTLER := Color("d9c6a0")
const RABBIT_COAT := Color("a98a6a")


static func _v(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


# --- Ferramentas ------------------------------------------------------------------

## A ponta da vara, nas medidas do modelo (tools/blender/armas.py).
const ROD_TIP := Vector3(0.0, 1.62, -0.03)


## A flecha aponta para -z, com a ponta em z = -0.4. Sem `tool`, a de pedra.
static func arrow(tool: ToolData = null) -> Node3D:
	return Crafted.tool(tool.id if tool != null else "flecha_de_pedra")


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
