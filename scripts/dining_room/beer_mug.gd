class_name BeerMug
extends RefCounted
## A caneca de cerveja, montada com formas simples: corpo de madeira com
## aros de ferro, alça, cerveja dourada e um chapéu de espuma.

const HEIGHT := 0.2
const RADIUS := 0.075


## Cria uma caneca com a base em position (local ao pai).
static func create(parent: Node3D, position: Vector3) -> Node3D:
	var mug := Node3D.new()
	mug.name = "BeerMug"
	mug.position = position
	parent.add_child(mug)

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("9a6640")
	wood.roughness = 0.85
	var body := MeshInstance3D.new()
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = RADIUS
	body_mesh.bottom_radius = RADIUS * 1.05
	body_mesh.height = HEIGHT
	body_mesh.radial_segments = 10
	body_mesh.material = wood
	body.mesh = body_mesh
	body.position.y = HEIGHT * 0.5
	mug.add_child(body)

	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("5d6168")
	iron.metallic = 0.6
	iron.roughness = 0.5
	for hoop_height in [HEIGHT * 0.2, HEIGHT * 0.8]:
		var hoop := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = RADIUS - 0.002
		ring.outer_radius = RADIUS + 0.012
		ring.rings = 10
		ring.ring_segments = 4
		ring.material = iron
		hoop.mesh = ring
		hoop.position.y = hoop_height
		mug.add_child(hoop)

	var handle := MeshInstance3D.new()
	var handle_mesh := TorusMesh.new()
	handle_mesh.inner_radius = 0.035
	handle_mesh.outer_radius = 0.058
	handle_mesh.rings = 10
	handle_mesh.ring_segments = 5
	handle_mesh.material = wood
	handle.mesh = handle_mesh
	handle.rotation.x = PI * 0.5
	handle.position = Vector3(RADIUS + 0.02, HEIGHT * 0.5, 0.0)
	mug.add_child(handle)

	var foam_material := StandardMaterial3D.new()
	foam_material.albedo_color = Color("fff3d6")
	foam_material.roughness = 0.9
	var foam := MeshInstance3D.new()
	foam.name = "Foam"
	var foam_mesh := SphereMesh.new()
	foam_mesh.radius = RADIUS * 1.08
	foam_mesh.height = RADIUS * 1.1
	foam_mesh.radial_segments = 10
	foam_mesh.rings = 4
	foam_mesh.material = foam_material
	foam.mesh = foam_mesh
	foam.position.y = HEIGHT
	mug.add_child(foam)
	return mug


## O grupo bebeu: some a espuma e aparece o fundo escuro da caneca vazia.
static func empty(mug: Node3D) -> void:
	if mug == null or not is_instance_valid(mug):
		return
	var foam := mug.get_node_or_null("Foam")
	if foam == null:
		return
	foam.free()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("2b1a10")
	dark.roughness = 1.0
	var inside_mesh := CylinderMesh.new()
	inside_mesh.top_radius = RADIUS * 0.82
	inside_mesh.bottom_radius = RADIUS * 0.82
	inside_mesh.height = 0.004
	inside_mesh.radial_segments = 10
	inside_mesh.material = dark
	var inside := MeshInstance3D.new()
	inside.name = "Inside"
	inside.mesh = inside_mesh
	inside.position.y = HEIGHT
	mug.add_child(inside)
