class_name WildBow
extends Node3D
## O arco na mão do jogador: a madeira curva, a corda que vem para trás ao puxar
## (`pull`, de 0 a 1) e a flecha encaixada nela, que some ao soltar. Há um
## desenho por ToolData.Look: o de caça é um galho com couro, o reforçado tem
## placas de bronze, o de guerra dobra as pontas ao contrário e tem ferro, e o
## da lua é claro, com lâminas em meia-lua e pedras azuis.

## Até onde a corda vem.
const REACH := 0.34
## A ponta onde a corda se prende, por desenho.
const TIPS := {
	ToolData.Look.OLD: Vector3(0.0, 0.52, 0.14), ToolData.Look.BRONZE: Vector3(0.0, 0.55, 0.15),
	ToolData.Look.IRON: Vector3(0.0, 0.56, 0.13), ToolData.Look.SILVER: Vector3(0.0, 0.6, 0.13),
}

## Quanto a corda está puxada.
var pull := 0.0:
	set(value):
		pull = clampf(value, 0.0, 1.0)
		_place()

var _tip: Vector3
var _arrow: Node3D
var _arrow_id := ""
var _strings: Array[MeshInstance3D] = []


func _init(tool: ToolData = null) -> void:
	name = "Bow"
	var look := tool.look if tool != null else ToolData.Look.OLD
	var color := tool.color if tool != null else WildModels.WOOD
	_tip = TIPS.get(look, TIPS[ToolData.Look.OLD])
	add_child(LowPoly.model("Limbs", "arco%d%s" % [look, color.to_html()], _build.bind(look, color, _tip)))
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color("efe3c8")
	if look == ToolData.Look.SILVER:
		cord.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cord.albedo_color = Color(0.9, 1.2, 1.9)
	for _side in range(2):
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.006, 0.006, 1.0)
		var line := MeshInstance3D.new()
		line.mesh = mesh
		line.material_override = cord
		add_child(line)
		_strings.append(line)
	_place()


## A flecha encaixada na corda (null: nenhuma).
func set_arrow(arrow: ToolData) -> void:
	var id := arrow.id if arrow != null else ""
	if id == _arrow_id:
		return
	_arrow_id = id
	if _arrow != null:
		_arrow.queue_free()
		_arrow = null
	if arrow != null:
		_arrow = WildModels.arrow(arrow)
		if arrow.burns:
			SpellFx.flames(_arrow, Vector3(0.0, 0.0, -0.34), 0.012, 0.07, 14)
		add_child(_arrow)
		_place()


## Onde os dedos seguram a corda.
func nock() -> Vector3:
	return Vector3(0.0, 0.03, _tip.z + pull * REACH)


func _place() -> void:
	var at := nock()
	# Puxada, as pontas vergam para trás.
	var tip := _tip + Vector3(0.0, -0.05, 0.05) * pull
	for index in range(_strings.size()):
		var end := Vector3(tip.x, tip.y * (1.0 if index == 0 else -1.0), tip.z)
		var along := at - end
		_strings[index].transform = Transform3D(Basis.looking_at(along.normalized(), Vector3.RIGHT) * Basis.from_scale(Vector3(1.0, 1.0, along.length())), end + along * 0.5)
	if _arrow != null:
		_arrow.position = at - Vector3(0.0, 0.0, 0.36)


static func _build(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator, look: ToolData.Look, color: Color, tip: Vector3) -> void:
	var wood := WildModels.WOOD
	var wrap := WildModels.LEATHER
	match look:
		ToolData.Look.IRON:
			wood = Color("4a3630")
			wrap = Color("7a2f2a")
		ToolData.Look.SILVER:
			wood = Color("e6e2d8")
			wrap = Color("2a3560")
	for side: float in [-1.0, 1.0]:
		var end := Vector3(tip.x, side * tip.y, tip.z)
		var points: Array[Vector3] = [Vector3(0, side * 0.05, 0), Vector3(0, side * 0.2, 0.005), Vector3(0, side * 0.38, 0.05), end, end + Vector3(0, side * 0.04, -0.01)]
		if look == ToolData.Look.IRON or look == ToolData.Look.SILVER:
			# As pontas dobram para a frente.
			points = [Vector3(0, side * 0.05, 0), Vector3(0, side * 0.2, -0.015), Vector3(0, side * 0.38, 0.045), Vector3(0, side * (tip.y - 0.06), tip.z + 0.01), end, end + Vector3(0, side * 0.05, -0.06)]
		var radii: Array[float] = []
		for index in range(points.size()):
			radii.append(lerpf(0.021, 0.007, float(index) / float(points.size() - 1)))
		LowPoly.tube(matte, rng, points, radii, wood, 0.1)
		match look:
			ToolData.Look.BRONZE:
				for height: float in [0.14, 0.3]:
					LowPoly.tube(metal, rng, [Vector3(0, side * height, 0.004), Vector3(0, side * (height + 0.05), 0.014)], [0.026, 0.025], color)
				LowPoly.tube(metal, rng, [end - Vector3(0, side * 0.03, 0.01), end + Vector3(0, side * 0.05, -0.012)], [0.016, 0.004], color)
			ToolData.Look.IRON:
				LowPoly.tube(metal, rng, [Vector3(0, side * 0.09, -0.012), Vector3(0, side * 0.2, -0.026), Vector3(0, side * 0.32, 0.008)], [0.014, 0.02, 0.006], color)
				LowPoly.tube(metal, rng, [end, end + Vector3(0, side * 0.06, -0.07)], [0.015, 0.003], color)
				LowPoly.knob(metal, rng, Vector3(0, side * 0.09, -0.018), 0.014, ToolModels.BRASS)
			ToolData.Look.SILVER:
				# A lâmina em meia-lua do lado de fora.
				LowPoly.tube(metal, rng, [Vector3(0, side * 0.1, -0.02), Vector3(0, side * 0.2, -0.065), Vector3(0, side * 0.33, -0.05), Vector3(0, side * 0.43, 0.02)], [0.004, 0.016, 0.013, 0.003], color)
				LowPoly.tube(metal, rng, [end, end + Vector3(0, side * 0.06, -0.07)], [0.013, 0.003], color)
				LowPoly.knob(metal, rng, Vector3(0, side * 0.1, 0.0), 0.024, ToolModels.BLUE_GEM)
			_:
				for height: float in [0.24, 0.26, 0.28]:
					LowPoly.tube(matte, rng, [Vector3(0, side * height, 0.014), Vector3(0, side * (height + 0.012), 0.016)], [0.021, 0.021], WildModels.CORD)
	LowPoly.tube(matte, rng, [Vector3(0, -0.07, 0), Vector3(0, 0.0, 0), Vector3(0, 0.07, 0)], [0.024, 0.027, 0.024], wrap, 0.14)
