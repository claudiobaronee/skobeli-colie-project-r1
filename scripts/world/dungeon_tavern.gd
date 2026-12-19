class_name DungeonTavern
extends Node3D
## O cenário da taverna: um salão de madeira no meio de um grande salão de
## pedra da masmorra, iluminado por tochas e velas. Monta o chão, as paredes
## com colisão, a decoração e as luzes. As mesas, o balcão e a pia ficam no
## script principal, porque fazem parte do jogo.
##
## Modelos do KayKit Dungeon Remastered (CC0), em assets/kaykit_dungeon/.

const DIR := "res://assets/kaykit_dungeon/"
## Os modelos da masmorra são feitos em blocos de 4 m; aqui cada bloco vira 2 m
## para combinar com o tamanho dos personagens e dos móveis do jogo.
const TILE := 2.0
const TILE_SCALE := 0.5
## Altura das paredes da taverna em relação ao modelo original (4 m).
const WALL_HEIGHT_SCALE := 0.6
## O salão de pedra vai até esta distância das paredes da taverna.
const HALL_MARGIN := 10.0
## Camada de colisão das paredes; a câmera só desvia destas.
const WALL_LAYER := 2

const TORCH_COLOR := Color("ff9a4a")
const CANDLE_COLOR := Color("ffb45e")

## Profundidade do salão (z): a cozinha fica no fundo, em z = room_size.
var room_size: float
## Largura do salão (x); cresce com as ampliações compradas.
var room_width: float
var entrance_z: float


func _init(p_room_width: float, p_room_size: float, p_entrance_z: float) -> void:
	name = "DungeonTavern"
	room_size = p_room_size
	room_width = p_room_width
	entrance_z = p_entrance_z


func _ready() -> void:
	_build_environment()
	_build_floor()
	_build_tavern_walls()
	_build_hall()
	_build_tavern_decoration()


## Escuro azulado em volta, névoa que apaga o fundo do salão e brilho nas chamas.
func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("07060a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("5a6a9a")
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("0b0a12")
	environment.fog_depth_begin = 12.0
	environment.fog_depth_end = 30.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 0.9
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 0.95
	world.environment = environment
	add_child(world)

	# Uma luz fria e fraca de cima dá forma e sombra aos objetos.
	var moon := DirectionalLight3D.new()
	moon.name = "CoolFillLight"
	moon.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	moon.light_color = Color("8fa0d8")
	moon.light_energy = 0.35
	moon.shadow_enabled = true
	add_child(moon)


func _build_floor() -> void:
	# Um chão de colisão só, por baixo de todos os pisos.
	var ground := StaticBody3D.new()
	ground.name = "GroundCollider"
	add_child(ground)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	var span := maxf(room_width, room_size) + HALL_MARGIN * 2.0
	ground_box.size = Vector3(span, 0.2, span)
	ground_shape.shape = ground_box
	ground_shape.position = Vector3(room_width * 0.5, -0.1, room_size * 0.5)
	ground.add_child(ground_shape)

	var half := TILE * 0.5
	var first := -HALL_MARGIN + half
	var last_x := room_width + HALL_MARGIN - half
	var last_z := room_size + HALL_MARGIN - half
	var x := first
	while x <= last_x:
		var z := first
		while z <= last_z:
			var inside := x > 0.0 and x < room_width and z > 0.0 and z < room_size
			var ix := int(floor(x / TILE))
			var iz := int(floor(z / TILE))
			var piece := ""
			if inside:
				# Tábuas escuras, com algumas mais claras soltas pelo salão.
				piece = "floor_wood_large" if absi(ix * 5 + iz * 3) % 7 == 0 else "floor_wood_large_dark"
			else:
				piece = ["floor_tile_large", "floor_tile_large", "floor_tile_large_rocks", "floor_tile_large"][absi(ix * 7 + iz * 3) % 4]
			_model(piece, Vector3(x, 0.0, z), 0.0, TILE_SCALE)
			z += TILE
		x += TILE


## Paredes de pedra em volta do salão de madeira. A porta fica na parede
## lateral (x = 0), na altura da fila.
func _build_tavern_walls() -> void:
	var count_x := int(round(room_width / TILE))
	var count_z := int(round(room_size / TILE))
	var back_pieces := ["wall_shelves", "wall", "wall_arched", "wall", "wall", "wall_arched", "wall", "wall_shelves"]
	for i in range(count_x):
		var along := (float(i) + 0.5) * TILE
		# Fundo (cozinha) e frente.
		_wall(back_pieces[i % back_pieces.size()], Vector3(along, 0.0, room_size + 0.25), PI)
		_wall("wall_window_open" if i % 3 == 1 else "wall", Vector3(along, 0.0, -0.25), 0.0)
	for i in range(count_z):
		var along := (float(i) + 0.5) * TILE
		# Laterais; a porta fica na lateral x = 0.
		var near_door := absf(along - entrance_z) < TILE * 0.5
		if near_door:
			_wall("wall_doorway", Vector3(-0.25, 0.0, along), PI * 0.5, false)
		else:
			_wall("wall" if i % 3 != 2 else "wall_cracked", Vector3(-0.25, 0.0, along), PI * 0.5)
		_wall("wall_window_open" if i % 3 == 1 else "wall", Vector3(room_width + 0.25, 0.0, along), -PI * 0.5)
	# Colunas nos cantos.
	for corner in [Vector3(-0.25, 0.0, -0.25), Vector3(room_width + 0.25, 0.0, -0.25), Vector3(-0.25, 0.0, room_size + 0.25), Vector3(room_width + 0.25, 0.0, room_size + 0.25)]:
		_model("pillar", corner, 0.0, Vector3(0.45, WALL_HEIGHT_SCALE * 1.05, 0.45))
	# Tochas por dentro das paredes.
	for z in [5.0, 11.0]:
		_torch(Vector3(0.05, 1.5, z), PI * 0.5)
		_torch(Vector3(room_width - 0.05, 1.5, z), -PI * 0.5)
	var front_torches := [3.0, room_width - 3.0]
	if room_width > room_size + 0.5:
		# Salão ampliado: uma tocha a mais no meio da parede da frente.
		front_torches.append(room_width * 0.5)
	for x in front_torches:
		_torch(Vector3(x, 1.5, 0.05), 0.0)
	# Tochas dos dois lados da porta, por fora, para a fila.
	for z in [entrance_z - 1.4, entrance_z + 1.4]:
		_torch(Vector3(-0.55, 1.5, z), -PI * 0.5)


## O grande salão da masmorra em volta: paredes externas, pilares com tochas
## e entulho.
func _build_hall() -> void:
	var outer_scale := 0.75
	var step := 4.0 * outer_scale
	var lo := -HALL_MARGIN
	var hi_x := room_width + HALL_MARGIN
	var hi_z := room_size + HALL_MARGIN
	var pieces := ["wall", "wall_cracked", "wall_arched", "wall_broken", "wall_archedwindow_gated", "wall_gated"]
	var i := 0
	var along := lo + step * 0.5
	while along < hi_x:
		_model(pieces[i % pieces.size()], Vector3(along, 0.0, lo), 0.0, Vector3.ONE * outer_scale, WALL_LAYER)
		_model(pieces[(i + 2) % pieces.size()], Vector3(along, 0.0, hi_z), PI, Vector3.ONE * outer_scale, WALL_LAYER)
		along += step
		i += 1
	i = 0
	along = lo + step * 0.5
	while along < hi_z:
		_model(pieces[(i + 4) % pieces.size()], Vector3(lo, 0.0, along), PI * 0.5, Vector3.ONE * outer_scale, WALL_LAYER)
		_model(pieces[(i + 1) % pieces.size()], Vector3(hi_x, 0.0, along), -PI * 0.5, Vector3.ONE * outer_scale, WALL_LAYER)
		along += step
		i += 1
	# Pilares com tochas pelo salão.
	var mid := room_size * 0.5
	var mid_x := room_width * 0.5
	for spot: Vector3 in [
		Vector3(-5.0, 0.0, -5.0), Vector3(mid_x, 0.0, -5.0), Vector3(room_width + 5.0, 0.0, -5.0),
		Vector3(-5.0, 0.0, room_size + 5.0), Vector3(mid_x, 0.0, room_size + 5.0), Vector3(room_width + 5.0, 0.0, room_size + 5.0),
		Vector3(room_width + 5.0, 0.0, mid), Vector3(-6.0, 0.0, mid + 4.0),
	]:
		_model("pillar", spot, 0.0, Vector3(0.6, 0.75, 0.6), WALL_LAYER)
		var to_room: Vector3 = Vector3(mid_x, 0.0, mid) - spot
		to_room.y = 0.0
		var face: Vector3 = to_room.normalized()
		_torch(spot + face * 0.5 + Vector3(0.0, 1.6, 0.0), atan2(face.x, face.z))
	# Entulho, baús e caixas espalhados.
	var props := [
		["rubble_large", Vector3(-7.0, 0.0, 2.0), 20.0, 0.5],
		["rubble_half", Vector3(room_width + 6.5, 0.0, 3.0), 70.0, 0.5],
		["rubble_half", Vector3(4.0, 0.0, room_size + 6.0), 10.0, 0.5],
		["crates_stacked", Vector3(-7.5, 0.0, room_size + 6.5), 20.0, 0.5],
		["chest", Vector3(room_width + 7.0, 0.0, room_size + 7.0), -140.0, 0.5],
		["coin_stack_large", Vector3(room_width + 6.0, 0.0, room_size + 7.5), 0.0, 0.5],
		["barrel_small_stack", Vector3(room_width + 7.0, 0.0, -6.5), 15.0, 0.5],
		["box_stacked", Vector3(-7.5, 0.0, -7.0), 0.0, 0.5],
		["sword_shield_broken", Vector3(room_size * 0.5 + 3.0, 0.0, -3.5), 60.0, 0.5],
		["trunk_large_A", Vector3(2.0, 0.0, -7.5), 15.0, 0.5],
		["floor_tile_big_grate", Vector3(room_size * 0.5, 0.01, -6.0), 0.0, 0.5],
		["candle_triple", Vector3(-2.0, 0.0, entrance_z + 5.0), 0.0, 0.5],
	]
	for prop in props:
		_model(prop[0], prop[1], deg_to_rad(prop[2]), Vector3.ONE * prop[3])


## Barris, prateleiras, bandeiras e velas dentro da taverna.
func _build_tavern_decoration() -> void:
	var back := room_size - 0.1
	for banner in [["banner_patternA_red", room_size * 0.5], ["banner_red", room_size * 0.5 - 4.0], ["banner_red", room_size * 0.5 + 4.0]]:
		_model(banner[0], Vector3(banner[1], 0.0, back), PI, Vector3(0.45, WALL_HEIGHT_SCALE * 0.9, 0.45))
	_model("shelf_small_candles", Vector3(room_size * 0.5, 1.7, back - 0.1), PI, Vector3.ONE * 0.5)
	_light(Vector3(room_size * 0.5, 2.2, room_size - 1.4), CANDLE_COLOR, 1.6, 7.0, true)
	_light(Vector3(4.0, 2.2, room_size - 1.6), TORCH_COLOR, 1.0, 6.0)
	_light(Vector3(room_size - 4.0, 2.2, room_size - 1.6), TORCH_COLOR, 1.0, 6.0)
	# Barris e caixas nos cantos (com colisão para o garçom não atravessar).
	_model("barrel_large", Vector3(1.0, 0.0, 1.0), 0.0, Vector3.ONE * 0.5, 1)
	_model("barrel_small", Vector3(room_width - 1.0, 0.0, 1.0), 0.0, Vector3.ONE * 0.6, 1)
	_model("crates_stacked", Vector3(1.1, 0.0, room_size - 4.0), deg_to_rad(10.0), Vector3.ONE * 0.45, 1)
	_model("barrel_small_stack", Vector3(room_width - 1.0, 0.0, room_size - 4.0), 0.0, Vector3.ONE * 0.5, 1)
	_model("candle_triple", Vector3(room_width - 0.8, 0.0, 7.0), 0.0, Vector3.ONE * 0.5, 1)
	_model("candle_triple", Vector3(0.8, 0.0, 8.0), 0.0, Vector3.ONE * 0.5, 1)


## Uma vela acesa com luz, em cima de uma mesa; o script principal chama
## isto para cada mesa.
static func add_table_candle(parent: Node3D, table_top: Vector3, big: bool) -> void:
	var candle := _load(("candle_lit" if big else "candle_thin_lit"))
	candle.position = table_top + Vector3(0.18, 0.0, 0.15)
	candle.scale = Vector3.ONE * 0.45
	parent.add_child(candle)
	var light := OmniLight3D.new()
	light.position = table_top + Vector3(0.0, 0.8, 0.0)
	light.light_color = CANDLE_COLOR
	light.light_energy = 1.2
	light.omni_range = 3.2
	light.omni_attenuation = 1.2
	parent.add_child(light)


func _wall(piece: String, position: Vector3, yaw: float, solid := true) -> void:
	_model(piece, position, yaw, Vector3(TILE_SCALE, WALL_HEIGHT_SCALE, TILE_SCALE), (WALL_LAYER | 1) if solid else 0)
	if not solid:
		# A porta: só os batentes colidem, o vão fica livre.
		for side in [-1.0, 1.0]:
			var body := StaticBody3D.new()
			body.collision_layer = WALL_LAYER | 1
			body.position = position + Vector3(0.0, 1.2, side * 0.85)
			add_child(body)
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.5, 2.4, 0.3)
			shape.shape = box
			body.add_child(shape)


func _torch(position: Vector3, yaw: float) -> void:
	_model("torch_mounted", position, yaw, Vector3.ONE * 0.6)
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	_light(position + forward * 0.6 + Vector3(0.0, 0.5, 0.0), TORCH_COLOR, 1.8, 6.5)


func _light(position: Vector3, color: Color, energy: float, light_range: float, shadow := false) -> void:
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	light.shadow_enabled = shadow
	add_child(light)


## Coloca um modelo; com layer, ele ganha uma caixa de colisão do tamanho
## do que mostra, nessa camada.
func _model(piece: String, position: Vector3, yaw: float, model_scale: Variant, layer := 0) -> Node3D:
	var scale_vector: Vector3 = model_scale if model_scale is Vector3 else Vector3.ONE * float(model_scale)
	var model := _load(piece)
	model.position = position
	model.rotation.y = yaw
	model.scale = scale_vector
	add_child(model)
	if layer != 0:
		var bounds := mesh_bounds(model)
		var body := StaticBody3D.new()
		body.name = piece + "Collider"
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


## A caixa que envolve as malhas do modelo, no espaço do próprio nó pai do
## modelo sem giro nem posição (só com a escala dele). Funciona antes e
## depois de o modelo entrar na árvore.
static func mesh_bounds(model: Node3D) -> AABB:
	var found: Array[AABB] = []
	_collect_bounds(model, Transform3D(Basis.from_scale(model.scale), Vector3.ZERO), found)
	if found.is_empty():
		return AABB(Vector3(-0.5, 0.0, -0.5), Vector3.ONE)
	var bounds := found[0]
	for box in found:
		bounds = bounds.merge(box)
	return bounds


static func _collect_bounds(node: Node, transform: Transform3D, found: Array[AABB]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		found.append(transform * (node as MeshInstance3D).get_aabb())
	for child in node.get_children():
		var child_transform := transform
		if child is Node3D:
			child_transform = transform * (child as Node3D).transform
		_collect_bounds(child, child_transform, found)


static func _load(piece: String) -> Node3D:
	var path := DIR + piece + ".gltf.glb"
	if not ResourceLoader.exists(path):
		path = DIR + piece + ".glb"
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("Could not load dungeon asset: " + path)
		return Node3D.new()
	return scene.instantiate() as Node3D
