class_name DungeonFloor
extends Node3D
## Monta um andar da masmorra a partir da planta (DungeonLayout) com as peças
## do KayKit Dungeon Remastered (CC0): chão de pedra, paredes com colisão,
## pilares nos cantos, tochas, entulho e barris. Põe a escada de volta para a
## taverna na sala de entrada e o baú na sala mais funda.
##
## As peças são de 4 m e entram com metade do tamanho, como na taverna.
##
## O andar fica dentro da rocha: um teto de pedra na altura das paredes (só
## aparece visto de baixo, então some sozinho quando a câmera está acima
## dele) e, por cima das paredes, rocha bruta no lugar do vazio preto.

const SCALE := DungeonTavern.TILE_SCALE
const WALL_HEIGHT_SCALE := DungeonTavern.WALL_HEIGHT_SCALE
const WALL_HEIGHT := 4.0 * WALL_HEIGHT_SCALE
const WALL_THICKNESS := 0.5
const TORCH_COLOR := DungeonTavern.TORCH_COLOR

var layout: DungeonLayout
## Onde fica a escada para a taverna (o pé dela).
var stairs_spot := Vector3.ZERO
## Para onde o explorador olha ao chegar (para dentro da sala de entrada).
var arrival_spot := Vector3.ZERO
var chest_spot := Vector3.ZERO
var chest_lid: Node3D
## Catacumbas alagadas: poças grandes pelo chão, que deixam o explorador mais
## lento (in_water), e a luz das salas azul-esverdeada.
var flooded := false
## As poças que atrasam: {"center": Vector3, "size": Vector2, "yaw": float}.
var water: Array[Dictionary] = []
const WATER_LIGHT := Color("7fd6c8")
## Altura da água acima do chão (o ladrilho tem 2,5 cm).
const WATER_HEIGHT := 0.03
## A pedra de esconder fica a esta distância do rogue, do lado da porta.
const HIDE_GAP := 1.1
## Os cantos com caixas, barris ou pedras, e os ladrilhos em volta deles.
var _props := {}
var _taken := {}
## Onde já agacha um rogue.
var _hiding_tiles: Array[Vector2i] = []
## Os blocos de rocha por minerar (um por ladrilho de layout.rock).
var rocks: Array[MineableRock] = []
## Os baús pequenos dos bolsões escondidos: {"spot": Vector3, "lid": Node3D, "opened": bool}.
var caches: Array[Dictionary] = []


func _init(p_layout: DungeonLayout, p_flooded := false) -> void:
	name = "DungeonFloor"
	layout = p_layout
	flooded = p_flooded


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_tiles()
	_build_walls()
	_build_rock()
	_build_mineable_rocks()
	_build_pockets()
	for index in range(layout.rooms.size()):
		_dress_room(index)
	_build_stairs()
	_build_chest()
	_build_details()
	if flooded:
		_build_water()
	Weathering.apply(self)
	var grade := ScreenGrade.new()
	if flooded:
		grade.shadow_tint = Vector3(0.72, 1.0, 1.08)
		grade.light_tint = Vector3(0.8, 1.04, 1.02)
	add_child(grade)


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("0e0d1a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("3f9a94") if flooded else Color("4a5888")
	# Escuro entre as tochas, para a tocha do explorador pesar (nas
	# Catacumbas, um pouco mais de luz ambiente, que é azul-esverdeada).
	environment.ambient_light_energy = 0.45 if flooded else 0.2
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	# O fundo some numa névoa azul-escura, não num preto chapado.
	environment.fog_light_color = Color("0f2224") if flooded else Color("121022")
	environment.fog_depth_begin = 9.0
	environment.fog_depth_end = 28.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 0.9
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.1
	environment.adjustment_saturation = 0.92
	CaveDressing.refine_environment(environment, Color("5fb3a8") if flooded else Color("6f8a86"), 0.04 if flooded else 0.02)
	world.environment = environment
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-60.0, -35.0, 0.0)
	moon.light_color = Color("6fc8c0") if flooded else Color("7f90c8")
	moon.light_energy = 0.22
	moon.shadow_enabled = true
	add_child(moon)


## Um chão de colisão só, por baixo do andar todo.
func _build_ground() -> void:
	var span := Vector2(DungeonLayout.GRID * DungeonLayout.CELL) * DungeonLayout.TILE
	var ground := StaticBody3D.new()
	ground.name = "GroundCollider"
	add_child(ground)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(span.x + 8.0, 0.2, span.y + 8.0)
	shape.shape = box
	shape.position = Vector3(span.x * 0.5, -0.1, span.y * 0.5)
	ground.add_child(shape)


func _build_tiles() -> void:
	for tile: Vector2i in layout.floor_tiles:
		var variant := absi(tile.x * 7 + tile.y * 13) % 9
		var piece := "floor_tile_large"
		if variant == 0:
			piece = "floor_tile_large_rocks"
		elif variant == 4 and not _is_corridor(tile):
			piece = "floor_tile_big_grate"
		var model := _model(piece, DungeonLayout.tile_to_world(tile), 0.0, Vector3.ONE * SCALE)
		if piece == "floor_tile_big_grate":
			model.position.y = 0.01


## O teto de pedra sobre o chão (face para baixo) e a rocha por cima das
## paredes, em volta do andar todo (face para cima, com calombos que crescem
## longe das paredes).
const ROCK_MARGIN := 6


func _build_rock() -> void:
	var rock_noise := CaveDressing.noise(layout.seed_value)
	var tile := DungeonLayout.TILE
	var origin := func(cell: Vector2i) -> Vector2:
		return Vector2(cell.x * tile, cell.y * tile)
	var ceiling := MeshInstance3D.new()
	ceiling.name = "StoneCeiling"
	ceiling.mesh = CaveDressing.tile_surface(layout.floor_tiles.keys(), tile, origin, func(_x: float, _z: float) -> float: return WALL_HEIGHT, rock_noise, true, 1)
	ceiling.material_override = CaveDressing.rock_material(BaseMaterial3D.CULL_BACK)
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ceiling)

	var outside: Array = []
	var span := DungeonLayout.GRID * DungeonLayout.CELL
	for x in range(-ROCK_MARGIN, span.x + ROCK_MARGIN):
		for y in range(-ROCK_MARGIN, span.y + ROCK_MARGIN):
			if not layout.is_floor(Vector2i(x, y)):
				outside.append(Vector2i(x, y))
	var height := func(x: float, z: float) -> float:
		# Encostado num ladrilho de chão, fica rente ao alto da parede.
		for offset in [Vector2(-0.01, -0.01), Vector2(0.01, -0.01), Vector2(-0.01, 0.01), Vector2(0.01, 0.01)]:
			if layout.is_floor(DungeonLayout.world_to_tile(Vector3(x + offset.x, 0.0, z + offset.y))):
				return WALL_HEIGHT + 0.04
		return WALL_HEIGHT + 0.08 + (rock_noise.get_noise_2d(x * 2.0, z * 2.0) * 0.5 + 0.5) * 0.5
	var rock := MeshInstance3D.new()
	rock.name = "RockAbove"
	rock.mesh = CaveDressing.tile_surface(outside, tile, origin, height, rock_noise, false, 2)
	var rock_material := CaveDressing.rock_material(BaseMaterial3D.CULL_BACK)
	# Mais escura que a abóbada da taverna: por cima das paredes, quase breu.
	rock_material.albedo_color = Color(0.42, 0.42, 0.46)
	rock.material_override = rock_material
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rock)
	# Só a câmera esbarra na rocha (na camada das paredes): ela não entra na
	# pedra nem fica com a rocha colada na lente.
	var rock_body := StaticBody3D.new()
	rock_body.name = "RockCameraCollider"
	rock_body.collision_layer = DungeonTavern.WALL_LAYER
	rock_body.collision_mask = 0
	add_child(rock_body)
	var rock_shape := CollisionShape3D.new()
	rock_shape.shape = rock.mesh.create_trimesh_shape()
	rock_body.add_child(rock_shape)


## Parede em toda borda de ladrilho com chão de um lado e nada do outro, e um
## pilar em cada canto que fica para fora (onde duas paredes se encontram).
func _build_walls() -> void:
	var pillars := {}
	for tile: Vector2i in layout.floor_tiles:
		var center := DungeonLayout.tile_to_world(tile)
		for step in DungeonLayout.DIRECTIONS:
			if layout.is_floor(tile + step):
				continue
			var offset := Vector3(step.x, 0.0, step.y) * (DungeonLayout.TILE * 0.5 + WALL_THICKNESS * 0.5)
			var pieces := ["wall", "wall", "wall_cracked", "wall", "wall_arched", "wall", "wall_shelves", "wall"]
			var piece: String = "wall" if _is_corridor(tile) else pieces[absi(tile.x * 5 + tile.y * 3 + step.x) % pieces.size()]
			_wall(piece, center + offset, _wall_yaw(step))
		for corner in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			if layout.is_floor(tile + Vector2i(corner.x, 0)) or layout.is_floor(tile + Vector2i(0, corner.y)):
				continue
			var spot := center + Vector3(corner.x, 0.0, corner.y) * (DungeonLayout.TILE * 0.5 + WALL_THICKNESS * 0.5)
			var key := Vector2i(roundi(spot.x * 4.0), roundi(spot.z * 4.0))
			if not pillars.has(key):
				pillars[key] = true
				_model("pillar", spot, 0.0, Vector3(0.42, WALL_HEIGHT_SCALE * 1.04, 0.42), DungeonTavern.WALL_LAYER | 1)


## A parede olha para dentro do ladrilho (o mesmo giro das paredes da taverna).
func _wall_yaw(step: Vector2i) -> float:
	if step == Vector2i.UP:
		return 0.0
	if step == Vector2i.DOWN:
		return PI
	if step == Vector2i.LEFT:
		return PI * 0.5
	return -PI * 0.5


func _wall(piece: String, position: Vector3, yaw: float) -> void:
	_model(piece, position, yaw, Vector3(SCALE, WALL_HEIGHT_SCALE, SCALE))
	var body := StaticBody3D.new()
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.position = position
	body.rotation.y = yaw
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(DungeonLayout.TILE, WALL_HEIGHT, WALL_THICKNESS)
	shape.shape = box
	shape.position.y = WALL_HEIGHT * 0.5
	body.add_child(shape)


func _is_corridor(tile: Vector2i) -> bool:
	if layout.in_pocket(tile):
		return false
	for room in layout.rooms:
		if (room["rect"] as Rect2i).has_point(tile):
			return false
	return true


## Luz no meio da sala, duas tochas na parede de cima e alguns objetos nos
## cantos. Tudo depende só da planta, então o mesmo andar sai igual.
func _dress_room(index: int) -> void:
	var room := layout.rooms[index]
	var rect: Rect2i = room["rect"]
	var center := layout.room_center(index)
	var size := float(maxi(rect.size.x, rect.size.y)) * DungeonLayout.TILE
	var room_light := WATER_LIGHT if flooded else TORCH_COLOR
	_light(center + Vector3(0.0, 2.8, 0.0), room_light, 1.6 if room["kind"] == "entrance" else 1.3, size * 0.9)
	# Tochas nas paredes de cima e de baixo, onde não há corredor.
	for row in [rect.position.y, rect.end.y - 1]:
		var outward := -1 if row == rect.position.y else 1
		for column in [rect.position.x + 1, rect.end.x - 2]:
			var tile := Vector2i(column, row)
			if layout.is_floor(tile + Vector2i(0, outward)):
				continue
			var wall_point := DungeonLayout.tile_to_world(tile) + Vector3(0.0, 1.5, outward * (DungeonLayout.TILE * 0.5 - 0.05))
			_torch(wall_point, 0.0 if outward < 0 else PI)
	if room["kind"] == "entrance":
		return
	var props := ["barrel_small", "crates_stacked", "rubble_half", "barrel_small_stack", "rubble_large", "box_stacked"]
	var corners := [
		Vector2i(rect.position.x, rect.position.y), Vector2i(rect.end.x - 1, rect.position.y),
		Vector2i(rect.position.x, rect.end.y - 1), Vector2i(rect.end.x - 1, rect.end.y - 1),
	]
	var seed_index := absi(layout.seed_value + index * 31)
	for i in range(2):
		var corner: Vector2i = corners[(seed_index + i * 3) % corners.size()]
		if _touches_corridor(corner):
			continue
		var piece: String = props[(seed_index / 3 + i) % props.size()]
		var inward := (Vector3(layout.room_center(index)) - DungeonLayout.tile_to_world(corner)).normalized() * 0.35
		var rock := DungeonTavern.is_big_rock(piece)
		var model := _model(piece, DungeonLayout.tile_to_world(corner) - inward * 0.6, float(seed_index % 7) * 0.5, Vector3.ONE * 0.5, 0 if rock else 1)
		if rock:
			DungeonTavern.rock_collider(self, model)
		# O canto e os ladrilhos ao lado dele (a pedra grande passa do canto).
		_props[corner] = true
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				_taken[corner + Vector2i(dx, dy)] = true


## Põe uma pedra grande na sala `index` para um rogue se esconder atrás e
## devolve {"spot": onde ele agacha, "rock": o corpo da pedra, "watch": a
## porta que ele vigia}; vazio se a sala não tem lugar. O lugar é o mais
## longe das portas, fora dos cantos com caixas, da linha das portas (por
## onde se cruza a sala) e das outras pedras de esconder.
func add_hiding_rock(index: int) -> Dictionary:
	var rect: Rect2i = layout.rooms[index]["rect"]
	var center := layout.room_center_tile(index)
	var doors := _door_tiles(rect)
	var best := Vector2i.ZERO
	var best_score := -1.0
	# Sala pequena e cheia: cada volta deixa uma regra de lado (primeiro o
	# espaço entre rogues, depois a volta dos cantos, depois a das portas).
	for strictness in [3, 2, 1, 0]:
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var tile := Vector2i(x, y)
				if tile.x == center.x or tile.y == center.y or _props.has(tile) or _hiding_tiles.has(tile):
					continue
				if strictness >= 3 and _near_hiding_rock(tile):
					continue
				if strictness >= 2 and _taken.has(tile):
					continue
				var score := 99.0
				for door: Vector2i in doors:
					score = minf(score, Vector2(tile - door).length())
				if strictness >= 1 and score <= 1.5:
					continue
				if score > best_score:
					best_score = score
					best = tile
		if best_score >= 0.0:
			break
	if best_score < 0.0:
		return {}
	var spot := DungeonLayout.tile_to_world(best)
	var watch := layout.room_center(index)
	var nearest := INF
	for door: Vector2i in doors:
		var door_point := DungeonLayout.tile_to_world(door)
		if door_point.distance_to(spot) < nearest:
			nearest = door_point.distance_to(spot)
			watch = door_point
	var toward := watch - spot
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else Vector3.FORWARD
	# A pedra de frente para a porta, com o lado comprido atravessado.
	var model := _model("rubble_half", spot + toward * HIDE_GAP, atan2(toward.x, toward.z), Vector3.ONE * 0.5)
	var body := DungeonTavern.rock_collider(self, model)
	body.name = "HidingRock"
	_hiding_tiles.append(best)
	return {"spot": spot, "rock": body, "watch": watch}


func _near_hiding_rock(tile: Vector2i) -> bool:
	for other in _hiding_tiles:
		if absi(other.x - tile.x) <= 1 and absi(other.y - tile.y) <= 1:
			return true
	return false


## Os ladrilhos da borda da sala por onde entra um corredor.
func _door_tiles(rect: Rect2i) -> Array[Vector2i]:
	var doors: Array[Vector2i] = []
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var tile := Vector2i(x, y)
			for step in DungeonLayout.DIRECTIONS:
				if not rect.has_point(tile + step) and layout.is_floor(tile + step):
					doors.append(tile)
					break
	return doors


func _touches_corridor(tile: Vector2i) -> bool:
	for step in DungeonLayout.DIRECTIONS:
		var next := tile + step
		if layout.is_floor(next) and _is_corridor(next):
			return true
	return false


## A escada de volta: uma escada de mão de madeira encostada na parede da
## esquerda da sala de entrada, subindo para a luz da taverna.
func _build_stairs() -> void:
	var rect: Rect2i = layout.rooms[layout.entrance]["rect"]
	var row := layout.room_center_tile(layout.entrance).y
	var wall_tile := Vector2i(rect.position.x, row)
	var wall_x := DungeonLayout.tile_to_world(wall_tile).x - DungeonLayout.TILE * 0.5
	stairs_spot = Vector3(wall_x + 0.9, 0.0, DungeonLayout.tile_to_world(wall_tile).z)
	arrival_spot = stairs_spot + Vector3(3.4, 0.0, 0.0)
	var ladder := Node3D.new()
	ladder.name = "Ladder"
	ladder.position = Vector3(wall_x + 0.62, 0.0, stairs_spot.z)
	ladder.rotation.z = deg_to_rad(12.0)
	add_child(ladder)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("7a4a2a")
	wood.roughness = 0.9
	for side in [-0.32, 0.32]:
		_box(ladder, Vector3(0.09, 4.2, 0.09), Vector3(0.0, 2.1, side), wood)
	var rung := 0.3
	while rung < 4.0:
		_box(ladder, Vector3(0.07, 0.06, 0.7), Vector3(0.0, rung, 0.0), wood)
		rung += 0.36
	# A luz quente da taverna descendo pela abertura.
	var spot := SpotLight3D.new()
	spot.position = Vector3(wall_x + 0.6, 5.5, stairs_spot.z)
	spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	spot.light_color = Color("ffcf8a")
	spot.light_energy = 6.0
	spot.spot_range = 8.0
	spot.spot_angle = 26.0
	add_child(spot)
	_light(stairs_spot + Vector3(0.6, 1.0, 0.0), Color("ffc27a"), 0.8, 3.5)
	_model("candle_triple", stairs_spot + Vector3(0.2, 0.0, 1.1), 0.0, Vector3.ONE * 0.5)


## O baú da sala mais funda, com uma luz dourada.
func _build_chest() -> void:
	chest_spot = layout.room_center(layout.treasure)
	var chest := _model("chest", chest_spot, 0.0, Vector3.ONE * 0.6, 1)
	for node in chest.find_children("*", "Node3D", true, false):
		if String(node.name) == "chest_lid":
			chest_lid = node
	_model("coin_stack_large", chest_spot + Vector3(1.0, 0.0, 0.5), 0.6, Vector3.ONE * 0.5)
	_light(chest_spot + Vector3(0.0, 1.6, 0.0), Color("ffd27a"), 1.3, 4.0)


## As poças das Catacumbas: duas ou três grandes em cada sala (menos na de
## entrada) e algumas nos corredores. Cada uma entra em `water`.
func _build_water() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 13 + 5
	var pools := Node3D.new()
	pools.name = "Water"
	add_child(pools)
	for index in range(layout.rooms.size()):
		var room := layout.rooms[index]
		if room["kind"] == "entrance":
			continue
		var rect: Rect2i = room["rect"]
		var inner := Rect2(Vector2(rect.position) * DungeonLayout.TILE + Vector2.ONE, Vector2(rect.size) * DungeonLayout.TILE - Vector2.ONE * 2.0)
		for i in range(rng.randi_range(2, 3)):
			var spot := Vector3(rng.randf_range(inner.position.x, inner.end.x), 0.0, rng.randf_range(inner.position.y, inner.end.y))
			_add_pool(pools, spot, Vector2(rng.randf_range(2.0, 3.4), rng.randf_range(1.6, 2.6)), rng.randf() * TAU, i % 3)
	for tile: Vector2i in layout.floor_tiles:
		if _is_corridor(tile) and rng.randf() < 0.2:
			_add_pool(pools, DungeonLayout.tile_to_world(tile), Vector2(1.8, 1.4), rng.randf() * TAU, 1)


func _add_pool(parent: Node3D, spot: Vector3, size: Vector2, yaw: float, variant: int) -> void:
	# O ladrilho do chão tem 2,5 cm de altura: a água fica por cima dele.
	var pool := CaveDressing.puddle(parent, spot + Vector3(0.0, WATER_HEIGHT, 0.0), size, yaw, variant)
	var material := pool.material_override as StandardMaterial3D
	if material != null:
		material.albedo_color = Color(0.14, 0.42, 0.44, 0.92)
		material.emission_enabled = true
		material.emission = Color(0.06, 0.22, 0.24)
	water.append({"center": spot, "size": size, "yaw": yaw})


## Se o ponto está numa poça das Catacumbas. A mancha da poça não enche o
## retângulo; conta a elipse dentro dele, um pouco menor.
func in_water(point: Vector3) -> bool:
	for pool in water:
		var offset: Vector3 = point - pool["center"]
		var local := Vector2(offset.x, offset.z).rotated(float(pool["yaw"]))
		var half: Vector2 = pool["size"] * 0.5 * 0.8
		if pow(local.x / half.x, 2.0) + pow(local.y / half.y, 2.0) <= 1.0:
			return true
	return false


func _torch(position: Vector3, yaw: float) -> void:
	_model("torch_mounted", position, yaw, Vector3.ONE * 0.6)
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	# Nas Catacumbas as tochas queimam com uma chama fria.
	_light(position + forward * 0.6 + Vector3(0.0, 0.5, 0.0), TORCH_COLOR.lerp(WATER_LIGHT, 0.6) if flooded else TORCH_COLOR, 1.5, 6.0)
	CaveDressing.embers(self, position + forward * 0.32 + Vector3(0.0, 0.42, 0.0))


func _light(position: Vector3, color: Color, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	add_child(light)
	LightFlicker.add(light, 0.14)


func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = position
	piece.material_override = material
	parent.add_child(piece)


## Um modelo do KayKit; com `layer`, ganha uma caixa de colisão do tamanho
## do que mostra.
func _model(piece: String, position: Vector3, yaw: float, model_scale: Vector3, layer := 0) -> Node3D:
	var model := DungeonTavern._load(piece)
	model.position = position
	model.rotation.y = yaw
	model.scale = model_scale
	add_child(model)
	if layer != 0:
		var bounds := DungeonTavern.mesh_bounds(model)
		var body := StaticBody3D.new()
		body.collision_layer = layer
		body.position = position
		body.rotation.y = yaw
		add_child(body)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = bounds.size
		shape.shape = box
		shape.position = bounds.get_center()
		body.add_child(shape)
	return model


## Detalhes postos à mão, sem colisão: ossos, poças e manchas de umidade no
## chão, musgo e correntes nas paredes, cogumelos que brilham nos cantos das
## salas. Tudo pequeno, para não atrapalhar a luta nem o caminho.
func _build_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 7 + 3
	var details := Node3D.new()
	details.name = "Details"
	add_child(details)
	var half := DungeonLayout.TILE * 0.5
	for index in range(layout.rooms.size()):
		var room := layout.rooms[index]
		var rect: Rect2i = room["rect"]
		var inner := Rect2(Vector2(rect.position) * DungeonLayout.TILE + Vector2.ONE * 0.6, Vector2(rect.size) * DungeonLayout.TILE - Vector2.ONE * 1.2)
		var random_spot := func() -> Vector3:
			return Vector3(rng.randf_range(inner.position.x, inner.end.x), 0.0, rng.randf_range(inner.position.y, inner.end.y))
		# Umidade escura e um pouco de musgo no chão.
		for i in range(4):
			var moss := rng.randf() < 0.35
			CaveDressing.stain(details, random_spot.call(), Vector2.ONE * rng.randf_range(0.8, 2.2),
					Color(0.12, 0.22, 0.1, 0.5) if moss else Color(0.03, 0.04, 0.05, 0.45), Vector3.UP, i % 3, rng.randf() * TAU)
		if room["kind"] != "entrance":
			for i in range(rng.randi_range(1, 2)):
				CaveDressing.bones(details, random_spot.call(), rng.randf() * TAU, rng)
		if rng.randf() < 0.7:
			CaveDressing.puddle(details, random_spot.call(), Vector2(rng.randf_range(0.7, 1.4), rng.randf_range(0.5, 1.0)), rng.randf() * TAU, index % 3)
		# Musgo subindo do pé das paredes de cima e de baixo.
		for row in [rect.position.y, rect.end.y - 1]:
			var outward := -1 if row == rect.position.y else 1
			for column in range(rect.position.x, rect.end.x):
				var tile := Vector2i(column, row)
				if layout.is_floor(tile + Vector2i(0, outward)) or rng.randf() > 0.35:
					continue
				var wall := DungeonLayout.tile_to_world(tile) + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.2, 0.7), outward * (half - 0.02))
				CaveDressing.stain(details, wall, Vector2(rng.randf_range(0.8, 1.6), rng.randf_range(0.6, 1.2)),
						Color(0.16, 0.3, 0.13, 0.6), Vector3(0.0, 0.0, -outward), column % 3)
		# Uma corrente numa parede lateral sem passagem.
		var chain_tile := Vector2i(rect.position.x, rect.position.y + rect.size.y / 2)
		if not layout.is_floor(chain_tile + Vector2i(-1, 0)):
			var top := DungeonLayout.tile_to_world(chain_tile) + Vector3(-(half - 0.03), 2.05, rng.randf_range(-0.4, 0.4))
			CaveDressing.chain(details, top, rng.randi_range(6, 10), Vector3.RIGHT)
		# Cogumelos que brilham nos cantos (só onde não há caixa nem passagem).
		var corners := [
			Vector2i(rect.position.x, rect.position.y), Vector2i(rect.end.x - 1, rect.position.y),
			Vector2i(rect.position.x, rect.end.y - 1), Vector2i(rect.end.x - 1, rect.end.y - 1),
		]
		var lit := 0
		for corner: Vector2i in corners:
			if lit >= 2 or _touches_corridor(corner) or rng.randf() < 0.45:
				continue
			var toward := (Vector3(layout.room_center(index)) - DungeonLayout.tile_to_world(corner)).normalized()
			var spot := DungeonLayout.tile_to_world(corner) - Vector3(signf(toward.x), 0.0, signf(toward.z)) * (half - 0.25)
			CaveDressing.glow_mushrooms(details, spot, rng, lit == 0)
			lit += 1
	# Nos corredores, de vez em quando, um osso ou uma poça.
	for tile: Vector2i in layout.floor_tiles:
		if not _is_corridor(tile):
			continue
		var roll := rng.randf()
		var spot := DungeonLayout.tile_to_world(tile) + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
		if roll < 0.06:
			CaveDressing.bones(details, spot, rng.randf() * TAU, rng)
		elif roll < 0.1:
			CaveDressing.puddle(details, spot, Vector2(rng.randf_range(0.6, 1.0), rng.randf_range(0.4, 0.8)), rng.randf() * TAU)
		elif roll < 0.25:
			CaveDressing.stain(details, spot, Vector2.ONE * rng.randf_range(0.8, 1.6), Color(0.03, 0.04, 0.05, 0.45), Vector3.UP, tile.x % 3, rng.randf() * TAU)


## Um bloco de rocha minerável em cada ladrilho de layout.rock.
func _build_mineable_rocks() -> void:
	for tile: Vector2i in layout.rock:
		var rock := MineableRock.make(tile, String(layout.rock[tile]))
		add_child(rock)
		rocks.append(rock)


## Os bolsões escondidos atrás da rocha: o chão de pedra solta, um baú
## pequeno no meio, cogumelos que brilham e uma luz fraca, para o explorador
## ver que achou alguma coisa assim que a rocha cai.
func _build_pockets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 17 + 9
	for index in range(layout.pockets.size()):
		var center := layout.pocket_center(index)
		var spot := center + Vector3(0.0, 0.0, -0.4)
		var chest := _model("chest", spot, rng.randf_range(-0.4, 0.4), Vector3.ONE * 0.42, 1)
		var lid: Node3D = null
		for node in chest.find_children("*", "Node3D", true, false):
			if String(node.name) == "chest_lid":
				lid = node
		caches.append({"spot": spot, "lid": lid, "opened": false})
		_light(center + Vector3(0.0, 1.8, 0.0), WATER_LIGHT if flooded else Color("9fb0ff"), 0.8, 4.5)
		var corner := center + Vector3(rng.randf_range(-1.6, 1.6), 0.0, 1.6)
		CaveDressing.glow_mushrooms(self, corner, rng, false)
		CaveDressing.bones(self, center + Vector3(1.3, 0.0, 0.6), rng.randf() * TAU, rng)
