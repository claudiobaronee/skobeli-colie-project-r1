class_name RockMass
extends Node3D
## A rocha maciça em volta das salas da masmorra, em blocos de um ladrilho
## (DungeonLayout.rock), que o explorador cava golpe a golpe, como num jogo
## de blocos. Só as faces que dão para um lugar aberto são desenhadas, em
## pedaços de CHUNK × CHUNK ladrilhos: ao quebrar um bloco, só os pedaços em
## volta são refeitos. As faces são calombudas (um ruído empurra cada vértice
## de lado, o mesmo para faces vizinhas, então não abre fresta), com a rocha
## triplanar do morro da caverna e, nos blocos de minério, as pintas dele.
##
## Cada golpe soma a força da ferramenta (ToolData.mining_power) ao estrago
## do bloco; as rachaduras crescem na face, e quando o estrago chega à dureza
## do veio (MineralData.hardness) o bloco cai, vira túnel e solta o que tinha
## (`yields`). Minério duro pede uma picareta (MineralData.min_tier). Fora do
## bloco do andar a rocha não quebra.
##
## As paredes de tijolo das salas ficam na frente da rocha: a sala registra
## em `covers` os pedaços de parede de cada bloco, que caem junto com ele.

## Um golpe acertou o bloco (sem quebrar).
signal chipped(tile: Vector2i, fraction: float)
## O bloco caiu: o ladrilho virou túnel.
signal broken(tile: Vector2i, vein: String)
## O golpe não fez nada: "bedrock" (fora do andar) ou "tier" (precisa de
## picareta melhor).
signal refused(tile: Vector2i, reason: String)

const STONE := "pedra"
const TILE := DungeonLayout.TILE
const CHUNK := 6
## Até onde a face sobe (passa um pouco do teto) e desce.
const FACE_BOTTOM := -0.05
const FACE_TOP := DungeonFloor.WALL_HEIGHT + 0.5
## Pedaços de cada face (de lado e de altura) e quanto o ruído empurra.
const FACE_STEPS := Vector2i(4, 5)
const BUMP := 0.17
const SHADER := preload("res://scripts/world/rock_mass.gdshader")
const COLLISION_LAYER := DungeonTavern.WALL_LAYER | 1
const BEDROCK_THICKNESS := 8.0

var layout: DungeonLayout
## Ladrilho -> nós de parede na frente do bloco (somem quando ele cai).
var covers: Dictionary = {}
## Ladrilho -> estrago acumulado.
var damage: Dictionary = {}

var _material: ShaderMaterial
var _noise: FastNoiseLite
var _chunks: Dictionary = {}
var _shapes: Dictionary = {}
var _body: StaticBody3D
var _room_tiles: Dictionary = {}


func _init(p_layout: DungeonLayout) -> void:
	name = "RockMass"
	layout = p_layout


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("rock_albedo", VillageKit.texture("rock_face_03_diff"))
	_material.set_shader_parameter("rock_normal", VillageKit.texture("rock_face_03_nor_gl"))
	_material.set_shader_parameter("rock_tint", Vector3(0.82, 0.78, 0.74))
	_noise = FastNoiseLite.new()
	_noise.seed = layout.seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.55
	for room in layout.rooms:
		var rect: Rect2i = room["rect"]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				_room_tiles[Vector2i(x, y)] = true
	_build_collision()
	var span := DungeonLayout.GRID * DungeonLayout.CELL
	for cx in range(_chunk_of(Vector2i(-1, -1)).x, _chunk_of(span).x + 1):
		for cy in range(_chunk_of(Vector2i(-1, -1)).y, _chunk_of(span).y + 1):
			_rebuild_chunk(Vector2i(cx, cy))


# --- Golpes ---------------------------------------------------------------------

## A dureza do bloco: a do mineral do veio, ou a da pedra.
func hardness_at(tile: Vector2i) -> int:
	var mineral := Catalog.mineral(_mineral_id(tile))
	return maxi(mineral.hardness if mineral != null else 4, 1)


## A ferramenta mínima que quebra o bloco.
func tier_at(tile: Vector2i) -> int:
	var mineral := Catalog.mineral(_mineral_id(tile))
	return mineral.min_tier if mineral != null else 0


func _mineral_id(tile: Vector2i) -> String:
	var vein := layout.vein_at(tile)
	return vein if not vein.is_empty() else STONE


## Quanto falta para o bloco cair.
func hits_left(tile: Vector2i, power := 1) -> int:
	return ceili(float(hardness_at(tile) - int(damage.get(tile, 0))) / float(maxi(power, 1)))


## Um golpe com a força `power` de uma ferramenta de nível `tier`, vindo de
## `from` (para as lascas saírem da face certa). Devolve "chipped", "broken",
## "tier" ou "bedrock".
func hit(tile: Vector2i, power: int, tier: int, from := Vector3.ZERO) -> String:
	var face := _face_point(tile, from)
	if not layout.is_rock(tile):
		if not layout.is_open(tile):
			_chips(face, 6, Color(0.5, 0.48, 0.5))
			refused.emit(tile, "bedrock")
			return "bedrock"
		return ""
	if tier < tier_at(tile):
		_chips(face, 8, Color(1.0, 0.85, 0.5))
		refused.emit(tile, "tier")
		return "tier"
	damage[tile] = int(damage.get(tile, 0)) + maxi(power, 1)
	var mineral := Catalog.mineral(_mineral_id(tile))
	var chip_color := mineral.vein_color if mineral != null and mineral.vein_color.a > 0.0 else Color(0.72, 0.66, 0.6)
	if int(damage[tile]) >= hardness_at(tile):
		var vein := layout.vein_at(tile)
		_break(tile)
		_chips(face, 30, chip_color)
		broken.emit(tile, vein)
		return "broken"
	_chips(face, 12, chip_color)
	_rebuild_around(tile, false)
	chipped.emit(tile, float(damage[tile]) / float(hardness_at(tile)))
	return "chipped"


func _break(tile: Vector2i) -> void:
	layout.mine(tile)
	damage.erase(tile)
	if _shapes.has(tile):
		(_shapes[tile] as Node).queue_free()
		_shapes.erase(tile)
	for node in covers.get(tile, []):
		if is_instance_valid(node):
			(node as Node).queue_free()
	covers.erase(tile)
	_rebuild_around(tile, true)


## O que um bloco dá ao cair: id do mineral -> unidades. A pedra dá pedra; o
## minério dá só o minério.
static func yields(vein: String, rng: RandomNumberGenerator) -> Dictionary:
	var mineral := Catalog.mineral(vein if not vein.is_empty() else STONE)
	if mineral == null:
		return {STONE: 1}
	return {mineral.id: mineral.roll_yield(rng)}


## O primeiro bloco fechado na linha de `origin` para `direction`, até
## `reach` metros; NO_TILE se só há chão aberto.
const NO_TILE := Vector2i(-99999, -99999)


func target(origin: Vector3, direction: Vector3, reach: float) -> Vector2i:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length() < 0.01:
		return NO_TILE
	flat = flat.normalized()
	var distance := 0.0
	while distance <= reach:
		var tile := DungeonLayout.world_to_tile(origin + flat * distance)
		if not layout.is_open(tile):
			return tile
		distance += 0.1
	return NO_TILE


## O ponto da face do bloco que olha para `from`.
func _face_point(tile: Vector2i, from: Vector3) -> Vector3:
	var center := DungeonLayout.tile_to_world(tile) + Vector3(0.0, 1.3, 0.0)
	var toward := from - center
	toward.y = 0.0
	if toward.length() < 0.01:
		return center
	if absf(toward.x) > absf(toward.z):
		return center + Vector3(signf(toward.x) * TILE * 0.5, 0.0, 0.0)
	return center + Vector3(0.0, 0.0, signf(toward.z) * TILE * 0.5)


# --- Malha ----------------------------------------------------------------------

func _chunk_of(tile: Vector2i) -> Vector2i:
	return Vector2i(floori(float(tile.x) / CHUNK), floori(float(tile.y) / CHUNK))


func _rebuild_around(tile: Vector2i, with_neighbors: bool) -> void:
	var chunks := {_chunk_of(tile): true}
	if with_neighbors:
		for step in DungeonLayout.DIRECTIONS:
			chunks[_chunk_of(tile + step)] = true
	for chunk in chunks:
		_rebuild_chunk(chunk)


func _rebuild_chunk(chunk: Vector2i) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := 0
	for x in range(chunk.x * CHUNK, (chunk.x + 1) * CHUNK):
		for y in range(chunk.y * CHUNK, (chunk.y + 1) * CHUNK):
			var tile := Vector2i(x, y)
			if layout.is_open(tile):
				continue
			for step in DungeonLayout.DIRECTIONS:
				var next := tile + step
				# Na borda de uma sala a parede de tijolo cobre a rocha.
				if layout.is_open(next) and not _room_tiles.has(next):
					_add_face(surface, tile, step)
					faces += 1
	var instance: MeshInstance3D = _chunks.get(chunk)
	if faces == 0:
		if instance != null:
			instance.mesh = null
		return
	surface.index()
	surface.generate_normals()
	if instance == null:
		instance = MeshInstance3D.new()
		instance.name = "Rock_%d_%d" % [chunk.x, chunk.y]
		instance.material_override = _material
		add_child(instance)
		_chunks[chunk] = instance
	instance.mesh = surface.commit()


## Uma face do bloco `tile` virada para `step`, vista de fora em sentido
## horário (a frente, no Godot).
func _add_face(surface: SurfaceTool, tile: Vector2i, step: Vector2i) -> void:
	var outward := Vector3(step.x, 0.0, step.y)
	var right := (-outward).cross(Vector3.UP)
	var edge := DungeonLayout.tile_to_world(tile) + outward * TILE * 0.5
	var mineral := Catalog.mineral(layout.vein_at(tile))
	var ore := Color(0, 0, 0, 0)
	if mineral != null and mineral.vein_color.a > 0.0:
		ore = Color(mineral.vein_color, 1.0)
	var hurt := clampf(float(damage.get(tile, 0)) / float(hardness_at(tile)), 0.0, 1.0) if layout.is_rock(tile) else 0.0
	var grid: Array[Vector3] = []
	for j in range(FACE_STEPS.y + 1):
		for i in range(FACE_STEPS.x + 1):
			var along := (float(i) / FACE_STEPS.x - 0.5) * TILE
			var height := lerpf(FACE_BOTTOM, FACE_TOP, float(j) / FACE_STEPS.y)
			grid.append(_bump(edge + right * along + Vector3(0.0, height, 0.0)))
	var row := FACE_STEPS.x + 1
	for j in range(FACE_STEPS.y):
		for i in range(FACE_STEPS.x):
			var bottom_left := grid[j * row + i]
			var bottom_right := grid[j * row + i + 1]
			var top_left := grid[(j + 1) * row + i]
			var top_right := grid[(j + 1) * row + i + 1]
			for point in [top_left, top_right, bottom_right, top_left, bottom_right, bottom_left]:
				surface.set_color(ore)
				surface.set_uv(Vector2(hurt, 0.0))
				surface.add_vertex(point)


## Empurra o ponto de lado com um ruído que só depende da posição: duas faces
## que dividem a mesma aresta recebem o mesmo empurrão.
func _bump(point: Vector3) -> Vector3:
	var nx := _noise.get_noise_3d(point.x, point.y, point.z)
	var nz := _noise.get_noise_3d(point.x + 31.7, point.y - 12.3, point.z + 57.1)
	return point + Vector3(nx, 0.0, nz) * BUMP


# --- Colisão --------------------------------------------------------------------

## Uma caixa por bloco que se minera, e quatro paredões em volta do andar.
func _build_collision() -> void:
	_body = StaticBody3D.new()
	_body.name = "RockCollision"
	_body.collision_layer = COLLISION_LAYER
	_body.collision_mask = 0
	add_child(_body)
	var box := BoxShape3D.new()
	box.size = Vector3(TILE, FACE_TOP, TILE)
	for tile: Vector2i in layout.rock:
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = DungeonLayout.tile_to_world(tile) + Vector3(0.0, FACE_TOP * 0.5, 0.0)
		_body.add_child(shape)
		_shapes[tile] = shape
	var span := Vector2(DungeonLayout.GRID * DungeonLayout.CELL) * TILE
	var walls := [
		[Vector3(-BEDROCK_THICKNESS * 0.5, 0.0, span.y * 0.5), Vector3(BEDROCK_THICKNESS, FACE_TOP, span.y + BEDROCK_THICKNESS * 2.0)],
		[Vector3(span.x + BEDROCK_THICKNESS * 0.5, 0.0, span.y * 0.5), Vector3(BEDROCK_THICKNESS, FACE_TOP, span.y + BEDROCK_THICKNESS * 2.0)],
		[Vector3(span.x * 0.5, 0.0, -BEDROCK_THICKNESS * 0.5), Vector3(span.x, FACE_TOP, BEDROCK_THICKNESS)],
		[Vector3(span.x * 0.5, 0.0, span.y + BEDROCK_THICKNESS * 0.5), Vector3(span.x, FACE_TOP, BEDROCK_THICKNESS)],
	]
	for wall in walls:
		var shape := CollisionShape3D.new()
		var wall_box := BoxShape3D.new()
		wall_box.size = wall[1]
		shape.shape = wall_box
		shape.position = wall[0] + Vector3(0.0, FACE_TOP * 0.5, 0.0)
		_body.add_child(shape)


# --- Lascas ---------------------------------------------------------------------

func _chips(point: Vector3, amount: int, color: Color) -> void:
	if not is_inside_tree():
		return
	var particles := CPUParticles3D.new()
	particles.name = "Chips"
	particles.position = point
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.amount = amount
	particles.lifetime = 0.8
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(0.5, 0.6, 0.5)
	particles.direction = Vector3.UP
	particles.spread = 80.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 2.8
	particles.gravity = Vector3(0.0, -9.0, 0.0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.3
	var chip := BoxMesh.new()
	chip.size = Vector3.ONE * 0.07
	chip.material = CaveDressing.plain(color, 1.0)
	particles.mesh = chip
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(particles.lifetime + 0.3).timeout.connect(particles.queue_free)
