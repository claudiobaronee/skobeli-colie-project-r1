class_name DungeonLayout
extends RefCounted
## A planta de um andar da masmorra, só com dados (sem nós), para poder ser
## testada sem abrir a cena. A mesma semente dá sempre o mesmo andar.
##
## O andar é um bloco de rocha maciça dividido numa grade de células. Dentro
## dele há dois tipos de espaço aberto:
## - as cavernas naturais (`caverns`): salões tortos, de teto alto, ligados por
##   galerias (`cave`), com voltas e becos sem saída. A sala de entrada tem uma
##   passagem para elas, então dá para explorar bastante sem cavar;
## - as salas de tijolo (`rooms`), que continuam soltas dentro da rocha: entre
##   elas e as galerias sempre sobra rocha, e só se chega cavando (RockMass).
##   A mais longe da entrada é a do baú.
##
## Toda a rocha se minera (`rock`, ladrilho -> veio). Os veios de minério vêm
## em bolos de alguns blocos, sorteados com a chance de cada MineralData, e as
## cavernas de cristal têm um filão do minério mais novo do nível na parede. Em
## células vazias pode haver um bolsão: uma caverninha com um baú pequeno, que
## só se acha cavando. Uma delas é a câmara selada (`vault`), cercada por uma
## rocha dura que só a picareta de uma era mais nova quebra (o "seal" de
## DungeonLevels). Fora do bloco é rocha que não se quebra.
##
## Tudo é medido em ladrilhos de TILE metros: (x, y) do ladrilho vira (x, z)
## no mundo.

const TILE := 2.0
## Quantas células o andar tem (colunas, linhas).
const GRID := Vector2i(6, 4)
## Ladrilhos por célula; a sala fica num canto sorteado dentro dela, com rocha
## de folga em cada lado. O último ladrilho de cada célula fica sempre longe das
## salas: por ali uma galeria sempre consegue passar.
const CELL := 10
const MIN_ROOMS := 9
const MAX_ROOMS := 11
## Lados das salas, em ladrilhos (a entrada e a do baú têm tamanho fixo).
const ROOM_MIN := 4
const ROOM_MAX := 6
const SPECIAL_ROOM := 5
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
## Bolsões: quantos no máximo e o lado.
const MAX_POCKETS := 3
const POCKET_SIZE := 3
## Quantos blocos tem um bolo de minério.
const VEIN_MIN := 2
const VEIN_MAX := 5
## As cavernas naturais: quantas, o raio (em ladrilhos) e a altura do teto no
## meio (em metros). Junto da parede o teto desce a CAVE_LOW.
const MIN_CAVERNS := 6
const MAX_CAVERNS := 8
const CAVERN_RADIUS_MIN := 3.2
const CAVERN_RADIUS_MAX := 5.2
const CAVERN_HEIGHT_MIN := 3.6
const CAVERN_HEIGHT_MAX := 5.0
const CAVE_LOW := 2.6
## Quanto o teto sobe a cada ladrilho para longe da parede.
const CAVE_RISE := 0.7
## O que há em cada caverna (CaveHalls enfeita, DungeonRun põe o que se acha).
const CAVERN_KINDS: Array[String] = ["crystals", "lake", "mushrooms", "camp"]
## A chance de cada ladrilho da parede de uma caverna de cristal ter o filão.
const LODE_CHANCE := 0.35
## Galerias que não levam a lugar nenhum.
const MIN_DEAD_ENDS := 2
const MAX_DEAD_ENDS := 4

var seed_value := 0
## O nível da masmorra (DungeonLevels): decide que minérios aparecem.
var level := 1
## Cada sala: {"cell": Vector2i, "rect": Rect2i (ladrilhos), "kind": "entrance",
## "fight" ou "treasure", "depth": células até a entrada}.
var rooms: Array[Dictionary] = []
## Ladrilhos abertos (Vector2i -> true): salas, bolsões e o que já foi cavado.
var floor_tiles: Dictionary = {}
## Os ladrilhos cavados nesta descida (Vector2i -> true).
var dug: Dictionary = {}
var entrance := 0
var treasure := 0
## A rocha que se minera: Vector2i -> o veio do bloco (id de um MineralData;
## "" é só pedra). Sai daqui ao ser minerada.
var rock: Dictionary = {}
## Os bolsões escondidos: {"cell": Vector2i, "rect": Rect2i}.
var pockets: Array[Dictionary] = []
## O chão das cavernas e galerias: Vector2i -> a altura do teto ali, em metros.
var cave: Dictionary = {}
## Os salões das cavernas: {"center": Vector2i, "tiles": Array[Vector2i],
## "kind": um de CAVERN_KINDS, "height": o teto no meio, "depth": células até
## a entrada}.
var caverns: Array[Dictionary] = []
## A câmara selada: {"cell": Vector2i, "rect": Rect2i, "rock": o id do mineral
## duro em volta}.
var vault: Dictionary = {}


static func generate(p_seed: int, p_level := 1) -> DungeonLayout:
	var layout := DungeonLayout.new()
	layout.seed_value = p_seed
	layout.level = p_level
	layout._build()
	return layout


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cells: Array[Vector2i] = []
	for x in range(GRID.x):
		for y in range(GRID.y):
			cells.append(Vector2i(x, y))
	var start := Vector2i(0, rng.randi_range(0, GRID.y - 1))
	cells.erase(start)
	_shuffle(cells, rng)
	var count := rng.randi_range(MIN_ROOMS, MAX_ROOMS)
	var room_cells: Array[Vector2i] = [start]
	room_cells.append_array(cells.slice(0, count - 1))
	for cell in room_cells:
		rooms.append({"cell": cell, "depth": absi(cell.x - start.x) + absi(cell.y - start.y)})
	entrance = 0
	# O baú fica na sala mais longe da entrada (em linha reta, em células).
	treasure = 0
	for index in range(rooms.size()):
		var far := Vector2(rooms[index]["cell"] - start).length()
		if far > Vector2(rooms[treasure]["cell"] - start).length():
			treasure = index
	for index in range(rooms.size()):
		var special := index == entrance or index == treasure
		var size := Vector2i(SPECIAL_ROOM, SPECIAL_ROOM)
		if not special:
			size = Vector2i(rng.randi_range(ROOM_MIN, ROOM_MAX), rng.randi_range(ROOM_MIN, ROOM_MAX))
		var cell: Vector2i = rooms[index]["cell"]
		var corner := cell * CELL + Vector2i(rng.randi_range(1, CELL - 2 - size.x), rng.randi_range(1, CELL - 2 - size.y))
		var rect := Rect2i(corner, size)
		rooms[index]["rect"] = rect
		rooms[index]["kind"] = "entrance" if index == entrance else ("treasure" if index == treasure else "fight")
		_open_rect(rect)
	var empty_cells: Array = cells.slice(count - 1)
	_add_vault(rng, empty_cells)
	_add_pockets(rng, empty_cells)
	_add_caves(rng, empty_cells, start)
	var span := GRID * CELL
	for x in range(span.x):
		for y in range(span.y):
			var tile := Vector2i(x, y)
			if not floor_tiles.has(tile):
				rock[tile] = ""
	_seal_vault()
	_add_lodes(rng)
	_add_veins(rng)


func _open_rect(rect: Rect2i) -> void:
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			floor_tiles[Vector2i(x, y)] = true


## Bolsões: uma caverninha numa célula sem sala, longe da entrada.
func _add_pockets(rng: RandomNumberGenerator, empty_cells: Array) -> void:
	var options: Array[Vector2i] = []
	for cell: Vector2i in empty_cells:
		if cell.x > 0:
			options.append(cell)
	_shuffle(options, rng)
	for cell: Vector2i in options.slice(0, rng.randi_range(1, MAX_POCKETS)):
		empty_cells.erase(cell)
		var corner := cell * CELL + Vector2i(rng.randi_range(2, CELL - 2 - POCKET_SIZE), rng.randi_range(2, CELL - 2 - POCKET_SIZE))
		var rect := Rect2i(corner, Vector2i(POCKET_SIZE, POCKET_SIZE))
		pockets.append({"cell": cell, "rect": rect})
		_open_rect(rect)


## A câmara selada: a célula vazia mais à direita, com folga para o anel de
## rocha dura.
func _add_vault(rng: RandomNumberGenerator, empty_cells: Array) -> void:
	var best: Vector2i = empty_cells[0]
	for cell: Vector2i in empty_cells:
		if cell.x > best.x:
			best = cell
	empty_cells.erase(best)
	var last := CELL - 3 - POCKET_SIZE
	var corner := best * CELL + Vector2i(rng.randi_range(3, last), rng.randi_range(3, last))
	var rect := Rect2i(corner, Vector2i(POCKET_SIZE, POCKET_SIZE))
	vault = {"cell": best, "rect": rect, "rock": String(DungeonLevels.get_level(level)["seal"])}
	_open_rect(rect)


## O anel de rocha dura em volta da câmara.
func _seal_vault() -> void:
	var ring := (vault["rect"] as Rect2i).grow(1)
	for x in range(ring.position.x, ring.end.x):
		for y in range(ring.position.y, ring.end.y):
			if rock.has(Vector2i(x, y)):
				rock[Vector2i(x, y)] = vault["rock"]


# --- Cavernas -------------------------------------------------------------------

## Os salões naturais nas células que sobraram, as galerias que os ligam entre
## si e à sala de entrada, algumas voltas e uns becos sem saída.
func _add_caves(rng: RandomNumberGenerator, empty_cells: Array, start: Vector2i) -> void:
	var blocked := _cave_limits()
	var shape := FastNoiseLite.new()
	shape.seed = seed_value + 501
	shape.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	shape.frequency = 0.16
	var options := empty_cells.duplicate()
	_shuffle(options, rng)
	# Os tipos se revezam: com MIN_CAVERNS cavernas, há sempre um de cada.
	var kinds: Array = CAVERN_KINDS.duplicate()
	_shuffle(kinds, rng)
	for cell: Vector2i in options.slice(0, rng.randi_range(MIN_CAVERNS, MAX_CAVERNS)):
		var center := cell * CELL + Vector2i(rng.randi_range(4, CELL - 5), rng.randi_range(4, CELL - 5))
		var radius := rng.randf_range(CAVERN_RADIUS_MIN, CAVERN_RADIUS_MAX)
		caverns.append({
			"center": center,
			"tiles": _blob(center, radius, blocked, shape),
			"kind": kinds[caverns.size() % kinds.size()],
			"height": rng.randf_range(CAVERN_HEIGHT_MIN, CAVERN_HEIGHT_MAX),
			"depth": absi(cell.x - start.x) + absi(cell.y - start.y),
		})
	_connect_caves(rng, blocked, shape)
	_raise_ceilings()


## Onde uma caverna não pode entrar: as salas, os bolsões e a câmara, com a
## rocha em volta deles, e a borda do bloco.
func _cave_limits() -> Dictionary:
	var blocked := {}
	var areas: Array[Rect2i] = [(vault["rect"] as Rect2i).grow(2)]
	for room in rooms:
		areas.append((room["rect"] as Rect2i).grow(1))
	for pocket in pockets:
		areas.append((pocket["rect"] as Rect2i).grow(1))
	var span := GRID * CELL
	areas.append(Rect2i(0, 0, span.x, 1))
	areas.append(Rect2i(0, 0, 1, span.y))
	for area in areas:
		for x in range(area.position.x, area.end.x):
			for y in range(area.position.y, area.end.y):
				blocked[Vector2i(x, y)] = true
	return blocked


## Um salão torto: o que se alcança do meio sem sair de um círculo cuja borda
## o ruído empurra. Onde o ruído é alto sobra uma coluna de rocha no meio.
func _blob(center: Vector2i, radius: float, blocked: Dictionary, shape: FastNoiseLite) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	var seen := {center: true}
	var queue: Array[Vector2i] = [center]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		tiles.append(tile)
		_open_cave(tile)
		for step in DIRECTIONS:
			var next := tile + step
			if seen.has(next) or blocked.has(next) or not in_bounds(next):
				continue
			seen[next] = true
			var far := Vector2(next - center).length()
			var pillar := far > 1.8 and shape.get_noise_2d(next.x * 4.0, next.y * 4.0) > 0.42
			if not pillar and far <= radius * (1.0 + shape.get_noise_2d(next.x, next.y) * 0.7):
				queue.append(next)
	return tiles


## As galerias: da entrada à caverna mais perto, cada caverna à mais perto das
## já ligadas, duas voltas a mais e os becos.
func _connect_caves(rng: RandomNumberGenerator, blocked: Dictionary, shape: FastNoiseLite) -> void:
	var span := GRID * CELL
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, span)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for x in range(span.x):
		for y in range(span.y):
			var tile := Vector2i(x, y)
			# O custo que o ruído dá a cada ladrilho entorta o caminho.
			grid.set_point_weight_scale(tile, 1.0 + 6.0 * (shape.get_noise_2d(x * 1.7 + 300.0, y * 1.7) * 0.5 + 0.5))
			grid.set_point_solid(tile, blocked.has(tile))
	# A passagem na parede direita da sala de entrada.
	var rect: Rect2i = rooms[entrance]["rect"]
	var door := Vector2i(rect.end.x, rect.position.y + rng.randi_range(1, rect.size.y - 2))
	_open_cave(door)
	var linked: Array[Vector2i] = [door + Vector2i.RIGHT]
	var waiting: Array[Vector2i] = []
	for cavern in caverns:
		waiting.append(cavern["center"])
	while not waiting.is_empty():
		var from := linked[0]
		var to := waiting[0]
		for a in linked:
			for b in waiting:
				if (a - b).length_squared() < (from - to).length_squared():
					from = a
					to = b
		_gallery(grid, from, to, blocked, rng)
		waiting.erase(to)
		linked.append(to)
	for i in range(2):
		var a: Vector2i = caverns[rng.randi_range(0, caverns.size() - 1)]["center"]
		var b: Vector2i = caverns[rng.randi_range(0, caverns.size() - 1)]["center"]
		if a != b:
			_gallery(grid, a, b, blocked, rng)
	for i in range(rng.randi_range(MIN_DEAD_ENDS, MAX_DEAD_ENDS)):
		var from: Vector2i = caverns[rng.randi_range(0, caverns.size() - 1)]["center"]
		# O último ladrilho de uma célula: nunca cai numa sala.
		var to := Vector2i(rng.randi_range(1, GRID.x), rng.randi_range(1, GRID.y)) * CELL - Vector2i.ONE
		_gallery(grid, from, to, blocked, rng)


## Uma galeria de dois ladrilhos de largura, que às vezes alarga ou aperta.
func _gallery(grid: AStarGrid2D, from: Vector2i, to: Vector2i, blocked: Dictionary, rng: RandomNumberGenerator) -> void:
	for tile: Vector2i in grid.get_id_path(from, to):
		_open_cave(tile)
		var roll := rng.randf()
		var steps: Array[Vector2i] = []
		if roll < 0.75:
			steps.append_array([Vector2i.RIGHT, Vector2i.DOWN])
		if roll < 0.12:
			steps.append_array([Vector2i.LEFT, Vector2i.UP])
		for step in steps:
			var side := tile + step
			if in_bounds(side) and not blocked.has(side):
				_open_cave(side)


func _open_cave(tile: Vector2i) -> void:
	cave[tile] = CAVE_LOW
	floor_tiles[tile] = true


## O teto sobe para longe das paredes, até a altura do salão.
func _raise_ceilings() -> void:
	var limits := {}
	for cavern in caverns:
		for tile: Vector2i in cavern["tiles"]:
			limits[tile] = cavern["height"]
	# A distância de cada ladrilho à parede, em ladrilhos (busca em largura).
	var distance := {}
	var queue: Array[Vector2i] = []
	for tile: Vector2i in cave:
		for step in DIRECTIONS:
			if not cave.has(tile + step):
				distance[tile] = 0
				queue.append(tile)
				break
	var head := 0
	while head < queue.size():
		var tile := queue[head]
		head += 1
		for step in DIRECTIONS:
			var next := tile + step
			if cave.has(next) and not distance.has(next):
				distance[next] = int(distance[tile]) + 1
				queue.append(next)
	for tile: Vector2i in cave:
		cave[tile] = minf(CAVE_LOW + CAVE_RISE * int(distance.get(tile, 0)), float(limits.get(tile, CAVE_LOW + 0.5)))


## O filão das cavernas de cristal: o minério mais novo do nível em boa parte
## da parede delas.
func _add_lodes(rng: RandomNumberGenerator) -> void:
	var ore := newest_ore()
	for cavern in caverns:
		if ore == null or cavern["kind"] != "crystals":
			continue
		for tile: Vector2i in cavern["tiles"]:
			for step in DIRECTIONS:
				var side := tile + step
				if rock.has(side) and String(rock[side]) == "" and rng.randf() < LODE_CHANCE:
					rock[side] = ore.id


## O minério que começa a aparecer mais fundo, entre os que o nível tem.
func newest_ore() -> MineralData:
	var newest: MineralData = null
	for mineral in Catalog.minerals():
		if mineral.vein_chance > 0.0 and mineral.min_level <= level and (newest == null or mineral.min_level >= newest.min_level):
			newest = mineral
	return newest


## Os veios: para cada minério do nível, bolos de VEIN_MIN a VEIN_MAX blocos
## seguidos, até cobrir a chance dele (vein_chance) da rocha.
func _add_veins(rng: RandomNumberGenerator) -> void:
	var tiles: Array = rock.keys()
	tiles.sort()
	for mineral in Catalog.minerals():
		if mineral.vein_chance <= 0.0 or mineral.min_level > level:
			continue
		var target := roundi(tiles.size() * mineral.vein_chance)
		var placed := 0
		var guard := 0
		while placed < target and guard < 400:
			guard += 1
			var tile: Vector2i = tiles[rng.randi_range(0, tiles.size() - 1)]
			if String(rock[tile]) != "":
				continue
			for i in range(rng.randi_range(VEIN_MIN, VEIN_MAX)):
				if rock.has(tile) and String(rock[tile]) == "":
					rock[tile] = mineral.id
					placed += 1
				tile += DIRECTIONS[rng.randi_range(0, 3)]


func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = list[i]
		list[i] = list[j]
		list[j] = swap


# --- Consultas ----------------------------------------------------------------

## Se o ladrilho fica dentro do bloco do andar (fora é rocha que não quebra).
static func in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < GRID.x * CELL and tile.y < GRID.y * CELL


func is_floor(tile: Vector2i) -> bool:
	return floor_tiles.has(tile)


## Por onde se passa agora: sala, bolsão ou túnel já cavado.
func is_open(tile: Vector2i) -> bool:
	return floor_tiles.has(tile)


func is_rock(tile: Vector2i) -> bool:
	return rock.has(tile)


func vein_at(tile: Vector2i) -> String:
	return String(rock.get(tile, ""))


## O bloco do ladrilho foi minerado: vira túnel.
func mine(tile: Vector2i) -> void:
	if not rock.has(tile):
		return
	rock.erase(tile)
	floor_tiles[tile] = true
	dug[tile] = true


## A sala que tem o ladrilho, ou -1.
func room_at(tile: Vector2i) -> int:
	for index in range(rooms.size()):
		if (rooms[index]["rect"] as Rect2i).has_point(tile):
			return index
	return -1


func in_pocket(tile: Vector2i) -> bool:
	for pocket in pockets:
		if (pocket["rect"] as Rect2i).has_point(tile):
			return true
	return false


## O chão de uma caverna natural ou galeria (o que se cava não conta).
func is_cave(tile: Vector2i) -> bool:
	return cave.has(tile)


func in_vault(tile: Vector2i) -> bool:
	return (vault["rect"] as Rect2i).has_point(tile)


func vault_center() -> Vector3:
	var rect: Rect2i = vault["rect"]
	return tile_to_world(rect.position + rect.size / 2)


## Um túnel cavado (nem sala, nem bolsão).
func is_tunnel(tile: Vector2i) -> bool:
	return dug.has(tile)


func pocket_center(index: int) -> Vector3:
	var rect: Rect2i = pockets[index]["rect"]
	return tile_to_world(rect.position + rect.size / 2)


static func tile_to_world(tile: Vector2i) -> Vector3:
	return Vector3((float(tile.x) + 0.5) * TILE, 0.0, (float(tile.y) + 0.5) * TILE)


static func world_to_tile(point: Vector3) -> Vector2i:
	return Vector2i(int(floor(point.x / TILE)), int(floor(point.z / TILE)))


func room_center_tile(index: int) -> Vector2i:
	var rect: Rect2i = rooms[index]["rect"]
	return rect.position + rect.size / 2


func room_center(index: int) -> Vector3:
	return tile_to_world(room_center_tile(index))


## Quantas salas dá para alcançar a partir da entrada (andando pelo que está
## aberto, ou com through_rock, cavando tudo).
func reachable_rooms(through_rock := false) -> int:
	var seen := reachable_tiles(through_rock)
	var count := 0
	for index in range(rooms.size()):
		if seen.has(room_center_tile(index)):
			count += 1
	return count


## Os ladrilhos que se alcança da entrada (Vector2i -> true).
func reachable_tiles(through_rock := false) -> Dictionary:
	var start := room_center_tile(entrance)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		for step in DIRECTIONS:
			var next := tile + step
			var open := (floor_tiles.has(next) or rock.has(next)) if through_rock else is_open(next)
			if open and not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen


## Um texto que resume a planta, para comparar dois andares.
func signature() -> String:
	var parts: PackedStringArray = []
	for room in rooms:
		parts.append("%s%s%s" % [room["cell"], room["rect"], room["kind"]])
	for pocket in pockets:
		parts.append("p%s" % pocket["rect"])
	parts.append("v%s" % vault["rect"])
	for cavern in caverns:
		parts.append("c%s%s%d" % [cavern["center"], cavern["kind"], (cavern["tiles"] as Array).size()])
	parts.append("g%d" % cave.size())
	var veins: Array = []
	for tile in rock:
		if String(rock[tile]) != "":
			veins.append("%s%s" % [tile, rock[tile]])
	veins.sort()
	parts.append_array(PackedStringArray(veins))
	return "|".join(parts)
