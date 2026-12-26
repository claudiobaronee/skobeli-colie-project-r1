class_name Leftovers
extends RefCounted
## O que sobra no prato depois que o grupo come: a comida some e fica o
## prato sujo, com uma mancha de molho e algumas migalhas.

## Nome do nó do prato dentro da refeição; tudo o que não for o prato é comida.
const PLATE_NODE := "Plate"
## Altura do fundo do prato (o prato fica no tampo da mesa).
const PLATE_FLOOR_Y := Table.TOP + 0.035
const SAUCE_COLOR := Color("6e3b1e")
const CRUMB_COLOR := Color("d9a55b")
const CRUMB_COUNT := 6


const BITTEN_FOOD_SHADER := preload("res://scripts/dining_room/bitten_food.gdshader")
## Quantas mordidas a refeição leva até acabar.
const BITE_COUNT := 7
## Altura do pratinho que já vem no modelo da comida; ele não é mordido.
const PLATE_TOP := 0.11


## Tira pedaços da comida conforme o grupo come. remaining vai de 1 (prato
## cheio) a 0 (terminaram). Cada mordida é um cilindro em pé que some do modelo.
static func eat(meal: Node3D, remaining: float) -> void:
	if meal == null or not is_instance_valid(meal):
		return
	var bites := clampi(ceili((1.0 - remaining) * BITE_COUNT), 0, BITE_COUNT)
	for child in meal.get_children():
		if child.name == PLATE_NODE or not child is Node3D:
			continue
		for mesh_instance in (child as Node3D).find_children("*", "MeshInstance3D", true, false):
			var material := _bitten_material(mesh_instance)
			if material != null:
				material.set_shader_parameter("bite_count", bites)


## Troca o material da comida pelo de comida mordida na primeira vez, com as
## mordidas já sorteadas em volta do modelo.
static func _bitten_material(mesh_instance: MeshInstance3D) -> ShaderMaterial:
	var current := mesh_instance.material_override as ShaderMaterial
	if current != null:
		return current
	var original := mesh_instance.get_active_material(0) as StandardMaterial3D
	var material := ShaderMaterial.new()
	material.shader = BITTEN_FOOD_SHADER
	if original != null:
		material.set_shader_parameter("albedo_texture", original.albedo_texture)
		material.set_shader_parameter("albedo_color", original.albedo_color)
		material.set_shader_parameter("vertex_paint", original.vertex_color_use_as_albedo)
	material.set_shader_parameter("plate_top", PLATE_TOP)
	material.set_shader_parameter("bites", _bite_spheres(mesh_instance.get_aabb()))
	mesh_instance.material_override = material
	return material


## As mordidas começam por um lado da comida e vão avançando para o outro,
## cada uma um pouco para a esquerda ou para a direita da anterior, como
## quem come um sanduíche.
static func _bite_spheres(bounds: AABB) -> Array[Vector4]:
	var center := bounds.get_center()
	# A média dos lados, para a tábua comprida também ser comida até as pontas.
	var reach := (bounds.size.x + bounds.size.z) * 0.25
	var start := randf() * TAU
	var spheres: Array[Vector4] = []
	for index in range(8):
		var progress := float(index) / float(BITE_COUNT - 1)
		var side := 1.0 if index % 2 == 0 else -1.0
		var angle := start + side * randf_range(0.2, 0.5)
		var distance := reach * lerpf(0.95, -0.35, progress)
		var radius := reach * randf_range(0.42, 0.5)
		spheres.append(Vector4(center.x + cos(angle) * distance, 0.0, center.z + sin(angle) * distance, radius))
	return spheres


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
