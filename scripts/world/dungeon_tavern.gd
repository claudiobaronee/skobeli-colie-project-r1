class_name DungeonTavern
extends Node3D
## O cenário da taverna: um salão de madeira no meio de um grande salão de
## pedra da masmorra, numa caverna, iluminado por tochas, velas e lustres. Por
## cima do salão de madeira há um forro de vigas e tábuas (que some quando a
## câmera sobe acima dele); por cima de tudo, a abóbada de rocha da caverna,
## com estalactites, raios de luz descendo de frestas e poeira no ar. Monta o chão, as paredes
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
## A porta tem o dobro da largura do modelo: ocupa dois blocos da parede, com
## um vão de 2 m (a altura continua a do modelo, 1,65 m).
const DOOR_WIDTH_SCALE := 2.0
const DOOR_GAP := 2.0
## Quanto tempo a folha da porta leva para abrir ou fechar.
const DOOR_SWING_TIME := 0.6
## As paredes de pedra do salão de fora (blocos de 3 m) e a boca de caverna
## que desce à masmorra, numa delas, em frente à porta, com o vão da porta.
const HALL_WALL_SCALE := 0.75
const HALL_WALL_STEP := 4.0 * HALL_WALL_SCALE
const CAVE_GAP_HEIGHT := 1.65

const TORCH_COLOR := Color("ff9a4a")
const CANDLE_COLOR := Color("ffb45e")
## O forro de madeira: altura das vigas e das tábuas.
const CEILING_BEAM_Y := 4.45
const CEILING_PLANK_Y := 4.65
## A abóbada: altura no meio (sobre a taverna) e na borda do salão de pedra.
const VAULT_HIGH := 12.5
const VAULT_LOW := 3.1
## A pilha de barris do canto do fundo (as garrafas vão em cima dela).
var _barrel_stack: Node3D

const WOOD_BEAM := Color("4a2e1a")
const WOOD_PLANK := Color("6b4428")

## Profundidade do salão (z): a cozinha fica no fundo, em z = room_size.
var room_size: float
## Largura do salão (x); cresce com as ampliações compradas.
var room_width: float
var entrance_z: float
## O pivô da folha da porta (gira em volta da dobradiça) e o giro dela fechada.
var _door_leaf: Node3D
var _door_closed_yaw := 0.0
var _door_tween: Tween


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
	_build_ceiling()
	_build_cave()
	_build_details()
	Weathering.apply(self)
	add_child(ScreenGrade.new())


## Escuro azulado em volta, névoa que apaga o fundo do salão e brilho nas chamas.
func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("141325")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("5a6a9a")
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	# Um azul-arroxeado escuro: o fundo da caverna some numa névoa, não num preto chapado.
	environment.fog_light_color = Color("1a1830")
	environment.fog_density = 0.012
	environment.fog_depth_begin = 10.0
	environment.fog_depth_end = 34.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 0.9
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 0.95
	CaveDressing.refine_environment(environment, Color("8a90b8"), 0.012)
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
	# A porta larga ocupa de entrance_z - TILE a entrance_z + TILE; os blocos
	# que ela corta pela metade viram meias paredes.
	_build_door()
	for i in range(count_z):
		var along := (float(i) + 0.5) * TILE
		# Laterais; a porta fica na lateral x = 0.
		var from_door := absf(along - entrance_z)
		if from_door < TILE * 0.5:
			pass
		elif from_door < TILE * 1.5:
			var half_along := along + signf(along - entrance_z) * TILE * 0.25
			_model("wall", Vector3(-0.25, 0.0, half_along), PI * 0.5, Vector3(TILE_SCALE * 0.5, WALL_HEIGHT_SCALE, TILE_SCALE), WALL_LAYER | 1)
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


## A porta da fila: o batente de pedra com o dobro da largura e a folha de
## madeira, que fica num pivô à parte para girar sem deformar (o batente é
## esticado só na largura). Só os lados do batente colidem; o vão fica livre.
func _build_door() -> void:
	var spot := Vector3(-0.25, 0.0, entrance_z)
	var yaw := PI * 0.5
	var model_scale := Vector3(TILE_SCALE * DOOR_WIDTH_SCALE, WALL_HEIGHT_SCALE, TILE_SCALE)
	var frame := _model("wall_doorway", spot, yaw, model_scale)
	var leaf := frame.find_child("wall_doorway_door", true, false) as Node3D
	if leaf != null:
		# A folha fica dentro da malha do batente: sobe pelos pais até o modelo.
		var hinge := leaf.position
		var holder := leaf.get_parent() as Node3D
		while holder != null and holder != frame:
			hinge = holder.transform * hinge
			holder = holder.get_parent() as Node3D
		hinge = frame.transform * hinge
		leaf.get_parent().remove_child(leaf)
		leaf.position = Vector3.ZERO
		_door_leaf = Node3D.new()
		_door_leaf.name = "DoorLeaf"
		_door_leaf.position = hinge
		_door_leaf.rotation.y = yaw
		_door_leaf.scale = model_scale
		_door_closed_yaw = yaw
		add_child(_door_leaf)
		_door_leaf.add_child(leaf)
	var side_length := TILE - DOOR_GAP * 0.5
	for side in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		body.collision_layer = WALL_LAYER | 1
		body.position = spot + Vector3(0.0, 1.2, side * (DOOR_GAP * 0.5 + side_length * 0.5))
		add_child(body)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.5, 2.4, side_length)
		shape.shape = box
		body.add_child(shape)


## Abre (para fora, para o salão de pedra) ou fecha a folha da porta.
func set_door_open(open: bool, animate := true) -> void:
	if _door_leaf == null:
		return
	# A folha sai da dobradiça para o eixo x do modelo; +90° a leva para fora.
	var target := _door_closed_yaw + (PI * 0.5 if open else 0.0)
	if _door_tween != null:
		_door_tween.kill()
	if not animate or not is_inside_tree():
		_door_leaf.rotation.y = target
		return
	_door_tween = create_tween()
	_door_tween.tween_property(_door_leaf, "rotation:y", target, DOOR_SWING_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func is_door_open() -> bool:
	return _door_leaf != null and absf(angle_difference(_door_leaf.rotation.y, _door_closed_yaw)) > 0.1


## O meio da boca de caverna da masmorra, na parede de pedra do lado da porta:
## o bloco dessa parede que fica mais em frente à porta.
static func cave_center(p_entrance_z: float) -> Vector3:
	var first := -HALL_MARGIN + HALL_WALL_STEP * 0.5
	return Vector3(-HALL_MARGIN, 0.0, first + HALL_WALL_STEP * roundf((p_entrance_z - first) / HALL_WALL_STEP))


## O grande salão da masmorra em volta: paredes externas, pilares com tochas
## (que colidem com o garçom) e entulho.
func _build_hall() -> void:
	var outer_scale := HALL_WALL_SCALE
	var step := HALL_WALL_STEP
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
	var cave := cave_center(entrance_z)
	while along < hi_z:
		if absf(along - cave.z) < 0.01:
			_build_cave_mouth(cave)
		else:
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
		_model("pillar", spot, 0.0, Vector3(0.6, 0.75, 0.6), WALL_LAYER | 1)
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
		var model := _model(prop[0], prop[1], deg_to_rad(prop[2]), Vector3.ONE * prop[3])
		if is_big_rock(prop[0]):
			rock_collider(self, model)


## A boca de caverna que desce à masmorra, no lugar de um bloco da parede de
## pedra: dois lados e o alto de rocha em volta de um vão do tamanho do da
## porta (2 m de largura por 1,65 m de altura), um túnel escuro por trás com
## degraus descendo e a luz azulada que vem lá de baixo.
func _build_cave_mouth(center: Vector3) -> void:
	var mouth := Node3D.new()
	mouth.name = "DungeonCave"
	mouth.position = center
	add_child(mouth)
	var rock := CaveDressing.plain(CaveDressing.ROCK_DARK, 1.0)
	var rock_light := CaveDressing.plain(CaveDressing.ROCK_LIGHT.darkened(0.35), 1.0)
	var height := HALL_WALL_STEP
	var depth := 1.0
	var side_width := (HALL_WALL_STEP - DOOR_GAP) * 0.5
	for side in [-1.0, 1.0]:
		var jamb_z: float = side * (DOOR_GAP * 0.5 + side_width * 0.5)
		_box_mesh(mouth, Vector3(depth, height, side_width), Vector3(0.0, height * 0.5, jamb_z), rock)
		var body := StaticBody3D.new()
		body.collision_layer = WALL_LAYER | 1
		body.position = center + Vector3(0.0, height * 0.5, jamb_z)
		add_child(body)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(depth, height, side_width)
		shape.shape = box
		body.add_child(shape)
	_box_mesh(mouth, Vector3(depth, height - CAVE_GAP_HEIGHT, DOOR_GAP), Vector3(0.0, CAVE_GAP_HEIGHT + (height - CAVE_GAP_HEIGHT) * 0.5, 0.0), rock)
	# Pedras soltas em volta do vão, para o arco não parecer uma caixa.
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for index in range(9):
		var t := float(index) / 8.0
		var arc := Vector3(depth * 0.45, CAVE_GAP_HEIGHT * sin(t * PI) + 0.15, cos(t * PI) * (DOOR_GAP * 0.5 + 0.1))
		var stone := SphereMesh.new()
		var radius := rng.randf_range(0.22, 0.38)
		stone.radius = radius
		stone.height = radius * rng.randf_range(1.3, 1.9)
		_mesh(mouth, stone, arc, rock_light if index % 2 == 0 else rock)
	# O túnel: paredes, teto e o fundo pretos, e os degraus descendo.
	var dark := CaveDressing.plain(Color("0d0b10"), 1.0)
	var tunnel_length := 4.0
	for side in [-1.0, 1.0]:
		_box_mesh(mouth, Vector3(tunnel_length, CAVE_GAP_HEIGHT + 2.0, 0.2), Vector3(-depth * 0.5 - tunnel_length * 0.5, CAVE_GAP_HEIGHT * 0.5 - 1.0, side * (DOOR_GAP * 0.5 + 0.1)), dark)
	_box_mesh(mouth, Vector3(tunnel_length, 0.2, DOOR_GAP + 0.4), Vector3(-depth * 0.5 - tunnel_length * 0.5, CAVE_GAP_HEIGHT + 0.1, 0.0), dark)
	_box_mesh(mouth, Vector3(0.2, CAVE_GAP_HEIGHT + 2.0, DOOR_GAP + 0.4), Vector3(-depth * 0.5 - tunnel_length, CAVE_GAP_HEIGHT * 0.5 - 1.0, 0.0), dark)
	var step_material := CaveDressing.plain(CaveDressing.ROCK_DARK.darkened(0.3), 1.0)
	for index in range(6):
		var step_top := -0.25 * float(index + 1)
		_box_mesh(mouth, Vector3(0.5, 0.25, DOOR_GAP - 0.1), Vector3(-depth * 0.5 - 0.25 - 0.5 * float(index), step_top - 0.125, 0.0), step_material)
	var glow := OmniLight3D.new()
	glow.position = Vector3(-depth * 0.5 - 2.0, -0.6, 0.0)
	glow.light_color = Color("7fa2ff")
	glow.light_energy = 1.6
	glow.omni_range = 3.5
	mouth.add_child(glow)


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
	_barrel_stack = _model("barrel_small_stack", Vector3(room_width - 1.0, 0.0, room_size - 4.0), 0.0, Vector3.ONE * 0.5, 1)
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
	LightFlicker.add(light, 0.08, 0.015)


## Um tapete gasto debaixo de uma mesa do salão (filho da mesa, vai junto
## quando ela muda de lugar). A cor varia com `variant`.
static func add_table_rug(parent: Node3D, big: bool, variant: int) -> void:
	var size := Vector2(2.9, 3.3) if big else Vector2(2.3, 2.5)
	var palette: Array = [[Color("7a2e24"), Color("c49a4a")], [Color("2f4a5e"), Color("b9924c")], [Color("5b3b22"), Color("9c3a2c")]]
	var colors: Array = palette[absi(variant) % palette.size()]
	CaveDressing.rug(parent, Vector3.ZERO, size, 0.0, colors[0], colors[1])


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
	CaveDressing.embers(self, position + forward * 0.32 + Vector3(0.0, 0.42, 0.0))


func _light(position: Vector3, color: Color, energy: float, light_range: float, shadow := false) -> void:
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	light.shadow_enabled = shadow
	add_child(light)
	LightFlicker.add(light, 0.1 if shadow else 0.14)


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


## As pedras grandes (do tamanho do personagem ou maiores: as duas têm 1,75 m
## de altura com metade do tamanho). Elas têm colisão.
const BIG_ROCKS: Array[String] = ["rubble_large", "rubble_half"]
## O monte de pedra é mais largo embaixo: a caixa de colisão pega esta parte
## da base, para o personagem não bater no ar antes de encostar na pedra.
const ROCK_FOOTPRINT := 0.75


static func is_big_rock(piece: String) -> bool:
	return BIG_ROCKS.has(piece)


## A colisão de uma pedra grande já posta em `parent`: uma caixa na camada
## das paredes (tapa também a visão dos esqueletos) e na do chão de andar.
static func rock_collider(parent: Node3D, model: Node3D) -> StaticBody3D:
	var bounds := mesh_bounds(model)
	var body := StaticBody3D.new()
	body.name = "RockCollider"
	body.collision_layer = WALL_LAYER | 1
	body.collision_mask = 0
	body.position = model.position
	body.rotation.y = model.rotation.y
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(bounds.size.x * ROCK_FOOTPRINT, bounds.size.y, bounds.size.z * ROCK_FOOTPRINT)
	shape.shape = box
	shape.position = bounds.get_center()
	body.add_child(shape)
	return body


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


## O forro: postes de madeira em cima das paredes de pedra, vigas de um lado
## ao outro e tábuas por cima, com lustres de velas pendurados.
func _build_ceiling() -> void:
	var ceiling := Node3D.new()
	ceiling.name = "Ceiling"
	add_child(ceiling)
	var beam_material := _flat_material(WOOD_BEAM, 0.9)
	var plank_materials := [_flat_material(WOOD_PLANK, 0.95), _flat_material(WOOD_PLANK.darkened(0.15), 0.95)]
	var wall_top := TILE * WALL_HEIGHT_SCALE * 2.0
	# Postes nos cantos e a cada 4 m pelas paredes, de cima da pedra até o forro.
	var post_height := CEILING_PLANK_Y - wall_top
	var spots: Array[Vector2] = []
	var x := 0.0
	while x <= room_width + 0.01:
		spots.append(Vector2(x, -0.25))
		spots.append(Vector2(x, room_size + 0.25))
		x += 4.0
	var z := 4.0
	while z < room_size - 0.01:
		spots.append(Vector2(-0.25, z))
		spots.append(Vector2(room_width + 0.25, z))
		z += 4.0
	for spot in spots:
		_box_mesh(ceiling, Vector3(0.26, post_height, 0.26), Vector3(spot.x, wall_top + post_height * 0.5, spot.y), beam_material)
	# Vigas de um lado ao outro (eixo x) a cada 4 m e duas ao comprido.
	z = 0.0
	while z <= room_size + 0.01:
		_box_mesh(ceiling, Vector3(room_width + 0.6, 0.3, 0.24), Vector3(room_width * 0.5, CEILING_BEAM_Y, clampf(z, -0.25, room_size + 0.25)), beam_material)
		z += 4.0
	for along in [room_width / 3.0, room_width * 2.0 / 3.0]:
		_box_mesh(ceiling, Vector3(0.2, 0.22, room_size + 0.5), Vector3(along, CEILING_BEAM_Y + 0.1, room_size * 0.5), beam_material)
	# Tábuas ao comprido, com frestas finas entre elas.
	var plank_width := 0.42
	var count := int(ceil((room_width + 0.5) / plank_width))
	for i in range(count):
		var plank_x := -0.25 + (i + 0.5) * plank_width
		_box_mesh(ceiling, Vector3(plank_width - 0.04, 0.05, room_size + 0.5), Vector3(plank_x, CEILING_PLANK_Y, room_size * 0.5), plank_materials[i % 2])
	# Lustres de roda com velas, pendurados nas vigas.
	var chandeliers := [Vector3(room_width * 0.3, 0.0, 4.0), Vector3(room_width * 0.7, 0.0, 4.0), Vector3(room_width * 0.5, 0.0, 8.0)]
	for spot: Vector3 in chandeliers:
		_chandelier(ceiling, spot)


## Um lustre de roda de ferro com velas, preso por correntes na viga.
func _chandelier(ceiling: Node3D, spot: Vector3) -> void:
	var ring_y := 3.55
	var iron := _flat_material(Color("2b2622"), 0.6)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.5
	ring.rings = 18
	ring.ring_segments = 6
	_mesh(ceiling, ring, Vector3(spot.x, ring_y, spot.z), iron)
	for angle in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		var chain_top := Vector3(spot.x, CEILING_BEAM_Y - 0.15, spot.z)
		var chain_bottom := Vector3(spot.x + cos(angle) * 0.46, ring_y, spot.z + sin(angle) * 0.46)
		var chain := CylinderMesh.new()
		chain.top_radius = 0.012
		chain.bottom_radius = 0.012
		chain.height = chain_top.distance_to(chain_bottom)
		chain.radial_segments = 4
		var link := _mesh(ceiling, chain, (chain_top + chain_bottom) * 0.5, iron)
		link.basis = Basis(Quaternion(Vector3.UP, (chain_top - chain_bottom).normalized()))
	var wax := _flat_material(Color("f1e6cf"), 0.8)
	var flame := StandardMaterial3D.new()
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.albedo_color = Color("ffcf7a")
	for i in range(6):
		var angle := TAU * i / 6.0
		var at := Vector3(spot.x + cos(angle) * 0.46, ring_y, spot.z + sin(angle) * 0.46)
		var candle := CylinderMesh.new()
		candle.top_radius = 0.035
		candle.bottom_radius = 0.035
		candle.height = 0.16
		candle.radial_segments = 6
		_mesh(ceiling, candle, at + Vector3(0.0, 0.1, 0.0), wax)
		var tip := SphereMesh.new()
		tip.radius = 0.03
		tip.height = 0.08
		_mesh(ceiling, tip, at + Vector3(0.0, 0.21, 0.0), flame)
	# Só o lustre do meio faz sombra (as sombras custam; uma bem posta basta).
	var central := Vector2(spot.x - room_width * 0.5, spot.z - room_size * 0.5).length() < 2.6
	_light(Vector3(spot.x, ring_y - 0.2, spot.z), CANDLE_COLOR, 1.3 if central else 1.1, 7.0 if central else 6.5, central)


## A caverna por cima de tudo: abóbada de rocha que desce até as paredes do
## salão de pedra, estalactites, frestas com raios de luz e poeira no ar.
func _build_cave() -> void:
	var cave := Node3D.new()
	cave.name = "Cave"
	add_child(cave)
	var rock_noise := CaveDressing.noise(7)
	var room := Rect2(0.0, 0.0, room_width, room_size)
	var reach := HALL_MARGIN + 3.0
	var height := func(x: float, z: float) -> float:
		var outside := Vector2(maxf(maxf(room.position.x - x, x - room.end.x), 0.0), maxf(maxf(room.position.y - z, z - room.end.y), 0.0)).length()
		var dome := lerpf(VAULT_HIGH, VAULT_LOW, smoothstep(1.0, HALL_MARGIN + 0.5, outside))
		var bumps := rock_noise.get_noise_2d(x, z) * lerpf(2.2, 0.5, smoothstep(4.0, HALL_MARGIN, outside))
		return dome + bumps
	var vault := MeshInstance3D.new()
	vault.name = "Vault"
	vault.mesh = CaveDressing.height_field(Vector2(-reach, -reach), Vector2(room_width + reach, room_size + reach), 1.25, height, rock_noise, true)
	vault.material_override = CaveDressing.rock_material()
	vault.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cave.add_child(vault)

	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var stone := CaveDressing.stalactite_material()
	for i in range(70):
		var x := rng.randf_range(-HALL_MARGIN + 0.5, room_width + HALL_MARGIN - 0.5)
		var z := rng.randf_range(-HALL_MARGIN + 0.5, room_size + HALL_MARGIN - 0.5)
		var top_y: float = height.call(x, z)
		var length := rng.randf_range(0.6, 2.6) * clampf((top_y - 3.0) / 5.0, 0.3, 1.0)
		CaveDressing.stalactite(cave, Vector3(x, top_y, z), length, rng.randf_range(0.15, 0.45), stone)
	# Frestas com luz fria, no salão de pedra em volta da taverna.
	for spot: Vector2 in [Vector2(-5.5, room_size * 0.35), Vector2(room_width + 5.0, room_size * 0.6), Vector2(room_width * 0.5 - 3.0, room_size + 5.5)]:
		CaveDressing.light_shaft(cave, Vector3(spot.x, height.call(spot.x, spot.y) - 0.2, spot.y))
	# Luzes frias e fracas lá no alto, para a rocha da abóbada aparecer no
	# escuro (sem sombra).
	for spot: Vector2 in [Vector2(-4.0, -4.0), Vector2(room_width + 4.0, -4.0), Vector2(-4.0, room_size + 4.0), Vector2(room_width + 4.0, room_size + 4.0), Vector2(room_width * 0.5, room_size * 0.5)]:
		var glow := OmniLight3D.new()
		glow.light_color = Color("7d8cc8")
		glow.light_energy = 0.9
		glow.omni_range = 13.0
		glow.omni_attenuation = 0.8
		glow.position = Vector3(spot.x, float(height.call(spot.x, spot.y)) - 3.5, spot.y)
		cave.add_child(glow)
	# Poeira dourada no ar do salão de madeira.
	CaveDressing.dust(cave, AABB(Vector3(0.5, 0.4, 0.5), Vector3(room_width - 1.0, 3.6, room_size - 1.0)), 70)


func _flat_material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


func _box_mesh(parent: Node3D, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(parent, box, position, material)


func _mesh(parent: Node3D, mesh: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## Detalhes postos à mão, sem colisão e longe dos caminhos: manchas no chão
## de tábuas, umidade e musgo na pedra do salão de fora, teias nos cantos
## altos, sacos perto das caixas da cozinha e garrafas em cima dos barris.
func _build_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2207
	var details := Node3D.new()
	details.name = "Details"
	add_child(details)
	# Manchas de bebida e de sujeira no chão da taverna.
	for i in range(14):
		var spot := Vector3(rng.randf_range(0.8, room_width - 0.8), 0.0, rng.randf_range(0.8, room_size - 0.8))
		var shade := Color(0.16, 0.1, 0.06, rng.randf_range(0.35, 0.6))
		CaveDressing.stain(details, spot, Vector2.ONE * rng.randf_range(0.6, 1.7), shade, Vector3.UP, i % 3, rng.randf() * TAU)
	# Umidade e musgo na pedra do salão de fora, mais perto das paredes.
	for i in range(26):
		var side := rng.randi_range(0, 3)
		var along := rng.randf()
		var depth := rng.randf_range(0.6, 4.0)
		var spot := Vector3.ZERO
		match side:
			0: spot = Vector3(lerpf(-HALL_MARGIN, room_width + HALL_MARGIN, along), 0.0, -HALL_MARGIN + depth)
			1: spot = Vector3(lerpf(-HALL_MARGIN, room_width + HALL_MARGIN, along), 0.0, room_size + HALL_MARGIN - depth)
			2: spot = Vector3(-HALL_MARGIN + depth, 0.0, lerpf(-HALL_MARGIN, room_size + HALL_MARGIN, along))
			_: spot = Vector3(room_width + HALL_MARGIN - depth, 0.0, lerpf(-HALL_MARGIN, room_size + HALL_MARGIN, along))
		var moss := rng.randf() < 0.4
		var shade := Color(0.14, 0.24, 0.12, 0.55) if moss else Color(0.05, 0.07, 0.09, 0.5)
		CaveDressing.stain(details, spot, Vector2.ONE * rng.randf_range(1.2, 3.2), shade, Vector3.UP, i % 3, rng.randf() * TAU)
	# Teias nos quatro cantos altos da taverna.
	var top := WALL_HEIGHT_SCALE * 4.0 - 0.05
	for corner in [Vector2(0.12, 0.12), Vector2(room_width - 0.12, 0.12), Vector2(0.12, room_size - 0.12), Vector2(room_width - 0.12, room_size - 0.12)]:
		var inward := Vector3(room_width * 0.5 - corner.x, 0.0, room_size * 0.5 - corner.y)
		CaveDressing.cobweb(details, Vector3(corner.x, top, corner.y), inward, rng.randf_range(0.7, 1.0))
	# Sacos de farinha e batata encostados perto das caixas da cozinha.
	for i in range(3):
		CaveDressing.sack(details, Vector3(0.55 + rng.randf_range(-0.05, 0.1), 0.0, room_size - 5.0 - i * 0.55), rng.randf() * TAU, rng.randf_range(0.85, 1.1))
	# Garrafas em cima da pilha de barris do canto.
	if _barrel_stack != null:
		var top_y := mesh_bounds(_barrel_stack).end.y
		var colors := [Color("2f5a3a"), Color("5a2f24"), Color("33424f")]
		for i in range(3):
			var at := _barrel_stack.position + Vector3(-0.2 + i * 0.18, top_y, rng.randf_range(-0.12, 0.12))
			CaveDressing.bottle(details, at, colors[i], rng.randf_range(0.24, 0.32))

