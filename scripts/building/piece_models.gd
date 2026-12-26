class_name PieceModels
extends RefCounted
## O desenho de cada peça do modo de construir (PieceData.look). O modelo tem o
## meio da peça na origem, no chão, e a frente para +z; o que se pendura tem a
## parede em z = 0. Paredes do vilarejo (VillageKit) têm 3,12 m e as de pedra são
## as da taverna.

const TIMBER := Color("8a7060")
## As paredes do kit têm quase toda a grossura para dentro; isto as centraliza.
const WALL_SHIFT := 0.11
const WATER_SHADER := preload("res://scripts/world/water.gdshader")
## A altura do tampo do balcão da cozinha.
const COUNTER_TOP := 0.85
const CHAIR_SCALE := 0.8
## Do meio da mesa até as cadeiras (veja GuestGroup.SEATS).
const CHAIR_OFFSET := 1.05
## O nome do nó da folha da porta, e quanto ela gira para abrir.
const LEAF := "DoorLeaf"
const LEAF_OPEN := deg_to_rad(-100.0)


static func make(piece: PieceData) -> Node3D:
	var root := Node3D.new()
	root.name = piece.id
	match piece.look:
		"wall_grid":
			_village(root, "Wall_Plaster_WoodGrid")
		"wall_plaster":
			_village(root, "Wall_Plaster_Straight_Base")
		"wall_brick":
			_village(root, "Wall_UnevenBrick_Straight")
		"window_plaster":
			_village(root, "Wall_Plaster_Window_Wide_Flat")
			_village(root, "Window_Wide_Flat1")
			_village(root, "WindowShutters_Wide_Flat_Open")
			VillageKit.glow_windows(root)
		"window_brick":
			_village(root, "Wall_UnevenBrick_Window_Wide_Round")
			_village(root, "Window_Wide_Round1")
			VillageKit.glow_windows(root)
		"door_plaster":
			_door(root, "Wall_Plaster_Door_Round")
		"door_brick":
			_door(root, "Wall_UnevenBrick_Door_Round")
		"wall_stone":
			_dungeon(root, "wall", Vector3.ZERO, Vector3(0.5, 0.6, 0.5))
		"door_stone":
			var frame := _dungeon(root, "wall_doorway", Vector3.ZERO, Vector3(0.5, 0.6, 0.5))
			var leaf := frame.find_child("wall_doorway_door", true, false)
			if leaf != null:
				leaf.get_parent().remove_child(leaf)
				leaf.free()
		"wall_low":
			_low_wall(root)
		"floor_wood":
			_dungeon(root, "floor_wood_large", Vector3(0.0, 0.01, 0.0), Vector3(0.5, 0.4, 0.5))
		"floor_stone":
			VillageKit.place(root, VillageKit.village("Floor_UnevenBrick"), Vector3(0.0, 0.03, 0.0))
		"counter":
			_counter(root)
		"shelf":
			_shelf(root)
		"crates":
			_dungeon(root, "crates_stacked", Vector3.ZERO, Vector3.ONE * 0.4)
		"barrel":
			_dungeon(root, "barrel_large", Vector3.ZERO, Vector3.ONE * 0.46)
		"trunk":
			_dungeon(root, "trunk_large_A", Vector3.ZERO, Vector3.ONE * 0.6)
		"candles":
			_dungeon(root, "candle_triple", Vector3(-0.08, 0.0, 0.0), Vector3.ONE * 1.1)
			_light(root, Vector3(0.0, 1.25, 0.0), DungeonTavern.CANDLE_COLOR, 1.5, 5.0)
		"flowers":
			_flowers(root)
		"rug_red":
			CaveDressing.rug(root, Vector3(0.0, 0.035, 0.0), Vector2(1.8, 2.8), 0.0, Color("7a2e24"), Color("c49a4a"))
		"rug_blue":
			CaveDressing.rug(root, Vector3(0.0, 0.035, 0.0), Vector2(1.8, 2.8), 0.0, Color("2f4a5e"), Color("b9924c"))
		"banner_red":
			_dungeon(root, "banner_red", Vector3(0.0, 0.05, -0.2), Vector3(0.55, 0.6, 0.55))
		"banner_check":
			_dungeon(root, "banner_patternA_red", Vector3(0.0, 0.05, -0.2), Vector3(0.55, 0.6, 0.55))
		"torch":
			_dungeon(root, "torch_mounted", Vector3(0.0, 1.5, 0.0), Vector3.ONE * 0.6)
			_light(root, Vector3(0.0, 2.0, 0.6), DungeonTavern.TORCH_COLOR, 1.7, 6.5)
			CaveDressing.embers(root, Vector3(0.0, 1.92, 0.32))
		"candle_shelf":
			_dungeon(root, "shelf_small_candles", Vector3(0.0, 1.5, 0.0), Vector3.ONE * 0.75)
			_light(root, Vector3(0.0, 2.1, 0.5), DungeonTavern.CANDLE_COLOR, 1.2, 4.5)
		"weapons":
			_dungeon(root, "sword_shield_broken", Vector3(0.0, 1.7, 0.03), Vector3.ONE * 0.6)
		"kitchen_counter":
			VillageKit.place(root, _worn("table_long"), Vector3.ZERO, PI * 0.5, Vector3(0.42, COUNTER_TOP, 1.0))
		"sink":
			_wash_tub(root)
		"keg":
			_dungeon(root, "keg_decorated", Vector3(0.0, 0.0, 0.0), Vector3(0.5, 0.52, 0.46))
		"kettle":
			var kettle := TeaCup.kettle()
			kettle.collision_layer = 0
			root.add_child(kettle)
		"mannequin":
			_mannequin(root)
		"menu_board":
			_menu_board(root)
		"stove":
			_stove(root)
		"table_2", "table_4":
			_table(root, piece.seats)
		"yard_2", "yard_4":
			_yard_table(root, piece.seats)
		"fence":
			VillageKit.place(root, VillageKit.village("Prop_WoodenFence_Single"), Vector3.ZERO)
		"fence_gate":
			_fence_gate(root)
		"floor_path":
			VillageKit.place(root, VillageKit.nature("RockPath_Round_Wide"), Vector3(0.0, 0.0, 0.0), 0.0, 0.92)
		"lamp":
			_lamp(root)
		"bush":
			VillageKit.place(root, VillageKit.nature("Bush_Common_Flowers"), Vector3(0.0, 0.05, 0.0), 0.0, 0.5)
		_:
			push_error("Peça sem desenho: %s (%s)" % [piece.id, piece.look])
	return root


static func _village(root: Node3D, model: String) -> Node3D:
	return VillageKit.place(root, VillageKit.village(model), Vector3(0.0, 0.0, WALL_SHIFT))


static func _dungeon(root: Node3D, model: String, spot: Vector3, size: Vector3) -> Node3D:
	return VillageKit.place(root, _worn(model), spot, 0.0, size)


static func _worn(model: String) -> Node3D:
	var node := DungeonTavern._load(model)
	Weathering.apply(node)
	return node


## A folha fica aberta para dentro, encostada na parede.
static func _door(root: Node3D, wall: String) -> void:
	_village(root, wall)
	var leaf := VillageKit.place(root, VillageKit.village("Door_4_Round"), Vector3(-0.53, 0.0, WALL_SHIFT - 0.1), LEAF_OPEN)
	leaf.name = LEAF


static func _box(root: Node3D, size: Vector3, spot: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = spot
	root.add_child(node)
	return node


static func _light(root: Node3D, spot: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = spot
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.2
	root.add_child(light)
	LightFlicker.add(light, 0.12)


static func _low_wall(root: Node3D) -> void:
	var wood := VillageKit.surface_material("wood", TIMBER)
	var plank := VillageKit.surface_material("wood", Color("b09070"))
	_box(root, Vector3(2.0, 0.1, 0.24), Vector3(0.0, 0.98, 0.0), wood)
	_box(root, Vector3(2.0, 0.12, 0.16), Vector3(0.0, 0.06, 0.0), wood)
	for x in [-0.95, 0.0, 0.95]:
		_box(root, Vector3(0.12, 1.0, 0.16), Vector3(x, 0.5, 0.0), wood)
	for x in [-0.475, 0.475]:
		_box(root, Vector3(0.84, 0.84, 0.06), Vector3(x, 0.52, 0.0), plank)


## Um balcão de loja: corpo de tábuas, tampo grosso e uma balança em cima.
static func _counter(root: Node3D) -> void:
	var wood := VillageKit.surface_material("wood", TIMBER)
	var plank := VillageKit.surface_material("wood", Color("b09070"))
	_box(root, Vector3(1.84, 0.86, 0.56), Vector3(0.0, 0.43, -0.04), plank)
	_box(root, Vector3(1.94, 0.09, 0.74), Vector3(0.0, 0.9, 0.0), wood)
	for x in [-0.88, 0.0, 0.88]:
		_box(root, Vector3(0.1, 0.86, 0.06), Vector3(x, 0.43, 0.26), wood)
	var brass := CaveDressing.plain(Color("b98a3a"), 0.4, 0.7)
	_box(root, Vector3(0.22, 0.04, 0.14), Vector3(0.55, 0.965, 0.0), brass)
	_box(root, Vector3(0.03, 0.34, 0.03), Vector3(0.55, 1.13, 0.0), brass)
	_box(root, Vector3(0.46, 0.025, 0.03), Vector3(0.55, 1.29, 0.0), brass)
	for side in [-1.0, 1.0]:
		var pan := CylinderMesh.new()
		pan.top_radius = 0.09
		pan.bottom_radius = 0.05
		pan.height = 0.035
		var dish := MeshInstance3D.new()
		dish.mesh = pan
		dish.material_override = brass
		dish.position = Vector3(0.55 + side * 0.21, 1.08, 0.0)
		root.add_child(dish)
		_box(root, Vector3(0.008, 0.2, 0.008), Vector3(0.55 + side * 0.21, 1.19, 0.0), brass)


static func _shelf(root: Node3D) -> void:
	var wood := VillageKit.surface_material("wood", TIMBER)
	var plank := VillageKit.surface_material("wood", Color("b09070"))
	for x in [-0.9, 0.9]:
		_box(root, Vector3(0.08, 1.9, 0.5), Vector3(x, 0.95, -0.15), wood)
	_box(root, Vector3(1.8, 1.9, 0.04), Vector3(0.0, 0.95, -0.38), plank)
	var bottles := [Color("5a7a4a"), Color("8a4a2a"), Color("4a5a7a"), Color("a8843a")]
	for level in range(4):
		var y := 0.15 + 0.55 * level
		_box(root, Vector3(1.76, 0.05, 0.46), Vector3(0.0, y, -0.15), wood)
		if level == 3:
			continue
		for i in range(5):
			var x := -0.7 + 0.35 * i
			if (i + level) % 3 == 0:
				CaveDressing.sack(root, Vector3(x, y + 0.02, -0.12), float(i), 0.42)
			else:
				CaveDressing.bottle(root, Vector3(x, y + 0.025, -0.12), bottles[(i + level * 2) % 4], 0.26)


static func _flowers(root: Node3D) -> void:
	var clay := CaveDressing.plain(Color("a5583a"), 0.9)
	var pot := CylinderMesh.new()
	pot.top_radius = 0.24
	pot.bottom_radius = 0.16
	pot.height = 0.36
	pot.radial_segments = 14
	var vase := MeshInstance3D.new()
	vase.mesh = pot
	vase.material_override = clay
	vase.position.y = 0.18
	root.add_child(vase)
	var soil := CylinderMesh.new()
	soil.top_radius = 0.21
	soil.bottom_radius = 0.21
	soil.height = 0.02
	var earth := MeshInstance3D.new()
	earth.mesh = soil
	earth.material_override = CaveDressing.plain(Color("3a2a1c"), 1.0)
	earth.position.y = 0.36
	root.add_child(earth)
	VillageKit.place(root, VillageKit.nature("Flower_3_Group"), Vector3(0.0, 0.34, 0.0), 0.0, 0.26)
	VillageKit.place(root, VillageKit.nature("Flower_4_Group"), Vector3(0.05, 0.34, 0.03), 1.4, 0.2)


## The sink is an open wooden tub with iron hoops, full of water. While the
## waiter washes, soap foam floats on it ("Foam") and drops splash out ("SinkSplash").
static func _wash_tub(root: Node3D) -> void:
	var height := 0.72
	var radius := 0.6
	var body := Node3D.new()
	body.position = Vector3(-0.42, 0.0, 0.0)
	body.scale = Vector3(0.75, 1.0, 0.75)
	root.add_child(body)
	_box(root, Vector3(0.7, 0.55, 0.66), Vector3(0.52, 0.275, -0.05), VillageKit.surface_material("wood", TIMBER))
	_dungeon(root, "plate_stack", Vector3(0.52, 0.55, -0.05), Vector3.ONE * 0.4)

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("9a6640")
	wood.roughness = 0.9
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall := MeshInstance3D.new()
	var wall_mesh := CylinderMesh.new()
	wall_mesh.top_radius = radius
	wall_mesh.bottom_radius = radius * 0.88
	wall_mesh.height = height
	wall_mesh.radial_segments = 12
	wall_mesh.cap_top = false
	wall_mesh.material = wood
	wall.mesh = wall_mesh
	wall.position.y = height * 0.5
	body.add_child(wall)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("5d6168")
	iron.roughness = 0.5
	iron.metallic = 0.6
	for hoop_height in [0.16, height - 0.12]:
		var hoop := MeshInstance3D.new()
		var ring := TorusMesh.new()
		var hoop_radius := lerpf(radius * 0.88, radius, hoop_height / height)
		ring.inner_radius = hoop_radius - 0.01
		ring.outer_radius = hoop_radius + 0.045
		ring.rings = 12
		ring.ring_segments = 4
		ring.material = iron
		hoop.mesh = ring
		hoop.position.y = hoop_height
		body.add_child(hoop)
	var rim := MeshInstance3D.new()
	var rim_ring := TorusMesh.new()
	rim_ring.inner_radius = radius - 0.05
	rim_ring.outer_radius = radius + 0.03
	rim_ring.rings = 12
	rim_ring.ring_segments = 4
	var rim_wood := wood.duplicate() as StandardMaterial3D
	rim_wood.albedo_color = Color("7a4e30")
	rim_ring.material = rim_wood
	rim.mesh = rim_ring
	rim.position.y = height
	body.add_child(rim)

	var water := MeshInstance3D.new()
	water.name = "SinkWater"
	var surface := PlaneMesh.new()
	surface.size = Vector2.ONE * (radius - 0.03) * 2.0
	water.mesh = surface
	var ripples := ShaderMaterial.new()
	ripples.shader = WATER_SHADER
	water.material_override = ripples
	water.position.y = height - 0.1
	body.add_child(water)

	# Espuma: alguns montinhos brancos que só aparecem enquanto ele lava.
	var foam_material := StandardMaterial3D.new()
	foam_material.albedo_color = Color("f4f8fb")
	foam_material.roughness = 0.8
	var foam := Node3D.new()
	foam.name = "Foam"
	foam.position.y = water.position.y
	foam.visible = false
	body.add_child(foam)
	for index in range(6):
		var blob := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.09 + 0.03 * float(index % 3)
		ball.height = ball.radius * 1.2
		ball.radial_segments = 8
		ball.rings = 4
		ball.material = foam_material
		blob.mesh = ball
		var angle := TAU * float(index) / 6.0
		var distance := 0.18 + 0.12 * float(index % 2)
		blob.position = Vector3(cos(angle) * distance, 0.02, sin(angle) * distance)
		foam.add_child(blob)

	var splash := CPUParticles3D.new()
	splash.name = "SinkSplash"
	splash.position = Vector3(0.0, height, 0.0)
	splash.emitting = false
	splash.amount = 10
	splash.lifetime = 0.5
	splash.direction = Vector3.UP
	splash.spread = 30.0
	splash.initial_velocity_min = 1.4
	splash.initial_velocity_max = 2.0
	splash.gravity = Vector3(0.0, -9.8, 0.0)
	splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	splash.emission_sphere_radius = 0.25
	var drop := SphereMesh.new()
	drop.radius = 0.045
	drop.height = 0.09
	drop.radial_segments = 6
	drop.rings = 3
	var drop_material := StandardMaterial3D.new()
	drop_material.albedo_color = Color("8fd3e3")
	drop.material = drop_material
	splash.mesh = drop
	body.add_child(splash)


## O manequim: um boneco de madeira de braços abertos num poste.
static func _mannequin(root: Node3D) -> void:
	var wood := CaveDressing.plain(Color(0.62, 0.43, 0.26), 0.9)
	var dark := CaveDressing.plain(Color(0.36, 0.22, 0.12), 0.9)
	var base := CylinderMesh.new()
	base.top_radius = 0.32
	base.bottom_radius = 0.38
	base.height = 0.1
	var base_instance := MeshInstance3D.new()
	base_instance.mesh = base
	base_instance.position.y = 0.05
	base_instance.material_override = dark
	root.add_child(base_instance)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.04
	pole.bottom_radius = 0.05
	pole.height = 0.7
	var pole_instance := MeshInstance3D.new()
	pole_instance.mesh = pole
	pole_instance.position.y = 0.4
	pole_instance.material_override = dark
	root.add_child(pole_instance)
	# O boneco é o mesmo do garçom, sem animação (de braços abertos) e todo
	# de madeira.
	var scene := load(GuestGroup.CHARACTER_DIR + "Knight.glb") as PackedScene
	if scene == null:
		return
	var dummy := scene.instantiate() as Node3D
	dummy.scale = Vector3.ONE * 0.55
	dummy.position.y = 0.32
	root.add_child(dummy)
	var empty: Array[ArmorData] = []
	ArmorLook.apply(dummy, empty, false)
	for mesh in dummy.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = wood
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 1.9, 0.9)
	lamp.light_color = DungeonTavern.CANDLE_COLOR
	lamp.light_energy = 0.8
	lamp.omni_range = 2.6
	root.add_child(lamp)


## A lousa: um quadro escuro com moldura de madeira e riscos de giz.
static func _menu_board(root: Node3D) -> void:
	for part in [
		[Vector3(1.5, 1.1, 0.06), Vector3(0.0, 1.55, 0.04), Color(0.42, 0.26, 0.15)],
		[Vector3(1.3, 0.9, 0.02), Vector3(0.0, 1.55, 0.075), Color(0.12, 0.2, 0.16)],
		[Vector3(0.9, 0.05, 0.01), Vector3(0.0, 1.77, 0.09), Color(0.9, 0.9, 0.85)],
		[Vector3(0.75, 0.05, 0.01), Vector3(-0.05, 1.55, 0.09), Color(0.9, 0.9, 0.85)],
		[Vector3(0.6, 0.05, 0.01), Vector3(-0.1, 1.33, 0.09), Color(0.9, 0.9, 0.85)],
	]:
		_box(root, part[0], part[1], CaveDressing.plain(part[2], 0.9))


## Uma mesa do salão, com vela, tapete e cadeiras: quadrada com toalha (quatro
## lugares) ou mesinha simples (dois).
static func _table(root: Node3D, seats: int) -> void:
	var big := seats >= 4
	_dungeon(root, "table_medium_tablecloth" if big else "table_small", Vector3.ZERO, Vector3(0.65, Table.TOP, 0.65) if big else Vector3(1.0, Table.TOP, 1.0))
	for spot in _seat_spots(seats):
		# A cadeira do KayKit olha para -X; um quarto de volta a mais a vira para a mesa.
		VillageKit.place(root, _worn("chair"), spot, atan2(-spot.x, -spot.z) + PI * 0.5, Vector3.ONE * CHAIR_SCALE)
	DungeonTavern.add_table_candle(root, Vector3(0.0, Table.TOP, 0.0), big)
	DungeonTavern.add_table_rug(root, big, seats / 2)


static func _seat_spots(seats: int) -> Array[Vector3]:
	var list: Array[Vector3] = [Vector3(0.0, 0.0, -CHAIR_OFFSET), Vector3(0.0, 0.0, CHAIR_OFFSET)]
	if seats >= 4:
		list.append_array([Vector3(-CHAIR_OFFSET, 0.0, 0.0), Vector3(CHAIR_OFFSET, 0.0, 0.0)])
	return list


## A mesa de quintal: uma fatia de tronco num pé grosso, com tocos no lugar das cadeiras.
static func _yard_table(root: Node3D, seats: int) -> void:
	var bark := VillageKit.surface_material("wood", Color("7a5c44"))
	var cut := VillageKit.surface_material("wood", Color("c8a27a"))
	var radius := 0.68 if seats >= 4 else 0.5
	_disc(root, radius, 0.1, Vector3(0.0, Table.TOP - 0.05, 0.0), cut)
	_disc(root, radius + 0.03, 0.07, Vector3(0.0, Table.TOP - 0.07, 0.0), bark)
	_disc(root, 0.2, Table.TOP - 0.1, Vector3(0.0, (Table.TOP - 0.1) * 0.5, 0.0), bark)
	for spot in _seat_spots(seats):
		_disc(root, 0.25, 0.46, spot + Vector3(0.0, 0.23, 0.0), bark)
		_disc(root, 0.22, 0.03, spot + Vector3(0.0, 0.475, 0.0), cut)
	DungeonTavern.add_table_candle(root, Vector3(0.0, Table.TOP, 0.0), seats >= 4)


static func _disc(root: Node3D, radius: float, height: float, spot: Vector3, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.04
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = spot
	root.add_child(node)


## A passagem da cerca: dois mourões e um pedaço de ripa de cada lado.
static func _fence_gate(root: Node3D) -> void:
	var wood := VillageKit.surface_material("wood", Color("b09070"))
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(0.14, 1.1, 0.14), Vector3(side * 0.6, 0.55, 0.0), wood)
		for y: float in [0.35, 0.66]:
			_box(root, Vector3(0.44, 0.1, 0.05), Vector3(side * 0.8, y, 0.0), wood)


## Um poste de lampião, como os das ruas do vilarejo.
static func _lamp(root: Node3D) -> void:
	var iron := CaveDressing.plain(Color("2b2622"), 0.6)
	var glass := CaveDressing.plain(Village.LAMP_COLOR, 0.4)
	glass.emission_enabled = true
	glass.emission = Village.LAMP_COLOR
	glass.emission_energy_multiplier = 2.4
	_box(root, Vector3(0.28, 0.26, 0.28), Vector3(0.0, 0.13, 0.0), VillageKit.surface_material("stone", Color("a8a098")))
	_disc(root, 0.05, 2.2, Vector3(0.0, 1.3, 0.0), iron)
	_box(root, Vector3(0.22, 0.28, 0.22), Vector3(0.0, 2.5, 0.0), glass)
	_box(root, Vector3(0.3, 0.06, 0.3), Vector3(0.0, 2.67, 0.0), iron)
	_light(root, Vector3(0.0, 2.35, 0.0), Village.LAMP_COLOR, 1.6, 7.0)


## Não há fogão nos modelos: um fogão de tijolos com a boca acesa, chapa de
## ferro, chaminé e um caldeirão em cima.
static func _stove(root: Node3D) -> void:
	var brick := CaveDressing.plain(Color("8a4a32"), 0.85)
	var iron := CaveDressing.plain(Color("2b2b30"), 0.85)
	var ember := CaveDressing.plain(Color("ff7a2a"), 0.85)
	ember.emission_enabled = true
	ember.emission = Color("ff6a1a")
	ember.emission_energy_multiplier = 2.5
	_box(root, Vector3(1.4, 0.8, 0.9), Vector3(0.0, 0.4, 0.0), brick)
	_box(root, Vector3(1.5, 0.06, 1.0), Vector3(0.0, 0.83, 0.0), iron)
	_box(root, Vector3(0.6, 0.32, 0.04), Vector3(-0.25, 0.32, 0.46), iron)
	_box(root, Vector3(0.5, 0.22, 0.03), Vector3(-0.25, 0.3, 0.475), ember)
	_box(root, Vector3(0.22, 2.3, 0.22), Vector3(0.5, 2.0, -0.25), iron)
	var pot := MeshInstance3D.new()
	var pot_mesh := CylinderMesh.new()
	pot_mesh.top_radius = 0.24
	pot_mesh.bottom_radius = 0.2
	pot_mesh.height = 0.3
	pot.mesh = pot_mesh
	pot.material_override = iron
	pot.position = Vector3(-0.2, 1.01, 0.0)
	root.add_child(pot)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ff8a3a")
	glow.light_energy = 1.5
	glow.omni_range = 1.6
	glow.position = Vector3(-0.25, 0.3, 0.8)
	root.add_child(glow)
