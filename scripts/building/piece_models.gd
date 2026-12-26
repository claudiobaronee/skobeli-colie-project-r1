class_name PieceModels
extends RefCounted
## O desenho de cada peça do modo de construir (PieceData.look). O modelo tem o
## meio da peça na origem, no chão, e a frente para +z; o que se pendura tem a
## parede em z = 0. Paredes do vilarejo (VillageKit) têm 3,12 m e as de pedra são
## as da taverna.

const TIMBER := Color("8a7060")
## As paredes do kit têm quase toda a grossura para dentro; isto as centraliza.
const WALL_SHIFT := 0.11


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
		_:
			push_error("Peça sem desenho: %s (%s)" % [piece.id, piece.look])
	return root


static func _village(root: Node3D, model: String) -> Node3D:
	return VillageKit.place(root, VillageKit.village(model), Vector3(0.0, 0.0, WALL_SHIFT))


static func _dungeon(root: Node3D, model: String, spot: Vector3, size: Vector3) -> Node3D:
	var node := DungeonTavern._load(model)
	Weathering.apply(node)
	return VillageKit.place(root, node, spot, 0.0, size)


## A folha fica aberta para dentro, encostada na parede.
static func _door(root: Node3D, wall: String) -> void:
	_village(root, wall)
	VillageKit.place(root, VillageKit.village("Door_4_Round"), Vector3(-0.53, 0.0, WALL_SHIFT - 0.1), deg_to_rad(100.0))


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
