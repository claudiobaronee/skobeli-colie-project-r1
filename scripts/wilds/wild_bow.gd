class_name WildBow
extends Node3D
## O arco na mão do garçom: a madeira curva, a corda que vem para trás ao puxar
## (`pull`, de 0 a 1) e a flecha encaixada nela, que some ao soltar.

const TIP := Vector3(0.0, 0.52, 0.14)
## Até onde a corda vem.
const REACH := 0.4

## Quanto a corda está puxada.
var pull := 0.0:
	set(value):
		pull = clampf(value, 0.0, 1.0)
		_place()
## Tem flecha na corda.
var loaded := true:
	set(value):
		loaded = value
		_arrow.visible = value

var _arrow: Node3D
var _strings: Array[MeshInstance3D] = []


func _init() -> void:
	name = "Bow"
	add_child(LowPoly.model("Limbs", "arco", func(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
		for side: float in [-1.0, 1.0]:
			LowPoly.tube(matte, rng, [Vector3(0, side * 0.05, 0), Vector3(0, side * 0.2, 0.005), Vector3(0, side * 0.38, 0.05), Vector3(TIP.x, side * TIP.y, TIP.z), Vector3(0, side * 0.56, 0.13)], [0.02, 0.019, 0.015, 0.01, 0.006], WildModels.WOOD, 0.1)
		LowPoly.tube(matte, rng, [Vector3(0, -0.07, 0), Vector3(0, 0.07, 0)], [0.024, 0.024], WildModels.LEATHER, 0.14)))
	var cord := StandardMaterial3D.new()
	cord.albedo_color = Color("efe3c8")
	for _side in range(2):
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.006, 0.006, 1.0)
		var line := MeshInstance3D.new()
		line.mesh = mesh
		line.material_override = cord
		add_child(line)
		_strings.append(line)
	_arrow = WildModels.arrow()
	add_child(_arrow)
	_place()


func _place() -> void:
	var nock := Vector3(0.0, 0.03, TIP.z + pull * REACH)
	for index in range(2):
		var tip := Vector3(TIP.x, TIP.y * (1.0 if index == 0 else -1.0), TIP.z)
		var along := nock - tip
		_strings[index].transform = Transform3D(Basis.looking_at(along.normalized(), Vector3.RIGHT) * Basis.from_scale(Vector3(1.0, 1.0, along.length())), tip + along * 0.5)
	_arrow.position = nock - Vector3(0.0, 0.0, 0.36)
