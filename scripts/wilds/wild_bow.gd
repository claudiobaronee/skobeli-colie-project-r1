class_name WildBow
extends Node3D
## O arco na mão do jogador: a madeira curva, a corda que vem para trás ao puxar
## (`pull`, de 0 a 1) e a flecha encaixada nela, que some ao soltar. A madeira de
## cada um vem do Blender (Crafted); a corda é feita aqui, para vergar.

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
	_tip = TIPS.get(look, TIPS[ToolData.Look.OLD])
	add_child(Crafted.tool(tool.id if tool != null else "arco_de_caca"))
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
