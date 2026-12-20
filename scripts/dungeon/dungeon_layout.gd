class_name DungeonLayout
extends RefCounted
## A planta de um andar da masmorra, só com dados (sem nós), para poder ser
## testada sem abrir a cena. A mesma semente dá sempre o mesmo andar.
##
## O andar é um bloco de rocha maciça, e as salas nascem soltas dentro dele,
## sem corredor nenhum: o único jeito de ir de uma a outra é cavando
## (RockMass). O bloco é dividido numa grade de células; as salas sorteiam
## algumas células (a de entrada sempre na coluna da esquerda) e um canto
## dentro de cada uma, então nunca se sabe onde está a próxima. A sala mais
## longe da entrada é a do baú.
##
## Toda a rocha entre as salas se minera (`rock`, ladrilho -> veio). Os veios
## de minério (carvão, ferro, ...) vêm em bolos de alguns blocos, sorteados
## com a chance de cada MineralData. Em células vazias pode haver um bolsão:
## uma caverninha com um baú pequeno, que só se acha cavando. Fora do bloco é
## rocha que não se quebra.
##
## Tudo é medido em ladrilhos de TILE metros: (x, y) do ladrilho vira (x, z)
## no mundo.

const TILE := 2.0
## Quantas células o andar tem (colunas, linhas).
const GRID := Vector2i(4, 3)
## Ladrilhos por célula; a sala fica num canto sorteado dentro dela, com um
## ladrilho de rocha de folga em cada lado.
const CELL := 9
const MIN_ROOMS := 6
const MAX_ROOMS := 8
## Lados das salas, em ladrilhos (a entrada e a do baú têm tamanho fixo).
const ROOM_MIN := 4
const ROOM_MAX := 6
const SPECIAL_ROOM := 5
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
## Bolsões: quantos no máximo e o lado.
const MAX_POCKETS := 2
const POCKET_SIZE := 3
## Quantos blocos tem um bolo de minério.
const VEIN_MIN := 2
const VEIN_MAX := 5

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
		var corner := cell * CELL + Vector2i(rng.randi_range(1, CELL - 1 - size.x), rng.randi_range(1, CELL - 1 - size.y))
		var rect := Rect2i(corner, size)
		rooms[index]["rect"] = rect
		rooms[index]["kind"] = "entrance" if index == entrance else ("treasure" if index == treasure else "fight")
		_open_rect(rect)
	_add_pockets(rng, cells.slice(count - 1))
	var span := GRID * CELL
	for x in range(span.x):
		for y in range(span.y):
			var tile := Vector2i(x, y)
			if not floor_tiles.has(tile):
				rock[tile] = ""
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
		var corner := cell * CELL + Vector2i(rng.randi_range(2, CELL - 2 - POCKET_SIZE), rng.randi_range(2, CELL - 2 - POCKET_SIZE))
		var rect := Rect2i(corner, Vector2i(POCKET_SIZE, POCKET_SIZE))
		pockets.append({"cell": cell, "rect": rect})
		_open_rect(rect)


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
	var veins: Array = []
	for tile in rock:
		if String(rock[tile]) != "":
			veins.append("%s%s" % [tile, rock[tile]])
	veins.sort()
	parts.append_array(PackedStringArray(veins))
	return "|".join(parts)
