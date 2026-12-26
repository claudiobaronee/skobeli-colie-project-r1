class_name BuildRules
extends RefCounted
## As regras de construir, sem cena: onde cada peça encaixa na grade, o que não
## pode ficar junto, que área as paredes fecham e o que falta para o lugar abrir.
##
## Uma construção é uma lista de {"piece", "x", "z", "turn"} no espaço do lote (o
## canto dele é 0, 0). x e z são o meio da peça, em metros, e turn são quartos de
## volta. As paredes ficam nas bordas de quadrados de MODULE metros: deitadas (ao
## longo de x) têm x ímpar e z par; em pé (ao longo de z), o contrário.

const MODULE := 2.0
## Meia grossura de uma parede, e a da parede de pedra da taverna.
const WALL_HALF := 0.2
const STONE_HALF := 0.25
## O vão de uma porta, no meio do módulo.
const DOOR_GAP := 1.04
## Folga de um móvel dentro dos quadrados dele.
const MARGIN := 0.06
## Um comércio pede pelo menos estes quadrados de 2 m fechados.
const MIN_CELLS := 4


static func piece_of(entry: Dictionary) -> PieceData:
	return Catalog.piece(String(entry["piece"]))


static func at(entry: Dictionary) -> Vector2:
	return Vector2(float(entry["x"]), float(entry["z"]))


static func yaw(entry: Dictionary) -> float:
	return float(int(entry["turn"])) * PI * 0.5


## Para onde a frente da peça olha.
static func facing(turn: int) -> Vector2:
	return [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)][posmod(turn, 4)]


## Largura e fundo já girados.
static func span(piece: PieceData, turn: int) -> Vector2:
	var size := Vector2(piece.size)
	return size if posmod(turn, 2) == 0 else Vector2(size.y, size.x)


static func half_wall(piece: PieceData) -> float:
	return STONE_HALF if piece.look.ends_with("stone") else WALL_HALF


## O chão que a peça ocupa.
static func footprint(piece: PieceData, entry: Dictionary) -> Rect2:
	var center := at(entry)
	var turn := int(entry["turn"])
	if piece.is_edge():
		var thick := half_wall(piece) * 2.0
		var along := Vector2(MODULE, thick) if posmod(turn, 2) == 0 else Vector2(thick, MODULE)
		return Rect2(center - along * 0.5, along)
	if piece.kind == PieceData.Kind.HANG:
		return Rect2(center - Vector2.ONE * 0.4, Vector2.ONE * 0.8)
	if piece.kind == PieceData.Kind.FLOOR:
		return Rect2(center - Vector2.ONE, Vector2.ONE * MODULE)
	var size := span(piece, turn)
	return Rect2(center - size * 0.5, size)


## O que barra a passagem, em retângulos no chão: a porta só tem os lados.
static func blockers(piece: PieceData, entry: Dictionary) -> Array[Rect2]:
	var list: Array[Rect2] = []
	var area := footprint(piece, entry)
	if piece.kind == PieceData.Kind.DOOR:
		var side := (MODULE - DOOR_GAP) * 0.5
		var flat := posmod(int(entry["turn"]), 2) == 0
		var post := Vector2(side, area.size.y) if flat else Vector2(area.size.x, side)
		list.append(Rect2(area.position, post))
		list.append(Rect2(area.end - post, post))
	elif piece.is_edge():
		list.append(area)
	elif piece.kind == PieceData.Kind.FURNITURE:
		list.append(area.grow(-MARGIN))
	return list


# --- Encaixe -------------------------------------------------------------------

## A borda da grade mais perto de `point`. Com `walled`, o lote já tem paredes em
## volta (a taverna) e as bordas de fora não contam. A frente olha para fora do
## lote, ou para dentro com `flip`.
static func snap_edge(plot: Vector2, walled: bool, point: Vector2, flip: bool) -> Dictionary:
	var margin := MODULE if walled else 0.0
	var line := Vector2(
		clampf(roundf(point.x / MODULE) * MODULE, margin, plot.x - margin),
		clampf(roundf(point.y / MODULE) * MODULE, margin, plot.y - margin))
	var middle := Vector2(
		clampf(floorf(point.x / MODULE) * MODULE + 1.0, 1.0, plot.x - 1.0),
		clampf(floorf(point.y / MODULE) * MODULE + 1.0, 1.0, plot.y - 1.0))
	var turn := 0
	var spot := Vector2(middle.x, line.y)
	if absf(point.x - line.x) < absf(point.y - line.y):
		spot = Vector2(line.x, middle.y)
		turn = 1 if spot.x > plot.x * 0.5 else 3
	else:
		turn = 0 if spot.y > plot.y * 0.5 else 2
	return {"x": spot.x, "z": spot.y, "turn": posmod(turn + (2 if flip else 0), 4)}


## Os quadrados mais perto de `point`, para um piso, móvel ou tapete.
static func snap_cells(plot: Vector2, piece: PieceData, point: Vector2, turn: int) -> Dictionary:
	var size := Vector2.ONE * MODULE if piece.kind == PieceData.Kind.FLOOR else span(piece, turn)
	var step := MODULE if piece.kind == PieceData.Kind.FLOOR else 1.0
	var corner := ((point - size * 0.5) / step).round() * step
	corner = corner.clamp(Vector2.ZERO, plot - size)
	return {"x": corner.x + size.x * 0.5, "z": corner.y + size.y * 0.5, "turn": posmod(turn, 4)}


## Os lugares onde se pendura algo: os dois lados de cada parede inteira da
## construção e, na taverna, os trechos livres das paredes de fora.
static func hang_spots(plot: Vector2, walled: bool, layout: Array) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for entry: Dictionary in layout:
		var piece := piece_of(entry)
		if piece.kind != PieceData.Kind.WALL or piece.low:
			continue
		for back in [0, 2]:
			var turn := posmod(int(entry["turn"]) + back, 4)
			var normal := facing(turn)
			# Uma parede na divisa do lote não tem lado de dentro do outro lado, mas
			# o de fora vale: é a fachada.
			spots.append({"x": at(entry).x, "z": at(entry).y, "turn": turn, "out": half_wall(piece), "normal": normal})
	if walled:
		spots.append_array(_outer_spots(plot))
	return spots


## Os trechos das paredes de pedra da taverna sem janela, tocha, porta, baú,
## lousa nem manequim (DungeonTavern._build_tavern_walls).
static func _outer_spots(plot: Vector2) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for x: float in [1.0, 11.0, 15.0, 17.0, 23.0]:
		if x < plot.x and absf(x - (plot.x - 3.0)) > 0.9 and absf(x - plot.x * 0.5) > 0.9 and int(x / MODULE) % 3 != 1:
			spots.append({"x": x, "z": 0.0, "turn": 0, "out": 0.0, "normal": Vector2(0, 1)})
	spots.append({"x": 0.0, "z": 7.0, "turn": 1, "out": 0.0, "normal": Vector2(1, 0)})
	for z: float in [1.0, 7.0]:
		spots.append({"x": plot.x, "z": z, "turn": 3, "out": 0.0, "normal": Vector2(-1, 0)})
	return spots


# --- O que não pode --------------------------------------------------------------

## Por que a peça não cabe em `entry`, ou "" se cabe. `layout` é o resto da
## construção, sem ela.
static func problem(plot: Vector2, walled: bool, layout: Array, piece: PieceData, entry: Dictionary) -> String:
	if piece.kind == PieceData.Kind.HANG:
		return _hang_problem(plot, walled, layout, entry)
	var area := footprint(piece, entry)
	if not piece.is_edge() and not Rect2(Vector2.ZERO, plot).grow(0.01).encloses(area):
		return "Fica fora do lote."
	var inner := area.grow(-0.05)
	for other: Dictionary in layout:
		var other_piece := piece_of(other)
		if piece.is_edge() and other_piece.is_edge():
			if at(other).is_equal_approx(at(entry)):
				return "Já há uma parede aqui."
			continue
		if other_piece.kind == PieceData.Kind.HANG:
			continue
		if piece.is_edge() or other_piece.is_edge():
			var edge := other if other_piece.is_edge() else entry
			var edge_piece := other_piece if other_piece.is_edge() else piece
			var thing := piece if other_piece.is_edge() else other_piece
			var thing_area := inner if other_piece.is_edge() else footprint(other_piece, other).grow(-0.05)
			if thing.kind == PieceData.Kind.FLOOR:
				continue
			if edge_line(edge).intersects(thing_area):
				return "A parede passaria pelo meio de um móvel." if piece.is_edge() else "Uma parede passa por aqui."
			if edge_piece.kind == PieceData.Kind.DOOR and thing.is_solid() and door_zone(edge).intersects(thing_area):
				return "Deixe livres os dois lados da porta."
			continue
		var same_layer := piece.kind == other_piece.kind
		if same_layer and inner.intersects(footprint(other_piece, other)):
			return "Já há outra coisa aqui."
	return ""


static func _hang_problem(plot: Vector2, walled: bool, layout: Array, entry: Dictionary) -> String:
	for other: Dictionary in layout:
		if piece_of(other).kind == PieceData.Kind.HANG and at(other).is_equal_approx(at(entry)) and int(other["turn"]) == int(entry["turn"]):
			return "Já há algo pendurado aqui."
	for spot in hang_spots(plot, walled, layout):
		if at(spot).is_equal_approx(at(entry)) and int(spot["turn"]) == int(entry["turn"]):
			return ""
	return "Só se pendura numa parede inteira."


## O traço da parede no chão, sem as pontas.
static func edge_line(entry: Dictionary) -> Rect2:
	var along := Vector2(MODULE - 0.1, 0.02) if posmod(int(entry["turn"]), 2) == 0 else Vector2(0.02, MODULE - 0.1)
	return Rect2(at(entry) - along * 0.5, along)


## O metro de cada lado da porta, que fica livre.
static func door_zone(entry: Dictionary) -> Rect2:
	return Rect2(at(entry) - Vector2.ONE * 0.9, Vector2.ONE * 1.8)


## Há algo pendurado nesta parede?
static func holds_something(layout: Array, wall: Dictionary) -> bool:
	for other: Dictionary in layout:
		if piece_of(other).kind == PieceData.Kind.HANG and at(other).is_equal_approx(at(wall)):
			return true
	return false


# --- O que as paredes fecham -------------------------------------------------------

static func _key(x: float, z: float) -> Vector2i:
	return Vector2i(roundi(x), roundi(z))


## As bordas com parede, janela ou porta (a meia parede não conta).
static func _closed_edges(layout: Array) -> Dictionary:
	var edges := {}
	for entry: Dictionary in layout:
		var piece := piece_of(entry)
		if piece.is_edge() and not piece.low:
			edges[_key(float(entry["x"]), float(entry["z"]))] = piece.kind
	return edges


## Os quadrados de 2 m de onde não se sai sem passar por uma parede ou porta.
static func enclosed(plot: Vector2, layout: Array) -> Dictionary:
	var edges := _closed_edges(layout)
	var cells := Vector2i(plot / MODULE)
	var outside := {Vector2i(-1, -1): true}
	var queue: Array[Vector2i] = [Vector2i(-1, -1)]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next := cell + step
			if next.x < -1 or next.y < -1 or next.x > cells.x or next.y > cells.y or outside.has(next):
				continue
			if edges.has(_edge_between(cell, next)):
				continue
			outside[next] = true
			queue.append(next)
	var inside := {}
	for x in range(cells.x):
		for z in range(cells.y):
			if not outside.has(Vector2i(x, z)):
				inside[Vector2i(x, z)] = true
	return inside


static func _edge_between(a: Vector2i, b: Vector2i) -> Vector2i:
	return a + b + Vector2i.ONE


## Os quadrados fechados, em grupos de vizinhos (com parede no meio ou não).
static func regions(inside: Dictionary) -> Array[Array]:
	var found: Array[Array] = []
	var seen := {}
	for start: Vector2i in inside:
		if seen.has(start):
			continue
		seen[start] = true
		var group: Array[Vector2i] = [start]
		var index := 0
		while index < group.size():
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
				var next := group[index] + step
				if inside.has(next) and not seen.has(next):
					seen[next] = true
					group.append(next)
			index += 1
		found.append(group)
	return found


# --- Pronto para abrir -------------------------------------------------------------

## O que ainda falta para o lote virar um comércio, na ordem de fazer. Vazio: pronto.
static func missing(plot: Vector2, layout: Array) -> PackedStringArray:
	var list: PackedStringArray = []
	var inside := enclosed(plot, layout)
	if inside.size() < MIN_CELLS:
		list.append("feche com paredes pelo menos 4 por 4 metros")
	var doors: Array[Dictionary] = []
	var counters: Array[Dictionary] = []
	for entry: Dictionary in layout:
		var piece := piece_of(entry)
		if piece.kind == PieceData.Kind.DOOR:
			var sides := _cells_beside(entry)
			if inside.has(sides[0]) != inside.has(sides[1]):
				doors.append(entry)
		elif piece.role == "balcao" and inside.has(Vector2i((at(entry) / MODULE).floor())):
			counters.append(entry)
	if doors.is_empty():
		list.append("ponha uma porta para a rua")
	if counters.is_empty():
		list.append("ponha um balcão lá dentro")
	if list.is_empty() and not _counter_reachable(plot, layout, inside, doors, counters):
		list.append("deixe um caminho livre da porta ao balcão")
	return list


static func _cells_beside(edge: Dictionary) -> Array[Vector2i]:
	var normal := facing(int(edge["turn"]))
	return [Vector2i(((at(edge) + normal) / MODULE).floor()), Vector2i(((at(edge) - normal) / MODULE).floor())]


## Anda pelos quadrados de 1 m, das portas até encostar num balcão.
static func _counter_reachable(plot: Vector2, layout: Array, inside: Dictionary, doors: Array[Dictionary], counters: Array[Dictionary]) -> bool:
	var taken := {}
	var walls := {}
	for entry: Dictionary in layout:
		var piece := piece_of(entry)
		if piece.kind == PieceData.Kind.FURNITURE:
			var area := footprint(piece, entry)
			for x in range(roundi(area.position.x), roundi(area.end.x)):
				for z in range(roundi(area.position.y), roundi(area.end.y)):
					taken[Vector2i(x, z)] = true
		elif piece.is_edge() and piece.kind != PieceData.Kind.DOOR:
			# As duas metades da parede, cada uma entre dois quadrados de 1 m.
			var along := Vector2(0.5, 0.0) if posmod(int(entry["turn"]), 2) == 0 else Vector2(0.0, 0.5)
			for half: Vector2 in [along, -along]:
				walls[Vector2i(((at(entry) + half) * 2.0).round())] = true
	var goals := {}
	for counter in counters:
		var area := footprint(piece_of(counter), counter)
		for x in range(roundi(area.position.x) - 1, roundi(area.end.x) + 1):
			for z in range(roundi(area.position.y) - 1, roundi(area.end.y) + 1):
				var beside_x := x >= roundi(area.position.x) and x < roundi(area.end.x)
				var beside_z := z >= roundi(area.position.y) and z < roundi(area.end.y)
				if beside_x != beside_z:
					goals[Vector2i(x, z)] = true
	var queue: Array[Vector2i] = []
	var seen := {}
	for door in doors:
		for cell in _cells_beside(door):
			if not inside.has(cell):
				continue
			var step := Vector2(cell) * MODULE + Vector2.ONE - at(door)
			var start := Vector2i((at(door) + step.sign() * 0.5).floor())
			queue.append(start)
			seen[start] = true
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if goals.has(cell):
			return true
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next := cell + step
			if next.x < 0 or next.y < 0 or next.x >= int(plot.x) or next.y >= int(plot.y):
				continue
			if seen.has(next) or taken.has(next) or walls.has(cell + next + Vector2i.ONE):
				continue
			if not inside.has(Vector2i((Vector2(next) / MODULE).floor())):
				continue
			seen[next] = true
			queue.append(next)
	return false


# --- Barulho -------------------------------------------------------------------------

## Uma parede inteira entre dois pontos (no espaço do lote) segura o barulho.
static func wall_between(layout: Array, from: Vector2, to: Vector2) -> bool:
	for entry: Dictionary in layout:
		var piece := piece_of(entry)
		if piece.is_edge() and not piece.low:
			var along := Vector2(1.0, 0.0) if posmod(int(entry["turn"]), 2) == 0 else Vector2(0.0, 1.0)
			if Geometry2D.segment_intersects_segment(from, to, at(entry) - along, at(entry) + along) != null:
				return true
	return false
