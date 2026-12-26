class_name DungeonTavern
extends Node3D
## O cenário em volta do restaurante: o fim da tarde, o chão de colisão, o vilarejo
## (Village) e, em frente à porta, na borda oeste, a boca de caverna que desce à
## masmorra. O restaurante em si é do BuildSite. Aqui ficam também as funções que
## carregam os modelos KayKit, usadas no jogo todo.
##
## Modelos do KayKit Dungeon Remastered (CC0), em assets/kaykit_dungeon/.

const DIR := "res://assets/kaykit_dungeon/"
## A boca de caverna fica a esta distância da parede da porta (é a borda
## oeste do vilarejo; Village.bounds dá a área toda).
const HALL_MARGIN := 10.0
## Camada de colisão das paredes; a câmera só desvia destas.
const WALL_LAYER := 2
## O portal da masmorra (DungeonGate) fica alinhado aos blocos de 3 m da
## parede do antigo salão de pedra.
const HALL_WALL_SCALE := 0.75
const HALL_WALL_STEP := 4.0 * HALL_WALL_SCALE

const TORCH_COLOR := Color("ff9a4a")
const CANDLE_COLOR := Color("ffb45e")
## Profundidade do terreno (z).
var room_size: float
## Largura do terreno (x).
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
	var gate := DungeonGate.new()
	gate.position = cave_center(entrance_z)
	add_child(gate)
	add_child(Village.new(room_width, room_size, entrance_z))
	add_child(ScreenGrade.new())


## Fim de tarde: céu azul escuro em cima e laranja no horizonte, o sol baixo
## atrás da floresta do oeste (sombras compridas), luz ambiente fraca para as
## velas e tochas de dentro ainda pesarem, e uma névoa da cor do horizonte que
## apaga o fundo da floresta.
func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("1f2c52")
	sky_material.sky_horizon_color = Color("d98a5c")
	sky_material.sky_curve = 0.12
	sky_material.ground_horizon_color = Color("5a4048")
	sky_material.ground_bottom_color = Color("1c1820")
	sky_material.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("7a7aa8")
	environment.ambient_light_energy = 0.45
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("8a6a70")
	environment.fog_sky_affect = 0.0
	environment.fog_depth_begin = 24.0
	environment.fog_depth_end = 75.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 0.9
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 0.95
	CaveDressing.refine_environment(environment, Color("c8a8a0"), 0.004)
	world.environment = environment
	add_child(world)

	# O sol baixo, vindo do oeste (de trás do morro da caverna).
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-14.0, -100.0, 0.0)
	sun.light_color = Color("ffb27a")
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	# Uma luz fria e fraca de cima dá forma aos objetos do lado da sombra.
	var fill := DirectionalLight3D.new()
	fill.name = "CoolFillLight"
	fill.rotation_degrees = Vector3(-60.0, 40.0, 0.0)
	fill.light_color = Color("8fa0d8")
	fill.light_energy = 0.18
	add_child(fill)


func _build_floor() -> void:
	# Um chão de colisão só, por baixo de todos os pisos.
	var ground := StaticBody3D.new()
	ground.name = "GroundCollider"
	add_child(ground)
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	var area := WildsMap.whole(room_width, room_size).grow(4.0)
	ground_box.size = Vector3(area.size.x, 0.2, area.size.y)
	ground_shape.shape = ground_box
	ground_shape.position = Vector3(area.get_center().x, -0.1, area.get_center().y)
	ground.add_child(ground_shape)


## O meio da boca de caverna da masmorra, no morro da borda oeste do
## vilarejo, em frente à porta (no mesmo lugar de quando era um bloco da
## parede do salão de pedra).
static func cave_center(p_entrance_z: float) -> Vector3:
	var first := -HALL_MARGIN + HALL_WALL_STEP * 0.5
	return Vector3(-HALL_MARGIN, 0.0, first + HALL_WALL_STEP * roundf((p_entrance_z - first) / HALL_WALL_STEP))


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
	CaveDressing.rug(parent, Vector3(0.0, 0.035, 0.0), size, 0.0, colors[0], colors[1])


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
