class_name CaveHalls
extends RefCounted
## Enfeita as cavernas naturais da masmorra (DungeonLayout.caverns): colunas
## de estalactites e estalagmites, fachos de luz e, em cada uma, o que o tipo
## dela pede: cristais da cor do minério do nível, um lago, cogumelos gigantes
## ou um acampamento abandonado. Tudo sai da planta: o mesmo andar fica igual.

const MUSHROOM_LIGHT := Color("5fe3c6")
const LAKE_LIGHT := Color("6fb4e8")
const FIRE_LIGHT := Color("ffa04a")
const SHAFT_LIGHT := Color("6f86c8")

var _floor: DungeonFloor
var _layout: DungeonLayout
var _rng := RandomNumberGenerator.new()
var _parent: Node3D
var _rock: Material


func _init(p_floor: DungeonFloor) -> void:
	_floor = p_floor
	_layout = p_floor.layout
	_rng.seed = _layout.seed_value * 23 + 13
	_rock = VillageKit.rock_material(0.0, DungeonFloor.CEILING_TINT, BaseMaterial3D.CULL_BACK, false)


func build() -> void:
	_parent = Node3D.new()
	_parent.name = "Caves"
	_floor.add_child(_parent)
	for cavern in _layout.caverns:
		_spikes(cavern)
		match String(cavern["kind"]):
			"crystals":
				_crystals(cavern)
			"lake":
				_lake(cavern)
			"mushrooms":
				_mushrooms(cavern)
			"camp":
				_camp(cavern)
		if _floor.webbed:
			_floor.add_floor_web(_parent, _spot(cavern), _rng.randf_range(0.9, 1.4), _rng)
	_gallery_lights()


## Um ponto do chão da caverna, na beira (encostado na rocha) ou longe dela.
func _spot(cavern: Dictionary, by_wall := false) -> Vector3:
	var tiles: Array = cavern["tiles"]
	var best: Vector2i = cavern["center"]
	for attempt in range(12):
		var tile: Vector2i = tiles[_rng.randi_range(0, tiles.size() - 1)]
		var wall := false
		for step in DungeonLayout.DIRECTIONS:
			wall = wall or not _layout.is_floor(tile + step)
		if wall == by_wall:
			best = tile
			break
	return DungeonLayout.tile_to_world(best) + Vector3(_rng.randf_range(-0.6, 0.6), 0.0, _rng.randf_range(-0.6, 0.6))


## Estalactites no teto e, embaixo de algumas, a estalagmite que elas pingaram.
func _spikes(cavern: Dictionary) -> void:
	var count := clampi((cavern["tiles"] as Array).size() / 5, 5, 14)
	for i in range(count):
		var spot := _spot(cavern, i % 2 == 0)
		var top := _floor.rock_mass.ceiling_at(spot)
		if top < 2.7:
			continue
		var length := _rng.randf_range(0.4, minf(top - 2.1, 1.7))
		CaveDressing.stalactite(_parent, Vector3(spot.x, top + 0.15, spot.z), length, length * 0.22, _rock)
		if i % 2 == 0:
			_stalagmite(spot, _rng.randf_range(0.4, 1.3))
	var center := DungeonLayout.tile_to_world(cavern["center"])
	var height := _floor.rock_mass.ceiling_at(center)
	if height > 4.0:
		CaveDressing.light_shaft(_parent, Vector3(center.x, height + 0.2, center.z), SHAFT_LIGHT)


## Uma ponta de rocha saindo do chão; as grandes barram o caminho.
func _stalagmite(spot: Vector3, height: float) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = height * 0.26 + 0.05
	cone.height = height
	cone.radial_segments = 7
	cone.rings = 1
	var spike := _mesh(cone, _rock, spot + Vector3(0.0, height * 0.5 - 0.05, 0.0))
	spike.rotation.y = _rng.randf() * TAU
	if height > 0.8:
		_block(spot, cone.bottom_radius * 0.8, height)


## Cristais em feixes nas paredes, da cor do minério mais novo do nível.
func _crystals(cavern: Dictionary) -> void:
	var ore := _layout.newest_ore()
	var color := ore.vein_color.lightened(0.1) if ore != null else Color("9fd0ff")
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.45)
	material.roughness = 0.12
	material.metallic_specular = 0.9
	material.rim_enabled = true
	material.rim = 0.6
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.4
	for i in range(_rng.randi_range(5, 7)):
		var spot := _spot(cavern, true)
		var tall := 0.0
		for shard in range(_rng.randi_range(4, 7)):
			var prism := CylinderMesh.new()
			var height := _rng.randf_range(0.35, 1.3)
			tall = maxf(tall, height)
			prism.bottom_radius = height * 0.11 + 0.03
			prism.top_radius = 0.0 if shard % 2 == 0 else prism.bottom_radius * 0.45
			prism.height = height
			prism.radial_segments = 6
			prism.rings = 1
			var lean := Vector3(_rng.randf_range(-0.55, 0.55), _rng.randf() * TAU, _rng.randf_range(-0.55, 0.55))
			var piece := _mesh(prism, material, spot + Vector3(_rng.randf_range(-0.3, 0.3), height * 0.4, _rng.randf_range(-0.3, 0.3)))
			piece.rotation = lean
		if tall > 0.8:
			_block(spot, 0.3, tall)
		if i < 3:
			_glow(spot + Vector3(0.0, 0.9, 0.0), color, 1.1, 5.0)


## Um lago raso no meio, feito de poças que se juntam. Atrasa como as poças
## das Catacumbas.
func _lake(cavern: Dictionary) -> void:
	var center := DungeonLayout.tile_to_world(cavern["center"])
	for i in range(4):
		var offset := Vector3(_rng.randf_range(-1.6, 1.6), 0.002 * i, _rng.randf_range(-1.6, 1.6))
		_floor.add_pool(_parent, center + offset, Vector2(_rng.randf_range(3.6, 5.2), _rng.randf_range(2.8, 4.0)), _rng.randf() * TAU, i % 3)
	_glow(center + Vector3(0.0, 1.4, 0.0), LAKE_LIGHT, 1.2, 8.0)
	for i in range(3):
		CaveDressing.glow_mushrooms(_parent, _spot(cavern, true), _rng, i == 0)


## Cogumelos do tamanho de uma pessoa, com o chapéu que brilha.
func _mushrooms(cavern: Dictionary) -> void:
	var stem := CaveDressing.plain(Color("7d7a68"), 0.95)
	var cap_material := StandardMaterial3D.new()
	cap_material.albedo_color = Color("1f5a56")
	cap_material.roughness = 0.6
	cap_material.emission_enabled = true
	cap_material.emission = Color("1f7a70")
	cap_material.emission_energy_multiplier = 0.45
	# As lamelas embaixo do chapéu, de onde sai a luz.
	var gills := StandardMaterial3D.new()
	gills.albedo_color = Color("2a6a60")
	gills.emission_enabled = true
	gills.emission = MUSHROOM_LIGHT
	gills.emission_energy_multiplier = 0.45
	for i in range(_rng.randi_range(6, 9)):
		var spot := _spot(cavern, i % 3 != 0)
		var height := _rng.randf_range(0.7, 2.1)
		var stalk := CylinderMesh.new()
		stalk.bottom_radius = height * 0.09 + 0.03
		stalk.top_radius = stalk.bottom_radius * 0.6
		stalk.height = height
		stalk.radial_segments = 8
		_mesh(stalk, stem, spot + Vector3(0.0, height * 0.5, 0.0))
		var cap := SphereMesh.new()
		cap.radius = height * 0.34 + 0.1
		cap.height = cap.radius * 1.1
		cap.is_hemisphere = true
		cap.radial_segments = 20
		cap.rings = 7
		_mesh(cap, cap_material, spot + Vector3(0.0, height - 0.05, 0.0))
		var under := CylinderMesh.new()
		under.top_radius = cap.radius * 0.97
		under.bottom_radius = stalk.top_radius
		under.height = cap.radius * 0.28
		under.radial_segments = 20
		under.rings = 1
		_mesh(under, gills, spot + Vector3(0.0, height - 0.05 - under.height * 0.5, 0.0))
		_block(spot, stalk.bottom_radius, height)
		if i < 3:
			_glow(spot + Vector3(0.0, height * 0.7, 0.0), MUSHROOM_LIGHT, 1.1, 5.5)
		CaveDressing.glow_mushrooms(_parent, spot + Vector3(0.5, 0.0, 0.3), _rng, false)


## O acampamento de quem desceu antes: uma fogueira que ainda arde, caixas e
## ossos em volta.
func _camp(cavern: Dictionary) -> void:
	var center := DungeonLayout.tile_to_world(cavern["center"])
	var wood := CaveDressing.plain(Color("4a2f1c"), 0.95)
	for i in range(5):
		var angle := TAU * i / 5.0
		var stick := CylinderMesh.new()
		stick.bottom_radius = 0.055
		stick.top_radius = 0.04
		stick.height = 0.7
		stick.radial_segments = 6
		var piece := _mesh(stick, wood, center + Vector3(cos(angle), 0.0, sin(angle)) * 0.2 + Vector3(0.0, 0.2, 0.0))
		piece.rotation = Vector3(sin(angle) * -0.9, 0.0, cos(angle) * 0.9)
	for i in range(9):
		var angle := TAU * i / 9.0
		var stone := _mesh(CaveDressing.rock_blob(30 + i % 3, Color("3d3530"), Color("8a7c6c")), _rock, center + Vector3(cos(angle), 0.05, sin(angle)) * 0.62)
		stone.scale = Vector3.ONE * _rng.randf_range(0.11, 0.17)
	CaveDressing.embers(_parent, center + Vector3(0.0, 0.35, 0.0), 14)
	_glow(center + Vector3(0.0, 0.9, 0.0), FIRE_LIGHT, 2.0, 8.0)
	for piece: String in ["crates_stacked", "barrel_small_stack", "box_stacked"]:
		_floor.add_prop(piece, _spot(cavern, true), _rng.randf() * TAU)
	CaveDressing.bones(_parent, center + Vector3(1.4, 0.0, 0.5), _rng.randf() * TAU, _rng)


## Nas galerias, um tufo de cogumelos com luz de vez em quando, para o caminho
## não ficar todo no breu.
func _gallery_lights() -> void:
	var lit: Array[Vector2i] = []
	for tile: Vector2i in _layout.cave:
		if float(_layout.cave[tile]) > DungeonLayout.CAVE_LOW + 0.1 or _rng.randf() > 0.12:
			continue
		var free := true
		for other in lit:
			free = free and (other - tile).length_squared() > 30
		if not free:
			continue
		for step in DungeonLayout.DIRECTIONS:
			if not _layout.is_floor(tile + step):
				lit.append(tile)
				CaveDressing.glow_mushrooms(_parent, DungeonLayout.tile_to_world(tile) + Vector3(step.x, 0.0, step.y) * 0.45, _rng)
				break


func _mesh(mesh: Mesh, material: Material, spot: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = spot
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Some na névoa: não vale desenhar de longe.
	instance.visibility_range_end = 34.0
	_parent.add_child(instance)
	return instance


## Uma luz da caverna, sem sombra e que apaga de longe.
func _glow(spot: Vector3, color: Color, energy: float, reach: float) -> void:
	_floor.add_light(spot, color, energy, reach)


func _block(spot: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.name = "CaveProp"
	body.position = spot + Vector3(0.0, height * 0.5, 0.0)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = maxf(radius, 0.1)
	cylinder.height = height
	shape.shape = cylinder
	body.add_child(shape)
	_parent.add_child(body)
	_floor.cave_blocks.append(spot)
