class_name KingDressing
extends RefCounted
## As peças do Salão do Rei Esqueleto (nível 6 da masmorra), montadas com
## formas simples: a coroa (do rei e da armadura Relíquias do Rei), o trono,
## os braseiros, os estandartes rasgados e o círculo que avisa o golpe em área.

const GOLD := Color("e0aa3e")
const CRIMSON := Color("8e1420")
const STONE := Color("4a4048")
const EMBER := Color("ff5a2a")
## O trono: largura, altura do encosto e fundo. A frente é +z, e o meio do
## assento fica na origem.
const THRONE := Vector3(1.7, 3.7, 1.25)
const SEAT_TOP := 0.46
## Os cantos do estandarte rasgado, de um lado ao outro (fração da altura).
const RAGS: Array[float] = [0.86, 1.0, 0.8, 0.93, 0.7, 0.88, 1.0, 0.76, 0.9]


static func metal(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	# Pouco metálico, como a espada: sem reflexos, metal demais fica preto.
	material.metallic = 0.3
	material.metallic_specular = 0.8
	material.roughness = 0.35
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.12
	return material


static func matte(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


static func glow(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


static func part(parent: Node3D, mesh: Mesh, material: Material, spot: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = material
	piece.position = spot
	piece.rotation = turn
	parent.add_child(piece)
	return piece


static func box(parent: Node3D, size: Vector3, material: Material, spot: Vector3, turn := Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, material, spot, turn)


static func ball(parent: Node3D, radius: float, material: Material, spot: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	return part(parent, mesh, material, spot)


## A coroa, em unidades do modelo KayKit, com a base na origem: um aro
## dourado, oito pontas e rubis.
static func crown() -> Node3D:
	var root := Node3D.new()
	root.name = "Crown"
	var gold := metal(GOLD)
	var ruby := glow(Color("d8203a"), 1.2)
	var band := CylinderMesh.new()
	band.top_radius = 0.41
	band.bottom_radius = 0.37
	band.height = 0.14
	band.radial_segments = 24
	band.cap_top = false
	band.cap_bottom = false
	var open := gold.duplicate() as StandardMaterial3D
	open.cull_mode = BaseMaterial3D.CULL_DISABLED
	part(root, band, open, Vector3(0.0, 0.07, 0.0))
	for index in range(8):
		var angle := TAU * float(index) / 8.0
		var out := Vector3(sin(angle), 0.0, cos(angle))
		var tall := 0.24 if index % 2 == 0 else 0.15
		var spike := PrismMesh.new()
		spike.size = Vector3(0.26, tall, 0.045)
		part(root, spike, gold, out * 0.4 + Vector3(0.0, 0.13 + tall * 0.5, 0.0), Vector3(0.0, angle, 0.0))
		if index % 2 == 0:
			ball(root, 0.04, gold, out * 0.4 + Vector3(0.0, 0.14 + tall, 0.0))
			ball(root, 0.045, ruby, out * 0.4 + Vector3(0.0, 0.08, 0.0))
	return root


## O trono, com o corpo que segura todos. Entra no grupo das estantes caídas,
## que os mobs contornam. O corpo fica de frente para +z.
static func throne(parent: Node3D, spot: Vector3, yaw: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Throne"
	body.add_to_group(LibraryDressing.SHELF_GROUP)
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.collision_mask = 0
	body.position = spot
	body.rotation.y = yaw
	parent.add_child(body)
	var stone := matte(STONE)
	var dark := matte(STONE.darkened(0.35))
	var gold := metal(GOLD)
	var cloth := matte(CRIMSON)
	var half := THRONE.x * 0.5
	var back := -THRONE.z * 0.5 + 0.12
	box(body, Vector3(THRONE.x, SEAT_TOP - 0.06, 0.95), stone, Vector3(0.0, (SEAT_TOP - 0.06) * 0.5, -0.1))
	box(body, Vector3(THRONE.x - 0.5, 0.06, 0.85), cloth, Vector3(0.0, SEAT_TOP - 0.03, -0.08))
	box(body, Vector3(THRONE.x - 0.2, THRONE.y - 0.5, 0.22), dark, Vector3(0.0, (THRONE.y - 0.5) * 0.5, back))
	box(body, Vector3(THRONE.x - 0.7, THRONE.y - 1.2, 0.05), cloth, Vector3(0.0, (THRONE.y - 0.4) * 0.5 + 0.2, back + 0.13))
	for side in [-1.0, 1.0]:
		box(body, Vector3(0.24, THRONE.y - 0.25, 0.3), stone, Vector3(side * (half - 0.1), (THRONE.y - 0.25) * 0.5, back))
		ball(body, 0.15, gold, Vector3(side * (half - 0.1), THRONE.y - 0.14, back))
		box(body, Vector3(0.22, 0.75, 0.85), stone, Vector3(side * (half - 0.11), 0.6, -0.05))
		box(body, Vector3(0.28, 0.08, 0.95), gold, Vector3(side * (half - 0.11), 1.0, -0.03))
	var peak := PrismMesh.new()
	peak.size = Vector3(THRONE.x - 0.4, 0.5, 0.2)
	part(body, peak, gold, Vector3(0.0, THRONE.y - 0.25, back))
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = THRONE
	shape.shape = bounds
	shape.position.y = THRONE.y * 0.5
	body.add_child(shape)
	return body


## Um braseiro: pé de ferro, bacia e brasas acesas. A chama tem 1,3 m.
static func brazier(parent: Node3D, spot: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Brazier"
	root.position = spot
	parent.add_child(root)
	var iron := matte(Color("2b272c"))
	for index in range(3):
		var angle := TAU * float(index) / 3.0
		box(root, Vector3(0.06, 0.85, 0.06), iron, Vector3(sin(angle) * 0.17, 0.4, cos(angle) * 0.17), Vector3(-0.22 * cos(angle), 0.0, 0.22 * sin(angle)))
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.36
	bowl.bottom_radius = 0.18
	bowl.height = 0.22
	bowl.radial_segments = 14
	part(root, bowl, iron, Vector3(0.0, 0.88, 0.0))
	var hot := glow(EMBER, 0.6)
	for index in range(6):
		var angle := TAU * float(index) / 6.0
		ball(root, 0.1, hot if index % 2 == 0 else matte(Color("3a1a14")), Vector3(sin(angle) * 0.2, 1.0, cos(angle) * 0.2))
	for flame in [[0.15, 0.5, Color("ff5412")], [0.09, 0.34, Color("ffa726")]]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = flame[0]
		cone.height = flame[1]
		cone.radial_segments = 8
		part(root, cone, glow(flame[2], 0.5), Vector3(0.0, 1.0 + float(flame[1]) * 0.5, 0.0))
	return root


## Um estandarte rasgado, pendurado pela origem (o alto dele), de frente para
## +z: pano carmim com a borda de baixo em farrapos e uma vara dourada.
static func banner(parent: Node3D, spot: Vector3, yaw: float, size: Vector2, variant := 0) -> Node3D:
	var root := Node3D.new()
	root.name = "TornBanner"
	root.position = spot
	root.rotation.y = yaw
	parent.add_child(root)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.BACK)
	var steps := RAGS.size() - 1
	for index in range(steps):
		var left := -size.x * 0.5 + size.x * float(index) / float(steps)
		var right := left + size.x / float(steps)
		var low_left := -size.y * RAGS[(index + variant) % RAGS.size()]
		var low_right := -size.y * RAGS[(index + variant + 1) % RAGS.size()]
		for point: Vector3 in [Vector3(left, 0, 0), Vector3(right, 0, 0), Vector3(right, low_right, 0), Vector3(left, 0, 0), Vector3(right, low_right, 0), Vector3(left, low_left, 0)]:
			# Mais escuro para baixo, onde está queimado.
			surface.set_color(CRIMSON.lerp(Color("22080c"), clampf(-point.y / size.y, 0.0, 1.0) * 0.8))
			surface.add_vertex(point)
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.roughness = 0.95
	part(root, surface.commit(), cloth, Vector3.ZERO)
	var gold := metal(GOLD)
	box(root, Vector3(size.x + 0.2, 0.06, 0.06), gold, Vector3.ZERO)
	# O emblema: uma coroa chapada.
	var crest := -size.y * 0.32
	box(root, Vector3(size.x * 0.42, 0.07, 0.012), gold, Vector3(0.0, crest, 0.012))
	for index in range(3):
		var spike := PrismMesh.new()
		spike.size = Vector3(size.x * 0.14, 0.17, 0.012)
		part(root, spike, gold, Vector3((index - 1) * size.x * 0.14, crest + 0.11, 0.012))
	return root


## O aviso do golpe em área: um aro vermelho no chão e um disco que cresce até
## ele em `time` segundos, quando some.
static func slam_warning(parent: Node3D, spot: Vector3, radius: float, time: float) -> Node3D:
	var root := Node3D.new()
	root.name = "SlamWarning"
	parent.add_child(root)
	root.global_position = Vector3(spot.x, 0.05, spot.z)
	var rim := TorusMesh.new()
	rim.inner_radius = radius - 0.1
	rim.outer_radius = radius
	rim.rings = 48
	rim.ring_segments = 4
	var edge := part(root, rim, glow(Color("ff2a1a"), 2.0), Vector3.ZERO)
	edge.scale.y = 0.2
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.01
	disc.radial_segments = 48
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	red.albedo_color = Color(1.0, 0.12, 0.05, 0.38)
	var fill := part(root, disc, red, Vector3.ZERO)
	fill.scale = Vector3(0.05, 1.0, 0.05)
	for mesh: MeshInstance3D in [edge, fill]:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tween := root.create_tween()
	tween.tween_property(fill, "scale", Vector3.ONE, time)
	tween.tween_callback(root.queue_free)
	return root
