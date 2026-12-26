class_name RockMass
extends Node3D
## A rocha maciça em volta das salas da masmorra, que o explorador cava golpe
## a golpe. Não é feita de blocos: é um campo de densidade em pontos de VOXEL
## metros (positivo = rocha, negativo = ar) e cada golpe tira rocha só de uma
## área em volta de onde acertou, abrindo uma cratera (dig). A superfície é
## refeita por "surface nets" em pedaços de CHUNK × CHUNK colunas: ao cavar,
## só os pedaços em volta do golpe são refeitos, a malha e a colisão. O chão é
## o do andar (DungeonFloor), plano; a rocha faz os lados e o teto: reto nas
## salas de tijolo, alto e torto nas cavernas (layout.cave) e, nos túneis, o que
## o golpe abrir. A conta da malha roda em várias threads (_compute_chunk).
##
## O que se cava vem do ladrilho do layout: o veio dele (layout.vein_at) diz o
## mineral de cada ponto. Minério duro tira menos por golpe
## (MineralData.hardness) e o que pede picareta (MineralData.min_tier) não sai
## com a espada. A rocha tirada soma volume por mineral e, a cada
## VOLUME_PER_ITEM metros cúbicos, solta um item (`loot`). Quando uma coluna do
## ladrilho fica livre até a altura de uma pessoa, o ladrilho vira túnel no
## layout (`opened`). Fora do bloco do andar a rocha não quebra.
##
## As paredes de tijolo das salas ficam na frente da rocha: a sala registra
## em `covers` a área de cada parede (add_cover), onde a rocha não é
## desenhada; a parede cai quando o golpe tira rocha de trás dela.
##
## Pelo shader (rock_mass.gdshader): COLOR é a cor do minério (alfa 1 no
## veio) e UV.x o quanto a rocha em volta já apanhou sem cair (rachaduras).

## Um golpe tirou rocha em `point`.
signal dug(point: Vector3, mineral: String)
## Juntou rocha bastante para um item: `amount` de `mineral` salta de `point`.
signal loot(point: Vector3, mineral: String, amount: int)
## Uma coluna do ladrilho ficou livre: ele virou túnel.
signal opened(tile: Vector2i)
## O golpe não fez nada: "bedrock" (fora do andar) ou "tier" (precisa de
## picareta melhor).
signal refused(point: Vector3, reason: String)

const STONE := "pedra"
const TILE := DungeonLayout.TILE
const VOXEL := 0.4
## Pontos na altura: de 0,2 m a 5,4 m. A última fileira é sempre rocha.
const HEIGHT := 14
const TOP := HEIGHT * VOXEL
const CHUNK := 8
## Quanta rocha (m³) dá um item.
const VOLUME_PER_ITEM := 1.5
## O golpe: raio da área (cresce com a força), quanto tira no meio e quanto a
## área se estica na altura (para abrir passagem de uma pessoa).
const DIG_RADIUS := 0.8
const DIG_RADIUS_PER_POWER := 0.03
const DIG_RADIUS_MAX := 1.3
const DIG_STRENGTH := 0.16
## Quanto do raio, a partir da borda, sai mais fraco; daí para dentro o golpe
## tira por igual (senão o pé da parede fica de pé e o túnel não abre).
const DIG_SOFT_EDGE := 0.4
## Quanto a rocha toda endurece a cada nível da masmorra depois do primeiro.
const HARDER_PER_LEVEL := 0.15
const DIG_STRETCH_Y := 2.3
## Para cima a área quase não se estica, para o túnel não virar um poço.
const DIG_STRETCH_UP := 1.1
## A primeira fileira, junto do chão, sai mais fácil (o túnel fica plano).
const FLOOR_BONUS := 2.5
## Fileiras que precisam estar livres para uma coluna contar como passagem
## (até 1,8 m).
const CLEAR_ROWS := 5
const SHADER := preload("res://scripts/world/rock_mass.gdshader")
const COLLISION_LAYER := DungeonTavern.WALL_LAYER | 1
const BEDROCK_THICKNESS := 8.0
const NO_TILE := Vector2i(-99999, -99999)
## O teto das salas de tijolo e dos bolsões.
const ROOM_CEILING := 2.4
## O quanto a parede das cavernas entra e sai, em metros, e a que distância da
## borda do ladrilho a passagem fica sempre livre.
const CAVE_LUMP := 0.75
const CAVE_CLEAR := 0.45
enum Space { ROCK, ROOM, CAVE }

var layout: DungeonLayout
## As paredes de tijolo na frente da rocha: [{"node": Node3D, "rect": Rect2
## (no chão, em x e z), "low" e "high": de que altura a que altura}].
var covers: Array[Dictionary] = []
## Pontos nas colunas x e z.
var columns := Vector2i.ZERO
var density := PackedFloat32Array()
var initial := PackedFloat32Array()
## Mineral -> m³ tirados que ainda não viraram item.
var removed: Dictionary = {}

var _material: ShaderMaterial
var _noise: FastNoiseLite
var _chunks: Dictionary = {}
var _shapes: Dictionary = {}
var _body: StaticBody3D
## O teto das salas mais altas: índice da sala -> metros (a do trono).
var _tall_rooms: Dictionary = {}
## Por ladrilho, com uma volta de rocha em torno do andar: que espaço é
## (Space) e a altura do teto dele.
var _spaces := PackedByteArray()
var _ceilings := PackedFloat32Array()
var _grid := Vector2i.ZERO
## A cor do veio de cada mineral (as threads leem daqui, não do Catalog).
var _vein_colors: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _built := false


func _init(p_layout: DungeonLayout, tall_rooms := {}) -> void:
	name = "RockMass"
	layout = p_layout
	_tall_rooms = tall_rooms
	for mineral in Catalog.minerals():
		if mineral.vein_color.a > 0.0:
			_vein_colors[mineral.id] = Color(mineral.vein_color, 1.0)
	_rng.seed = layout.seed_value + 77
	_noise = FastNoiseLite.new()
	_noise.seed = layout.seed_value
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.7
	_map_spaces()
	var span := DungeonLayout.GRID * DungeonLayout.CELL
	columns = Vector2i(roundi(span.x * TILE / VOXEL), roundi(span.y * TILE / VOXEL))
	_fill()


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("rock_albedo", VillageKit.texture("rock_face_03_diff"))
	_material.set_shader_parameter("rock_normal", VillageKit.texture("rock_face_03_nor_gl"))
	_material.set_shader_parameter("rock_tint", Vector3(0.82, 0.78, 0.74))
	_build_collision()
	# A malha sai no quadro seguinte, depois que as salas registraram as
	# paredes (add_cover), para não desenhar a rocha atrás delas.
	build_now.call_deferred()


## Monta a malha de todos os pedaços (uma vez; os testes chamam direto).
func build_now() -> void:
	if _built:
		return
	_built = true
	var count := _chunk_count()
	var chunks: Array = []
	for cx in range(count.x):
		for cz in range(count.y):
			# Pedaço sem nada aberto por perto é rocha pura: não tem superfície.
			if _near_open(Vector2i(cx, cz)):
				chunks.append(Vector2i(cx, cz))
	_rebuild_chunks(chunks)


## Refaz vários pedaços: a conta em paralelo, a malha e a colisão aqui.
func _rebuild_chunks(chunks: Array) -> void:
	var results: Array = []
	results.resize(chunks.size())
	_in_parallel(chunks.size(), func(index: int) -> void: results[index] = _compute_chunk(chunks[index]))
	for result: Dictionary in results:
		_apply_chunk(result)


## Quantas threads fazem a conta. Mais do que isso piora: elas disputam os
## mesmos vetores e, com 24, a conta sai mais lenta que numa só.
const THREADS := 4


## Roda task(0) a task(count - 1) nas threads do Godot e espera todas.
static func _in_parallel(count: int, task: Callable) -> void:
	if count <= 1:
		for index in range(count):
			task.call(index)
		return
	var group := WorkerThreadPool.add_group_task(task, count, THREADS, true)
	WorkerThreadPool.wait_for_group_task_completion(group)


func _near_open(chunk: Vector2i) -> bool:
	var low := Vector2i(floori((chunk.x * CHUNK - 2) * VOXEL / TILE) - 1, floori((chunk.y * CHUNK - 2) * VOXEL / TILE) - 1)
	var high := Vector2i(floori(((chunk.x + 1) * CHUNK + 2) * VOXEL / TILE) + 1, floori(((chunk.y + 1) * CHUNK + 2) * VOXEL / TILE) + 1)
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			if layout.is_open(Vector2i(x, y)):
				return true
	return false


# --- O campo ---------------------------------------------------------------------

func _index(x: int, y: int, z: int) -> int:
	return (z * columns.x + x) * HEIGHT + y


## O valor do ponto; embaixo do chão é ar, fora do andar e em cima é rocha.
func sample(x: int, y: int, z: int) -> float:
	if y < 0:
		return -1.0
	if y >= HEIGHT or x < 0 or z < 0 or x >= columns.x or z >= columns.y:
		return 1.0
	return density[_index(x, y, z)]


static func point_position(x: int, y: int, z: int) -> Vector3:
	return Vector3((x + 0.5) * VOXEL, (y + 0.5) * VOXEL, (z + 0.5) * VOXEL)


## Que espaço é cada ladrilho e o teto dele.
func _map_spaces() -> void:
	_grid = DungeonLayout.GRID * DungeonLayout.CELL + Vector2i.ONE * 2
	_spaces.resize(_grid.x * _grid.y)
	_ceilings.resize(_grid.x * _grid.y)
	_ceilings.fill(ROOM_CEILING)
	for tile: Vector2i in layout.floor_tiles:
		_spaces[_tile_index(tile)] = Space.CAVE
		_ceilings[_tile_index(tile)] = float(layout.cave.get(tile, ROOM_CEILING))
	for index in range(layout.rooms.size()):
		var rect: Rect2i = layout.rooms[index]["rect"]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				_spaces[_tile_index(Vector2i(x, y))] = Space.ROOM
				_ceilings[_tile_index(Vector2i(x, y))] = float(_tall_rooms.get(index, ROOM_CEILING))


func _tile_index(tile: Vector2i) -> int:
	return (tile.y + 1) * _grid.x + tile.x + 1


## A rocha começa cheia, menos nos espaços abertos. As salas têm a borda e o
## teto retos (a parede de tijolo cobre os lados); as cavernas, as galerias e os
## bolsões são calombudos, empurrados por um ruído.
func _fill() -> void:
	var rows: Array = []
	rows.resize(columns.y)
	_in_parallel(columns.y, func(z: int) -> void: rows[z] = _fill_row(z))
	for row: PackedFloat32Array in rows:
		density.append_array(row)
	initial = density.duplicate()


func _fill_row(z: int) -> PackedFloat32Array:
	var row := PackedFloat32Array()
	row.resize(columns.x * HEIGHT)
	row.fill(1.0)
	var pz := (z + 0.5) * VOXEL
	var tile_z := floori(pz / TILE)
	for x in range(columns.x):
		var px := (x + 0.5) * VOXEL
		var tile := Vector2i(floori(px / TILE), tile_z)
		var near := 0
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				near |= 1 << _spaces[_tile_index(tile + Vector2i(dx, dz))]
		var by_room := near & (1 << Space.ROOM) != 0
		var by_cave := near & (1 << Space.CAVE) != 0
		if not by_room and not by_cave:
			continue
		var room_side := _signed_distance(px, pz, tile, Space.ROOM) if by_room else TILE
		var cave_side := _signed_distance(px, pz, tile, Space.CAVE) if by_cave else TILE
		var room_top := _ceilings[_tile_index(tile)]
		var cave_top := _cave_ceiling(px, pz) if by_cave else 0.0
		for y in range(HEIGHT - 1):
			var py := (y + 0.5) * VOXEL
			var value := TILE
			if by_room:
				value = maxf(room_side, py - room_top)
			if by_cave:
				var lump := _noise.get_noise_3d(px, py, pz) * 0.35 + _noise.get_noise_3d(px * 0.3, py * 0.3, pz * 0.3) * 0.65
				var side := cave_side + lump * CAVE_LUMP
				if cave_side < -CAVE_CLEAR and py < 2.0:
					side = minf(side, -0.2)
				value = minf(value, maxf(side, py - cave_top + lump * 0.5))
			row[x * HEIGHT + y] = clampf(value / VOXEL, -1.0, 1.0)
	return row


## O teto da caverna no ponto, misturando os quatro ladrilhos em volta.
func _cave_ceiling(px: float, pz: float) -> float:
	var fx := px / TILE - 0.5
	var fz := pz / TILE - 0.5
	var x := floori(fx)
	var z := floori(fz)
	var near := lerpf(_ceilings[_tile_index(Vector2i(x, z))], _ceilings[_tile_index(Vector2i(x + 1, z))], fx - x)
	var far := lerpf(_ceilings[_tile_index(Vector2i(x, z + 1))], _ceilings[_tile_index(Vector2i(x + 1, z + 1))], fx - x)
	return lerpf(near, far, fz - z)


## Distância do ponto à borda dos espaços do tipo `kind` (negativa dentro).
func _signed_distance(px: float, pz: float, tile: Vector2i, kind: int) -> float:
	var inside := _spaces[_tile_index(tile)] == kind
	var best := TILE
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var other := tile + Vector2i(dx, dz)
			if (_spaces[_tile_index(other)] == kind) == inside:
				continue
			var qx := clampf(px, other.x * TILE, (other.x + 1) * TILE)
			var qz := clampf(pz, other.y * TILE, (other.y + 1) * TILE)
			best = minf(best, Vector2(px - qx, pz - qz).length())
	return -best if inside else best


## A altura do teto em cima do ponto (onde a rocha recomeça, subindo do chão).
func ceiling_at(point: Vector3) -> float:
	var height := 1.0
	while height < TOP and not is_solid(Vector3(point.x, height, point.z)):
		height += 0.1
	return height


## O valor no ponto do mundo, misturando os oito pontos em volta.
func density_at(point: Vector3) -> float:
	var fx := point.x / VOXEL - 0.5
	var fy := point.y / VOXEL - 0.5
	var fz := point.z / VOXEL - 0.5
	var x := floori(fx)
	var y := floori(fy)
	var z := floori(fz)
	var tx := fx - x
	var ty := fy - y
	var tz := fz - z
	var c00 := lerpf(sample(x, y, z), sample(x + 1, y, z), tx)
	var c10 := lerpf(sample(x, y + 1, z), sample(x + 1, y + 1, z), tx)
	var c01 := lerpf(sample(x, y, z + 1), sample(x + 1, y, z + 1), tx)
	var c11 := lerpf(sample(x, y + 1, z + 1), sample(x + 1, y + 1, z + 1), tx)
	return lerpf(lerpf(c00, c10, ty), lerpf(c01, c11, ty), tz)


func is_solid(point: Vector3) -> bool:
	return density_at(point) > 0.0


func in_span(point: Vector3) -> bool:
	return point.x >= 0.0 and point.z >= 0.0 and point.x < columns.x * VOXEL and point.z < columns.y * VOXEL


# --- Golpes ---------------------------------------------------------------------

## A dureza do ladrilho: a do mineral do veio, ou a da pedra.
func hardness_at(tile: Vector2i) -> float:
	var mineral := Catalog.mineral(mineral_at(tile))
	return maxi(mineral.hardness if mineral != null else 4, 1) * (1.0 + HARDER_PER_LEVEL * (layout.level - 1))


## A ferramenta mínima que tira a rocha do ladrilho.
func tier_at(tile: Vector2i) -> int:
	var mineral := Catalog.mineral(mineral_at(tile))
	return mineral.min_tier if mineral != null else 0


## O mineral do ladrilho: o veio, ou a pedra.
func mineral_at(tile: Vector2i) -> String:
	var vein := layout.vein_at(tile)
	return vein if not vein.is_empty() else STONE


## Onde a linha de `origin` para `direction` encosta na rocha, até `reach`
## metros: {"point", "tile", "mineral", "bedrock"}; vazio se não encosta (ou
## bate no chão).
func aim(origin: Vector3, direction: Vector3, reach: float) -> Dictionary:
	if direction.length() < 0.01:
		return {}
	var step := direction.normalized() * 0.05
	var point := origin
	var distance := 0.0
	while distance <= reach:
		if point.y < 0.0:
			return {}
		var tile := DungeonLayout.world_to_tile(point)
		if not in_span(point):
			return {"point": point, "tile": tile, "mineral": "", "bedrock": true}
		if density_at(point) > 0.0:
			return {"point": point, "tile": tile, "mineral": mineral_at(tile), "bedrock": false}
		point += step
		distance += 0.05
	return {}


## Um golpe com a força `power` de uma ferramenta de nível `tier` em `point`
## (na face da rocha). Tira rocha de uma área em volta, mais no meio. Devolve
## "dug", "tier", "bedrock" ou "" (não havia rocha).
func dig(point: Vector3, power: int, tier: int) -> String:
	if not in_span(point):
		_chips(point, 6, Color(0.5, 0.48, 0.5))
		refused.emit(point, "bedrock")
		return "bedrock"
	power = maxi(power, 1)
	var radius := minf(DIG_RADIUS + DIG_RADIUS_PER_POWER * power, DIG_RADIUS_MAX)
	var reach := Vector3(radius, radius * DIG_STRETCH_Y, radius)
	var low := Vector3i(floori((point.x - reach.x) / VOXEL), floori((point.y - reach.y) / VOXEL), floori((point.z - reach.z) / VOXEL))
	var high := Vector3i(ceili((point.x + reach.x) / VOXEL), ceili((point.y + reach.y) / VOXEL), ceili((point.z + reach.z) / VOXEL))
	var touched := false
	var too_hard := false
	var gained: Dictionary = {}
	var freed: Array[Vector3] = []
	var opened_tiles: Dictionary = {}
	for z in range(maxi(low.z, 0), mini(high.z + 1, columns.y)):
		for x in range(maxi(low.x, 0), mini(high.x + 1, columns.x)):
			var tile := Vector2i(floori((x + 0.5) * VOXEL / TILE), floori((z + 0.5) * VOXEL / TILE))
			var mineral_id := mineral_at(tile)
			var mineral := Catalog.mineral(mineral_id)
			var hardness := hardness_at(tile)
			var blocked := tier < (mineral.min_tier if mineral != null else 0)
			for y in range(maxi(low.y, 0), mini(high.y + 1, HEIGHT - 1)):
				var spot := point_position(x, y, z)
				var offset := spot - point
				var stretch := DIG_STRETCH_UP if offset.y > 0.0 else DIG_STRETCH_Y
				var falloff := 1.0 - Vector3(offset.x, offset.y / stretch, offset.z).length() / radius
				if falloff <= 0.0:
					continue
				falloff = minf(falloff / DIG_SOFT_EDGE, 1.0)
				var index := _index(x, y, z)
				var before := density[index]
				if before <= -1.0:
					continue
				if blocked:
					too_hard = too_hard or before > 0.0
					continue
				var rough := 0.7 + 0.6 * (_noise.get_noise_3d(spot.x * 2.3, spot.y * 2.3, spot.z * 2.3) * 0.5 + 0.5)
				var amount := DIG_STRENGTH * power * 4.0 / hardness * falloff * rough
				if y == 0:
					amount *= FLOOR_BONUS
				var after := maxf(before - amount, -1.0)
				density[index] = after
				touched = touched or before > 0.0
				if before > 0.0 and after <= 0.0:
					gained[mineral_id] = float(gained.get(mineral_id, 0.0)) + VOXEL * VOXEL * VOXEL
					freed.append(spot)
					opened_tiles[tile] = true
	if not touched:
		if too_hard:
			_chips(point, 8, Color(1.0, 0.85, 0.5))
			refused.emit(point, "tier")
			return "tier"
		return ""
	var dirty: Dictionary = {}
	_mark_dirty(dirty, low.x - 1, low.z - 1, high.x + 1, high.z + 1)
	_drop_covers(freed, dirty)
	_rebuild_chunks(dirty.keys())
	var hit_mineral := mineral_at(DungeonLayout.world_to_tile(point))
	var chip_mineral := Catalog.mineral(hit_mineral)
	var chip_color := chip_mineral.vein_color if chip_mineral != null and chip_mineral.vein_color.a > 0.0 else Color(0.72, 0.66, 0.6)
	_chips(point, 16, chip_color)
	dug.emit(point, hit_mineral)
	for mineral_id in gained:
		removed[mineral_id] = float(removed.get(mineral_id, 0.0)) + float(gained[mineral_id])
		while float(removed[mineral_id]) >= VOLUME_PER_ITEM:
			removed[mineral_id] = float(removed[mineral_id]) - VOLUME_PER_ITEM
			var mineral := Catalog.mineral(mineral_id)
			var item := mineral.drop_id() if mineral != null else STONE
			loot.emit(point, item, mineral.roll_yield(_rng) if item != STONE else 1)
	for tile: Vector2i in opened_tiles:
		if layout.is_rock(tile) and _tile_clear(tile):
			layout.mine(tile)
			opened.emit(tile)
	return "dug"


## A coluna do meio do ladrilho está livre do chão até a altura de uma
## pessoa (o túnel já chegou ao meio dele).
func _tile_clear(tile: Vector2i) -> bool:
	var per_tile := roundi(TILE / VOXEL)
	for x in range(tile.x * per_tile + per_tile / 2, tile.x * per_tile + per_tile / 2 + 1):
		for z in range(tile.y * per_tile + per_tile / 2, tile.y * per_tile + per_tile / 2 + 1):
			var clear := true
			for y in range(CLEAR_ROWS):
				if sample(x, y, z) > 0.0:
					clear = false
					break
			if clear:
				return true
	return false


## Quanto do ladrilho ainda é rocha (0 a 1), contando as fileiras de baixo.
func solid_fraction(tile: Vector2i) -> float:
	var per_tile := roundi(TILE / VOXEL)
	var solid := 0
	for x in range(tile.x * per_tile, (tile.x + 1) * per_tile):
		for z in range(tile.y * per_tile, (tile.y + 1) * per_tile):
			for y in range(CLEAR_ROWS):
				solid += 1 if sample(x, y, z) > 0.0 else 0
	return float(solid) / float(per_tile * per_tile * CLEAR_ROWS)


## Uma parede de tijolo na frente da rocha: a área dela no chão (x, z) e de que
## altura a que altura ela vai.
func add_cover(node: Node3D, rect: Rect2, low := 0.0, high := ROOM_CEILING) -> void:
	covers.append({"node": node, "rect": rect, "low": low, "high": high})


func _drop_covers(freed: Array[Vector3], dirty: Dictionary) -> void:
	if freed.is_empty():
		return
	for index in range(covers.size() - 1, -1, -1):
		var cover: Dictionary = covers[index]
		var area: Rect2 = cover["rect"]
		var rect := area.grow(0.25)
		for spot in freed:
			if spot.y > float(cover["low"]) and spot.y < float(cover["high"]) and rect.has_point(Vector2(spot.x, spot.z)):
				var node: Node3D = cover["node"]
				if is_instance_valid(node):
					node.queue_free()
				covers.remove_at(index)
				_mark_dirty(dirty, floori(area.position.x / VOXEL) - 1, floori(area.position.y / VOXEL) - 1, ceili(area.end.x / VOXEL) + 1, ceili(area.end.y / VOXEL) + 1)
				break


# --- Malha ----------------------------------------------------------------------

func _chunk_count() -> Vector2i:
	return Vector2i(ceili(float(columns.x) / CHUNK), ceili(float(columns.y) / CHUNK))


func _mark_dirty(dirty: Dictionary, x0: int, z0: int, x1: int, z1: int) -> void:
	var count := _chunk_count()
	for cx in range(clampi(floori(float(x0) / CHUNK), 0, count.x - 1), clampi(floori(float(x1) / CHUNK), 0, count.x - 1) + 1):
		for cz in range(clampi(floori(float(z0) / CHUNK), 0, count.y - 1), clampi(floori(float(z1) / CHUNK), 0, count.y - 1) + 1):
			dirty[Vector2i(cx, cz)] = true


const _AXES: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]
## Os quatro cubos em volta de uma aresta que sai do ponto, em ordem (somados
## ao ponto e menos 1, dão o canto de menor índice de cada cubo).
const _RINGS := [
	[Vector3i(1, 0, 0), Vector3i(1, 1, 0), Vector3i(1, 1, 1), Vector3i(1, 0, 1)],
	[Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(1, 1, 1), Vector3i(0, 1, 1)],
	[Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(1, 1, 1), Vector3i(0, 1, 1)],
]
## Para que lado o produto vetorial do anel aponta (x: +x, y: -y, z: +z); o
## Godot desenha a frente do triângulo em sentido horário, e o produto dela
## aponta para dentro da rocha.
const _CROSS_SIGN: Array[int] = [1, -1, 1]
const _CORNERS: Array[Vector3i] = [
	Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0),
	Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1),
]
const _EDGES: Array[Vector2i] = [
	Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7),
	Vector2i(0, 2), Vector2i(1, 3), Vector2i(4, 6), Vector2i(5, 7),
	Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7),
]


## A conta da malha e da colisão de um pedaço: um vértice em cada cubo de oito
## pontos que tem rocha e ar (no meio de onde a superfície corta as arestas) e
## um quadrado em cada aresta que vai da rocha ao ar. Roda fora da thread
## principal: só lê o campo, não mexe em nó nem em recurso. Devolve o que
## _apply_chunk põe na cena.
func _compute_chunk(chunk: Vector2i) -> Dictionary:
	var count := _chunk_count()
	# Os pontos donos das arestas deste pedaço (os pedaços da beira levam
	# também a borda do andar).
	var p_min := Vector3i(chunk.x * CHUNK - (1 if chunk.x == 0 else 0), -1, chunk.y * CHUNK - (1 if chunk.y == 0 else 0))
	var p_max := Vector3i(mini((chunk.x + 1) * CHUNK, columns.x) - 1, HEIGHT - 1, mini((chunk.y + 1) * CHUNK, columns.y) - 1)
	# Os valores de p_min - 1 a p_max + 1, num vetor local.
	var base := p_min - Vector3i.ONE
	var dims := p_max - p_min + Vector3i(3, 3, 3)
	var local := PackedFloat32Array()
	local.resize(dims.x * dims.y * dims.z)
	var has_air := false
	for lz in range(dims.z):
		for lx in range(dims.x):
			for ly in range(dims.y):
				var y := base.y + ly
				var value := sample(base.x + lx, y, base.z + lz)
				local[(lz * dims.x + lx) * dims.y + ly] = value
				if value <= 0.0 and y >= 0 and y < HEIGHT:
					has_air = true
	var faces := PackedVector3Array()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	if has_air:
		var cell_dims := dims - Vector3i.ONE
		var cell_vertex := PackedInt32Array()
		cell_vertex.resize(cell_dims.x * cell_dims.y * cell_dims.z)
		cell_vertex.fill(-1)
		var hidden := _covers_in(p_min, p_max)
		var stride := dims.y
		for pz in range(p_min.z, p_max.z + 1):
			for px in range(p_min.x, p_max.x + 1):
				var column := ((pz - base.z) * dims.x + (px - base.x)) * stride - base.y
				for py in range(p_min.y, p_max.y + 1):
					var d0 := local[column + py]
					var solid := d0 > 0.0
					for axis in range(3):
						var d1: float
						if axis == 0:
							d1 = local[column + stride + py]
						elif axis == 1:
							# Sem tampa embaixo: o chão é do andar.
							if py < 0 or py >= HEIGHT - 1:
								continue
							d1 = local[column + py + 1]
						else:
							d1 = local[column + dims.x * stride + py]
						if solid == (d1 > 0.0):
							continue
						var l := Vector3i(px, py, pz) - base
						var corners: Array[int] = []
						for offset: Vector3i in _RINGS[axis]:
							var c := l + offset - Vector3i.ONE
							var cell_index := (c.z * cell_dims.x + c.x) * cell_dims.y + c.y
							var v := cell_vertex[cell_index]
							if v < 0:
								v = _cell_vertex(local, dims, base, c, vertices, normals, colors, uvs)
								cell_vertex[cell_index] = v
							corners.append(v)
						if _CROSS_SIGN[axis] * (1 if solid else -1) > 0:
							corners = [corners[0], corners[3], corners[2], corners[1]]
						var a := vertices[corners[0]]
						var b := vertices[corners[1]]
						var c2 := vertices[corners[2]]
						var d := vertices[corners[3]]
						faces.append_array([a, b, c2, a, c2, d])
						if not hidden.is_empty() and _is_hidden((a + b + c2 + d) * 0.25, hidden):
							continue
						indices.append_array([corners[0], corners[1], corners[2], corners[0], corners[2], corners[3]])
	var arrays := []
	if not indices.is_empty():
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
	return {"chunk": chunk, "arrays": arrays, "faces": faces}


## O vértice do cubo `cell` (índice local do canto menor): devolve o número dele.
func _cell_vertex(local: PackedFloat32Array, dims: Vector3i, base: Vector3i, cell: Vector3i, vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array) -> int:
	var values: Array[float] = []
	for corner in _CORNERS:
		var l := cell + corner
		values.append(local[(l.z * dims.x + l.x) * dims.y + l.y])
	var sum := Vector3.ZERO
	var crossings := 0
	for edge in _EDGES:
		var d0: float = values[edge.x]
		var d1: float = values[edge.y]
		if (d0 > 0.0) == (d1 > 0.0):
			continue
		sum += Vector3(_CORNERS[edge.x]).lerp(Vector3(_CORNERS[edge.y]), d0 / (d0 - d1))
		crossings += 1
	var inside := sum / maxi(crossings, 1) if crossings > 0 else Vector3.ONE * 0.5
	var world_cell := base + cell
	var position := (Vector3(world_cell) + Vector3.ONE * 0.5 + inside) * VOXEL
	var gradient := Vector3(
		(values[1] - values[0]) + (values[3] - values[2]) + (values[5] - values[4]) + (values[7] - values[6]),
		(values[2] - values[0]) + (values[3] - values[1]) + (values[6] - values[4]) + (values[7] - values[5]),
		(values[4] - values[0]) + (values[5] - values[1]) + (values[6] - values[2]) + (values[7] - values[3]))
	var normal := -gradient.normalized() if gradient.length() > 0.0001 else Vector3.UP
	# O mineral e o estrago vêm do ponto de rocha mais firme do cubo.
	var best := 0
	for i in range(8):
		if values[i] > values[best]:
			best = i
	var solid := world_cell + _CORNERS[best]
	var tile := Vector2i(floori((solid.x + 0.5) * VOXEL / TILE), floori((solid.z + 0.5) * VOXEL / TILE))
	var ore: Color = _vein_colors.get(layout.vein_at(tile), Color(0, 0, 0, 0))
	var hurt := 0.0
	if solid.x >= 0 and solid.z >= 0 and solid.x < columns.x and solid.z < columns.y and solid.y >= 0 and solid.y < HEIGHT:
		var index := _index(solid.x, solid.y, solid.z)
		if initial[index] > 0.0:
			hurt = clampf(1.0 - density[index] / initial[index], 0.0, 1.0)
	vertices.append(position)
	normals.append(normal)
	colors.append(ore)
	uvs.append(Vector2(hurt, 0.0))
	return vertices.size() - 1


## As paredes que caem neste pedaço.
func _covers_in(p_min: Vector3i, p_max: Vector3i) -> Array[Dictionary]:
	var bounds := Rect2(Vector2(p_min.x, p_min.z) * VOXEL, Vector2(p_max.x - p_min.x + 2, p_max.z - p_min.z + 2) * VOXEL).grow(VOXEL)
	var found: Array[Dictionary] = []
	for cover in covers:
		if bounds.intersects(cover["rect"]):
			found.append(cover)
	return found


## A parede esconde a face da rocha (menos o teto, que fica logo acima dela).
func _is_hidden(center: Vector3, hidden: Array[Dictionary]) -> bool:
	for cover in hidden:
		if center.y > float(cover["low"]) and center.y < float(cover["high"]) - 0.1 and (cover["rect"] as Rect2).has_point(Vector2(center.x, center.z)):
			return true
	return false


## Põe na cena o que _compute_chunk calculou.
func _apply_chunk(result: Dictionary) -> void:
	var chunk: Vector2i = result["chunk"]
	var arrays: Array = result["arrays"]
	var faces: PackedVector3Array = result["faces"]
	var instance: MeshInstance3D = _chunks.get(chunk)
	if arrays.is_empty():
		if instance != null:
			instance.mesh = null
	else:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if instance == null:
			instance = MeshInstance3D.new()
			instance.name = "Rock_%d_%d" % [chunk.x, chunk.y]
			instance.material_override = _material
			add_child(instance)
			_chunks[chunk] = instance
		instance.mesh = mesh
	var shape: CollisionShape3D = _shapes.get(chunk)
	if faces.is_empty():
		if shape != null:
			shape.disabled = true
		return
	if shape == null:
		shape = CollisionShape3D.new()
		shape.name = "Rock_%d_%d" % [chunk.x, chunk.y]
		_body.add_child(shape)
		_shapes[chunk] = shape
	var concave := ConcavePolygonShape3D.new()
	concave.backface_collision = true
	concave.set_faces(faces)
	shape.shape = concave
	shape.disabled = false


# --- Colisão --------------------------------------------------------------------

## O corpo da rocha (as formas de cada pedaço entram nele) e quatro paredões
## em volta do andar.
func _build_collision() -> void:
	_body = StaticBody3D.new()
	_body.name = "RockCollision"
	_body.collision_layer = COLLISION_LAYER
	_body.collision_mask = 0
	add_child(_body)
	var span := Vector2(columns) * VOXEL
	var walls := [
		[Vector3(-BEDROCK_THICKNESS * 0.5, 0.0, span.y * 0.5), Vector3(BEDROCK_THICKNESS, TOP, span.y + BEDROCK_THICKNESS * 2.0)],
		[Vector3(span.x + BEDROCK_THICKNESS * 0.5, 0.0, span.y * 0.5), Vector3(BEDROCK_THICKNESS, TOP, span.y + BEDROCK_THICKNESS * 2.0)],
		[Vector3(span.x * 0.5, 0.0, -BEDROCK_THICKNESS * 0.5), Vector3(span.x, TOP, BEDROCK_THICKNESS)],
		[Vector3(span.x * 0.5, 0.0, span.y + BEDROCK_THICKNESS * 0.5), Vector3(span.x, TOP, BEDROCK_THICKNESS)],
	]
	for wall in walls:
		var shape := CollisionShape3D.new()
		var wall_box := BoxShape3D.new()
		wall_box.size = wall[1]
		shape.shape = wall_box
		shape.position = wall[0] + Vector3(0.0, TOP * 0.5, 0.0)
		_body.add_child(shape)


# --- Lascas ---------------------------------------------------------------------

func _chips(point: Vector3, amount: int, color: Color) -> void:
	if not is_inside_tree():
		return
	var particles := CPUParticles3D.new()
	particles.name = "Chips"
	particles.position = point
	particles.one_shot = true
	particles.explosiveness = 0.95
	particles.amount = amount
	particles.lifetime = 0.9
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.15
	particles.direction = Vector3.UP
	particles.spread = 75.0
	particles.initial_velocity_min = 1.2
	particles.initial_velocity_max = 3.2
	particles.gravity = Vector3(0.0, -9.0, 0.0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.4
	var chip := BoxMesh.new()
	chip.size = Vector3.ONE * 0.06
	chip.material = CaveDressing.plain(color, 1.0)
	particles.mesh = chip
	add_child(particles)
	particles.emitting = true
	# Poeira que fica no ar um instante.
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	dust.position = point
	dust.one_shot = true
	dust.explosiveness = 0.8
	dust.amount = 8
	dust.lifetime = 1.2
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.2
	dust.direction = Vector3.UP
	dust.spread = 180.0
	dust.initial_velocity_min = 0.2
	dust.initial_velocity_max = 0.6
	dust.gravity = Vector3(0.0, -0.3, 0.0)
	dust.scale_amount_min = 1.0
	dust.scale_amount_max = 2.2
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE * 0.22
	var puff_material := StandardMaterial3D.new()
	puff_material.albedo_color = Color(0.62, 0.57, 0.52, 0.28)
	puff_material.albedo_texture = _puff_texture()
	puff_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	puff.material = puff_material
	dust.mesh = puff
	add_child(dust)
	dust.emitting = true
	# Ligado direto neles: se a cena sair antes, não sobra nada para apagar.
	var timer := get_tree().create_timer(1.6)
	timer.timeout.connect(particles.queue_free)
	timer.timeout.connect(dust.queue_free)


static var _puff: GradientTexture2D


## Uma mancha redonda que some nas bordas (a poeira).
static func _puff_texture() -> GradientTexture2D:
	if _puff == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		_puff = GradientTexture2D.new()
		_puff.gradient = gradient
		_puff.fill = GradientTexture2D.FILL_RADIAL
		_puff.fill_from = Vector2(0.5, 0.5)
		_puff.fill_to = Vector2(1.0, 0.5)
		_puff.width = 64
		_puff.height = 64
	return _puff
