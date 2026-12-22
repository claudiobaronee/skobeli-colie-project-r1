class_name TeaCup
extends RefCounted
## A xícara de chá de ervas e a chaleira que o faz, montadas com formas
## simples, como a caneca de cerveja (BeerMug).

const HEIGHT := 0.13
const RADIUS := 0.09
const CLAY := Color("efe0c2")
const TEA_COLOR := Color("8aa63a")
const LEAF := Color("4f8a3c")


## Cria uma xícara no pires, com a base em position (local ao pai).
static func create(parent: Node3D, position: Vector3) -> Node3D:
	var cup := Node3D.new()
	cup.name = "TeaCup"
	cup.position = position
	parent.add_child(cup)
	var clay := CaveDressing.plain(CLAY, 0.55)
	_cylinder(cup, RADIUS * 1.55, RADIUS * 1.2, 0.018, 0.009, clay)
	_cylinder(cup, RADIUS, RADIUS * 0.62, HEIGHT, 0.018 + HEIGHT * 0.5, clay)
	_cylinder(cup, RADIUS * 1.02, RADIUS * 1.02, 0.014, HEIGHT * 0.72, CaveDressing.plain(LEAF, 0.7))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.026
	ring.outer_radius = 0.042
	ring.rings = 10
	ring.ring_segments = 5
	CaveDressing._piece(cup, ring, clay, Vector3(RADIUS + 0.012, HEIGHT * 0.6, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	var tea := Node3D.new()
	tea.name = "Tea"
	cup.add_child(tea)
	_cylinder(tea, RADIUS * 0.88, RADIUS * 0.88, 0.006, HEIGHT + 0.019, CaveDressing.plain(TEA_COLOR, 0.2))
	# Uma folhinha boiando.
	var leaf := SphereMesh.new()
	leaf.radius = 0.028
	leaf.height = 0.01
	leaf.radial_segments = 8
	leaf.rings = 3
	var floating := CaveDressing._piece(tea, leaf, CaveDressing.plain(LEAF, 0.7), Vector3(0.02, HEIGHT + 0.024, 0.01))
	floating.scale = Vector3(1.0, 1.0, 0.5)
	return cup


## O grupo bebeu: some o chá e aparece o fundo da xícara.
static func empty(cup: Node3D) -> void:
	var tea := cup.get_node_or_null("Tea")
	if tea == null:
		return
	tea.free()
	_cylinder(cup, RADIUS * 0.84, RADIUS * 0.84, 0.004, HEIGHT + 0.018, CaveDressing.plain(Color("7d6a48"), 1.0)).name = "Inside"


## A chaleira de ferro num braseiro de pedra, com a base na origem do nó.
## Quem a põe no salão liga a colisão.
static func kettle() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "TeaKettle"
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.36
	shape.height = 1.1
	collider.shape = shape
	collider.position.y = 0.55
	body.add_child(collider)
	var stone := CaveDressing.plain(Color("7d756c"), 0.95)
	_cylinder(body, 0.36, 0.4, 0.62, 0.31, stone)
	_cylinder(body, 0.4, 0.4, 0.07, 0.64, CaveDressing.plain(Color("635c55"), 0.95))
	var embers := StandardMaterial3D.new()
	embers.albedo_color = Color("ff8a3a")
	embers.emission_enabled = true
	embers.emission = Color("ff6a1a")
	embers.emission_energy_multiplier = 1.6
	_cylinder(body, 0.3, 0.3, 0.03, 0.68, embers)
	var iron := CaveDressing.plain(Color("5d6168"), 0.45, 0.6)
	var belly := SphereMesh.new()
	belly.radius = 0.24
	belly.height = 0.36
	belly.radial_segments = 14
	belly.rings = 7
	CaveDressing._piece(body, belly, iron, Vector3(0.0, 0.88, 0.0))
	_cylinder(body, 0.1, 0.13, 0.04, 1.05, iron)
	var knob := SphereMesh.new()
	knob.radius = 0.03
	knob.height = 0.06
	var brass := CaveDressing.plain(Color("c98a3c"), 0.4, 0.5)
	CaveDressing._piece(body, knob, brass, Vector3(0.0, 1.09, 0.0))
	var spout := CylinderMesh.new()
	spout.top_radius = 0.025
	spout.bottom_radius = 0.05
	spout.height = 0.24
	spout.radial_segments = 8
	CaveDressing._piece(body, spout, iron, Vector3(0.27, 0.95, 0.0), Vector3(0.0, 0.0, -0.8))
	var handle := TorusMesh.new()
	handle.inner_radius = 0.17
	handle.outer_radius = 0.2
	handle.rings = 16
	handle.ring_segments = 5
	CaveDressing._piece(body, handle, brass, Vector3(0.0, 1.0, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	return body


static func _cylinder(parent: Node3D, top: float, bottom: float, height: float, y: float, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 14
	return CaveDressing._piece(parent, mesh, material, Vector3(0.0, y, 0.0))
