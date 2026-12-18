class_name Leftovers
extends RefCounted
## O que sobra no prato depois que o grupo come: a comida some e fica o
## prato sujo, com uma mancha de molho e algumas migalhas.

## Nome do nó do prato dentro da refeição; tudo o que não for o prato é comida.
const PLATE_NODE := "Plate"
## Altura do fundo do prato (o prato fica a 1,01 do chão, na mesa).
const PLATE_FLOOR_Y := 1.045
const SAUCE_COLOR := Color("6e3b1e")
const CRUMB_COLOR := Color("d9a55b")
const CRUMB_COUNT := 6


## Troca a comida da refeição pelos restos.
static func dirty(meal: Node3D) -> void:
	if meal == null or not is_instance_valid(meal):
		return
	for child in meal.get_children():
		if child.name != PLATE_NODE:
			child.queue_free()
	var stain := _blob(SAUCE_COLOR, 0.13)
	stain.name = "SauceStain"
	stain.position = Vector3(0.06, PLATE_FLOOR_Y, -0.04)
	stain.scale = Vector3(1.3, 0.12, 1.0)
	stain.rotation.y = randf() * TAU
	meal.add_child(stain)
	for index in range(CRUMB_COUNT):
		var crumb := _blob(CRUMB_COLOR, randf_range(0.025, 0.045))
		crumb.name = "Crumb_%d" % index
		var angle := randf() * TAU
		var distance := randf_range(0.08, 0.28)
		crumb.position = Vector3(cos(angle) * distance, PLATE_FLOOR_Y + 0.01, sin(angle) * distance)
		crumb.scale = Vector3(1.0, 0.6, 1.0)
		meal.add_child(crumb)


static func _blob(color: Color, radius: float) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	var blob := MeshInstance3D.new()
	blob.mesh = mesh
	blob.material_override = material
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return blob
