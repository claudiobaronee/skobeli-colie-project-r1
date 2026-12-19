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
	var step := (to - from).sign()
	var tile := from
	floor_tiles[tile] = true
	while tile != to:
		tile += step
		floor_tiles[tile] = true


# --- Consultas ----------------------------------------------------------------

func is_floor(tile: Vector2i) -> bool:
	return floor_tiles.has(tile)


static func tile_to_world(tile: Vector2i) -> Vector3:
	return Vector3((float(tile.x) + 0.5) * TILE, 0.0, (float(tile.y) + 0.5) * TILE)


static func world_to_tile(point: Vector3) -> Vector2i:
	return Vector2i(int(floor(point.x / TILE)), int(floor(point.z / TILE)))


func room_center_tile(index: int) -> Vector2i:
	return _cell_center(rooms[index]["cell"])


func room_center(index: int) -> Vector3:
	return tile_to_world(room_center_tile(index))


## Quantas salas dá para alcançar andando pelo chão a partir da entrada.
func reachable_rooms() -> int:
	var start := room_center_tile(entrance)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var tile: Vector2i = queue.pop_front()
		for step in DIRECTIONS:
			var next := tile + step
			if floor_tiles.has(next) and not seen.has(next):
				seen[next] = true
				queue.append(next)
	var count := 0
	for index in range(rooms.size()):
		if seen.has(room_center_tile(index)):
			count += 1
	return count


## Um texto que resume a planta, para comparar dois andares.
func signature() -> String:
	var parts: PackedStringArray = []
	for room in rooms:
		parts.append("%s%s%s" % [room["cell"], room["rect"], room["kind"]])
	for link in links:
		parts.append(str(link))
	return "|".join(parts)
