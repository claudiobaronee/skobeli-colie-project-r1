class_name DungeonLayout
extends RefCounted
## A planta de um andar da masmorra, só com dados (sem nós), para poder ser
## testada sem abrir a cena. A mesma semente dá sempre o mesmo andar.
##
## O andar é uma grade de células; cada sala ocupa uma célula, e as salas
## vizinhas ligadas têm um corredor reto entre os centros. As salas crescem a
## partir da entrada, na coluna da esquerda, então todas ficam ligadas a ela;
## às vezes entra uma ligação a mais, que faz um laço. A sala mais longe da
## entrada (em número de portas) é a do baú.
##
## Para o andar não ser um caminho só, há passagens fechadas por rocha, que o
## explorador minera (MineableRock): atalhos entre salas vizinhas que ainda
## não tinham porta, e bolsões escondidos (salinhas nas células vazias, com um
## baú pequeno), cuja entrada é um bloco de rocha na parede de uma sala. O
## caminho até o baú do fundo nunca depende de minerar.
##
## Tudo é medido em ladrilhos de TILE metros: (x, y) do ladrilho vira (x, z)
## no mundo.

const TILE := 2.0
## Quantas células o andar tem (colunas, linhas).
const GRID := Vector2i(4, 3)
## Ladrilhos por célula; a sala fica centrada nela.
const CELL := 9
const MIN_ROOMS := 6
const MAX_ROOMS := 8
## Lados das salas, em ladrilhos (a entrada e a do baú têm tamanho fixo).
const ROOM_MIN := 4
const ROOM_MAX := 6
const SPECIAL_ROOM := 5
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]

var seed_value := 0
## Cada sala: {"cell": Vector2i, "rect": Rect2i (ladrilhos), "kind": "entrance",
## "fight" ou "treasure", "depth": portas até a entrada}.
var rooms: Array[Dictionary] = []
## Pares [a, b] de índices de salas ligadas por corredor.
var links: Array[Vector2i] = []
## Ladrilhos com chão (Vector2i -> true): salas e corredores.
var floor_tiles: Dictionary = {}
var entrance := 0
var treasure := 0
## Atalhos e bolsões: quantos de cada no máximo, e o lado do bolsão.
const MAX_SHORTCUTS := 2
const MAX_POCKETS := 2
const POCKET_SIZE := 3
## Ladrilhos de chão tapados por rocha minerável: Vector2i -> o veio do
## bloco (id de um MineralData; "" é só pedra). Saem daqui ao serem minerados.
var rock: Dictionary = {}
## Os bolsões escondidos: {"cell": Vector2i, "rect": Rect2i, "room": a sala
## de onde se minera até ele, "rock": o ladrilho do bloco da entrada}.
var pockets: Array[Dictionary] = []
## Os atalhos fechados, pares de salas como em `links`.
var shortcuts: Array[Vector2i] = []


static func generate(p_seed: int) -> DungeonLayout:
	var layout := DungeonLayout.new()
	layout.seed_value = p_seed
	layout._build()
	return layout


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var count := rng.randi_range(MIN_ROOMS, MAX_ROOMS)
	var by_cell := {}
	_add_room(Vector2i(0, rng.randi_range(0, GRID.y - 1)), by_cell)
	var guard := 0
	while rooms.size() < count and guard < 500:
		guard += 1
		var parent := rng.randi_range(0, rooms.size() - 1)
		var step := DIRECTIONS[rng.randi_range(0, DIRECTIONS.size() - 1)]
		var cell: Vector2i = rooms[parent]["cell"] + step
		if not _in_grid(cell) or by_cell.has(cell):
			continue
		var index := _add_room(cell, by_cell)
		links.append(Vector2i(parent, index))
	# Às vezes uma porta a mais entre duas salas vizinhas, para fazer um laço.
	if rng.randf() < 0.6:
		for attempt in range(12):
			var a := rng.randi_range(0, rooms.size() - 1)
			var neighbor: Vector2i = rooms[a]["cell"] + DIRECTIONS[rng.randi_range(0, 3)]
			if by_cell.has(neighbor) and not _linked(a, by_cell[neighbor]):
				links.append(Vector2i(a, by_cell[neighbor]))
				break
	_measure_depths()
	for index in range(rooms.size()):
		var special := index == entrance or index == treasure
		var side_x := SPECIAL_ROOM if special else rng.randi_range(ROOM_MIN, ROOM_MAX)
		var side_y := SPECIAL_ROOM if special else rng.randi_range(ROOM_MIN, ROOM_MAX)
		var center := _cell_center(rooms[index]["cell"])
		rooms[index]["rect"] = Rect2i(center - Vector2i(side_x / 2, side_y / 2), Vector2i(side_x, side_y))
		rooms[index]["kind"] = "entrance" if index == entrance else ("treasure" if index == treasure else "fight")
		var rect: Rect2i = rooms[index]["rect"]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				floor_tiles[Vector2i(x, y)] = true
	for link in links:
		_carve_corridor(_cell_center(rooms[link.x]["cell"]), _cell_center(rooms[link.y]["cell"]))
	_add_shortcuts(rng, by_cell)
	_add_pockets(rng, by_cell)


## Atalhos: salas vizinhas sem porta entre elas ganham um corredor com um
## bloco de rocha no meio.
func _add_shortcuts(rng: RandomNumberGenerator, by_cell: Dictionary) -> void:
	var options: Array[Vector2i] = []
	for a in range(rooms.size()):
		for step in [Vector2i.RIGHT, Vector2i.DOWN]:
			var neighbor: Vector2i = rooms[a]["cell"] + step
			if by_cell.has(neighbor) and not _linked(a, by_cell[neighbor]):
				options.append(Vector2i(a, by_cell[neighbor]))
	_shuffle(options, rng)
	for pair: Vector2i in options.slice(0, rng.randi_range(1, MAX_SHORTCUTS)):
		var tiles := _corridor_tiles(_cell_center(rooms[pair.x]["cell"]), _cell_center(rooms[pair.y]["cell"]))
		var outside: Array[Vector2i] = []
		for tile in tiles:
			if _room_at(tile) < 0:
				outside.append(tile)
		if outside.is_empty():
			continue
		for tile in tiles:
			floor_tiles[tile] = true
		rock[outside[outside.size() / 2]] = vein_for(rng)
		shortcuts.append(pair)


## Bolsões: uma salinha numa célula vazia ao lado de uma sala, ligada a ela
## por um corredor que começa com um bloco de rocha na parede da sala.
func _add_pockets(rng: RandomNumberGenerator, by_cell: Dictionary) -> void:
	var options: Array[Vector2i] = []
	for x in range(GRID.x):
		for y in range(GRID.y):
			var cell := Vector2i(x, y)
			if by_cell.has(cell):
				continue
			for step in DIRECTIONS:
				if by_cell.has(cell + step) and by_cell[cell + step] != entrance:
					options.append(Vector2i(cell.x * 100 + cell.y, by_cell[cell + step]))
					break
	_shuffle(options, rng)
	for option: Vector2i in options.slice(0, rng.randi_range(1, MAX_POCKETS)):
		var cell := Vector2i(option.x / 100, option.x % 100)
		var room := option.y
		var center := _cell_center(cell)
		var rect := Rect2i(center - Vector2i(POCKET_SIZE / 2, POCKET_SIZE / 2), Vector2i(POCKET_SIZE, POCKET_SIZE))
		pockets.append({"cell": cell, "rect": rect, "room": room})
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				floor_tiles[Vector2i(x, y)] = true
		var tiles := _corridor_tiles(_cell_center(rooms[room]["cell"]), center)
		var plugged := false
		for tile in tiles:
			floor_tiles[tile] = true
			# O primeiro ladrilho fora da sala: a rocha fica rente à parede dela.
			if not plugged and _room_at(tile) < 0 and not rect.has_point(tile):
				rock[tile] = vein_for(rng)
				plugged = true
				pockets[pockets.size() - 1]["rock"] = tile


## O veio de um bloco de rocha novo: "" (só pedra). Quando houver minérios,
## é aqui que se sorteia, com MineralData.vein_chance e min_level de cada um.
func vein_for(_rng: RandomNumberGenerator) -> String:
	return ""


func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = list[i]
		list[i] = list[j]
		list[j] = swap


## A sala que tem o ladrilho, ou -1.
func _room_at(tile: Vector2i) -> int:
	for index in range(rooms.size()):
		if (rooms[index]["rect"] as Rect2i).has_point(tile):
			return index
	return -1


func _add_room(cell: Vector2i, by_cell: Dictionary) -> int:
	rooms.append({"cell": cell, "depth": 0})
	by_cell[cell] = rooms.size() - 1
	return rooms.size() - 1


func _in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < GRID.x and cell.y < GRID.y


func _linked(a: int, b: int) -> bool:
	return links.has(Vector2i(a, b)) or links.has(Vector2i(b, a))


## Portas até a entrada (busca em largura); a mais longe vira a sala do baú.
func _measure_depths() -> void:
	var seen := {entrance: 0}
	var queue: Array[int] = [entrance]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		for link in links:
			var other := -1
			if link.x == current:
				other = link.y
			elif link.y == current:
				other = link.x
			if other >= 0 and not seen.has(other):
				seen[other] = int(seen[current]) + 1
				queue.append(other)
	treasure = entrance
	for index in seen:
		rooms[index]["depth"] = seen[index]
		if int(seen[index]) > int(rooms[treasure]["depth"]):
			treasure = index


func _cell_center(cell: Vector2i) -> Vector2i:
	return cell * CELL + Vector2i(CELL / 2, CELL / 2)


## Um corredor de um ladrilho de largura; as salas vizinhas ficam na mesma
## linha ou na mesma coluna, então ele é reto.
func _carve_corridor(from: Vector2i, to: Vector2i) -> void:
	for tile in _corridor_tiles(from, to):
		floor_tiles[tile] = true


func _corridor_tiles(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var step := (to - from).sign()
	var tile := from
	var tiles: Array[Vector2i] = [tile]
	while tile != to:
		tile += step
		tiles.append(tile)
	return tiles


# --- Consultas ----------------------------------------------------------------

func is_floor(tile: Vector2i) -> bool:
	return floor_tiles.has(tile)


## Chão por onde se passa agora: com piso e sem rocha por minerar.
func is_open(tile: Vector2i) -> bool:
	return floor_tiles.has(tile) and not rock.has(tile)


func is_rock(tile: Vector2i) -> bool:
	return rock.has(tile)


## O bloco do ladrilho foi minerado: a passagem fica aberta.
func mine(tile: Vector2i) -> void:
	rock.erase(tile)


## Se o bloco de rocha do ladrilho é a entrada de um bolsão escondido.
func rock_hides_pocket(tile: Vector2i) -> bool:
	for pocket in pockets:
		if pocket.get("rock", Vector2i(-999, -999)) == tile:
			return true
	return false


func in_pocket(tile: Vector2i) -> bool:
	for pocket in pockets:
		if (pocket["rect"] as Rect2i).has_point(tile):
			return true
	return false


func pocket_center(index: int) -> Vector3:
	var rect: Rect2i = pockets[index]["rect"]
	return tile_to_world(rect.position + rect.size / 2)


static func tile_to_world(tile: Vector2i) -> Vector3:
	return Vector3((float(tile.x) + 0.5) * TILE, 0.0, (float(tile.y) + 0.5) * TILE)


static func world_to_tile(point: Vector3) -> Vector2i:
	return Vector2i(int(floor(point.x / TILE)), int(floor(point.z / TILE)))


func room_center_tile(index: int) -> Vector2i:
	return _cell_center(rooms[index]["cell"])


func room_center(index: int) -> Vector3:
	return tile_to_world(room_center_tile(index))


## Quantas salas dá para alcançar andando pelo chão a partir da entrada (sem
## minerar, ou com through_rock, minerando tudo).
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
			var open := floor_tiles.has(next) if through_rock else is_open(next)
			if open and not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen


## Um texto que resume a planta, para comparar dois andares.
func signature() -> String:
	var parts: PackedStringArray = []
	for room in rooms:
		parts.append("%s%s%s" % [room["cell"], room["rect"], room["kind"]])
	for link in links:
		parts.append(str(link))
	for tile in rock:
		parts.append("r%s" % tile)
	for pocket in pockets:
		parts.append("p%s" % pocket["rect"])
	return "|".join(parts)
