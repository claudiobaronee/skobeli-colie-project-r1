class_name BuildRules
extends RefCounted
## As regras de construir, sem cena: onde cada peça encaixa na grade, o que não
## pode ficar junto, que área as paredes fecham e o que falta para o salão abrir.
##
## Uma construção é uma lista de {"piece", "x", "z", "turn"} no espaço do terreno (o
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
## Meia largura do garçom, e o passo da grade em que se confere o caminho dele.
const BODY := 0.3
const STEP := 0.25
## Até onde do móvel o garçom alcança.
const ARM := 0.9
## Quanto do vilarejo em volta do terreno conta como caminho.
const STREET := 2.0
## A porta da rua: a fila espera do lado de fora dela, então ela não sai do lugar.
const ENTRANCE := Vector2(0.0, 3.0)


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

## A borda da grade mais perto de `point`. A frente olha para fora do terreno, ou
## para dentro com `flip`; numa sala fechada, BuildSite.place vira a face certa
## para a rua.
static func snap_edge(plot: Vector2, point: Vector2, flip := false) -> Dictionary:
	var line := (point / MODULE).round() * MODULE
	line = line.clamp(Vector2.ZERO, plot)
	var middle := ((point / MODULE).floor() * MODULE + Vector2.ONE).clamp(Vector2.ONE, plot - Vector2.ONE)
	if absf(point.x - line.x) < absf(point.y - line.y):
		return _edge(plot, Vector2(line.x, middle.y), flip)
	return _edge(plot, Vector2(middle.x, line.y), flip)


static func _edge(plot: Vector2, spot: Vector2, flip := false) -> Dictionary:
	var turn := 0
	if posmod(roundi(spot.x), 2) == 0:
		turn = 1 if spot.x > plot.x * 0.5 else 3
	else:
		turn = 0 if spot.y > plot.y * 0.5 else 2
	return {"x": spot.x, "z": spot.y, "turn": posmod(turn + (2 if flip else 0), 4)}


## As bordas de um arrasto de `from` a `to`: uma fileira reta no sentido em que se
## andou mais ou, com `box`, as quatro paredes de uma sala. Sem andar um módulo
## inteiro, só a borda mais perto.
static func edge_run(plot: Vector2, from: Vector2, to: Vector2, box := false, flip := false) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var a := ((from / MODULE).round() * MODULE).clamp(Vector2.ZERO, plot)
	var b := ((to / MODULE).round() * MODULE).clamp(Vector2.ZERO, plot)
	var low := a.min(b)
	var high := a.max(b)
	if box and low.x < high.x and low.y < high.y:
		for x in range(int(low.x) + 1, int(high.x), 2):
			list.append(_edge(plot, Vector2(x, low.y), flip))
			list.append(_edge(plot, Vector2(x, high.y), flip))
		for z in range(int(low.y) + 1, int(high.y), 2):
			list.append(_edge(plot, Vector2(low.x, z), flip))
			list.append(_edge(plot, Vector2(high.x, z), flip))
	elif absf(to.x - from.x) >= absf(to.y - from.y):
		for x in range(int(low.x) + 1, int(high.x), 2):
			list.append(_edge(plot, Vector2(x, a.y), flip))
	else:
		for z in range(int(low.y) + 1, int(high.y), 2):
			list.append(_edge(plot, Vector2(a.x, z), flip))
	if list.is_empty():
		list.append(snap_edge(plot, to, flip))
	return list


## Os quadrados de piso de um arrasto, de canto a canto.
static func floor_run(plot: Vector2, from: Vector2, to: Vector2) -> Array[Dictionary]:
	var last := plot / MODULE - Vector2.ONE
	var a := (from / MODULE).floor().clamp(Vector2.ZERO, last)
	var b := (to / MODULE).floor().clamp(Vector2.ZERO, last)
	var list: Array[Dictionary] = []
	for x in range(int(minf(a.x, b.x)), int(maxf(a.x, b.x)) + 1):
		for z in range(int(minf(a.y, b.y)), int(maxf(a.y, b.y)) + 1):
			list.append({"x": x * MODULE + 1.0, "z": z * MODULE + 1.0, "turn": 0})
	return list


## Os quadrados mais perto de `point`, para um piso, móvel ou tapete.
static func snap_cells(plot: Vector2, piece: PieceData, point: Vector2, turn: int) -> Dictionary:
	var size := Vector2.ONE * MODULE if piece.kind == PieceData.Kind.FLOOR else span(piece, turn)
	var step := MODULE if piece.kind == PieceData.Kind.FLOOR else 1.0
	var corner := ((point - size * 0.5) / step).round() * step
	corner = corner.clamp(Vector2.ZERO, plot - size)
	return {"x": corner.x + size.x * 0.5, "z": corner.y + size.y * 0.5, "turn": posmod(turn, 4)}


## Os lugares onde se pendura algo: os dois lados de cada parede inteira.
static func hang_spots(layout: Array) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for entry: Dictionary in layout:
		var piece := piece_of(entry)
		if piece.kind != PieceData.Kind.WALL or piece.low:
			continue
		for back in [0, 2]:
			var turn := posmod(int(entry["turn"]) + back, 4)
			spots.append({"x": at(entry).x, "z": at(entry).y, "turn": turn, "out": half_wall(piece), "normal": facing(turn)})
	return spots


# --- O que não pode --------------------------------------------------------------

## Por que a peça não cabe em `entry`, ou "" se cabe. `layout` é o resto da
## construção, sem ela; `land`, os pedaços de terreno comprados; `inside`, os
## quadrados fechados (enclosed).
static func problem(land: Array[Rect2], inside: Dictionary, layout: Array, piece: PieceData, entry: Dictionary) -> String:
	if piece.kind == PieceData.Kind.HANG:
		return _hang_problem(layout, entry)
	var area := footprint(piece, entry)
	if piece.is_edge():
		if not land.any(func(part: Rect2) -> bool: return part.grow(0.01).has_point(at(entry))):
			return "Este pedaço de terreno ainda não é seu."
	else:
		if not _on_land(land, area):
			return "Este pedaço de terreno ainda não é seu."
		if piece.place == PieceData.Place.INSIDE and not indoors(inside, area):
			return "Isto fica dentro, entre paredes."
		if piece.place == PieceData.Place.OUTSIDE and touches_indoors(inside, area):
			return "Isto fica ao ar livre."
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


static func _on_land(land: Array[Rect2], area: Rect2) -> bool:
	for x in range(floori(area.position.x + 0.01), ceili(area.end.x - 0.01)):
		for z in range(floori(area.position.y + 0.01), ceili(area.end.y - 0.01)):
			var cell := Vector2(x + 0.5, z + 0.5)
			if not land.any(func(part: Rect2) -> bool: return part.has_point(cell)):
				return false
	return true


static func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / MODULE).floor())


## A área toda fica entre paredes?
static func indoors(inside: Dictionary, area: Rect2) -> bool:
	return _count_inside(inside, area) == _count_inside({}, area, true)


static func touches_indoors(inside: Dictionary, area: Rect2) -> bool:
	return _count_inside(inside, area) > 0


static func _count_inside(inside: Dictionary, area: Rect2, all := false) -> int:
	var count := 0
	var low := _cell(area.position + Vector2.ONE * 0.05)
	var high := _cell(area.end - Vector2.ONE * 0.05)
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			if all or inside.has(Vector2i(x, z)):
				count += 1
	return count


static func _hang_problem(layout: Array, entry: Dictionary) -> String:
	for other: Dictionary in layout:
		if piece_of(other).kind == PieceData.Kind.HANG and at(other).is_equal_approx(at(entry)) and int(other["turn"]) == int(entry["turn"]):
			return "Já há algo pendurado aqui."
	for spot in hang_spots(layout):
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

## O que cada papel precisa ser para o salão funcionar, e como se fala dele.
const NEEDED := {"cozinha": "o balcão da cozinha", "pia": "a tina de lavar", "barril": "o barril de cerveja"}


## O que falta para abrir o salão, na ordem de fazer. Vazio: pronto.
static func missing(plot: Vector2, layout: Array) -> PackedStringArray:
	var list: PackedStringArray = []
	var inside := enclosed(plot, layout)
	if not inside.has(_cell(ENTRANCE + Vector2.ONE)):
		list.append("feche com paredes a sala da porta da rua")
		return list
	var reach := reachable(plot, layout)
	var tables := 0
	for entry: Dictionary in layout:
		var piece := piece_of(entry)
		if piece.seats == 0 and not NEEDED.has(piece.role):
			continue
		var area := footprint(piece, entry)
		var called: String = NEEDED.get(piece.role, "uma das mesas")
		if piece.place == PieceData.Place.INSIDE and not indoors(inside, area):
			list.append("ponha para dentro %s" % called)
		elif piece.place == PieceData.Place.OUTSIDE and touches_indoors(inside, area):
			list.append("leve para fora a mesa de quintal")
		elif not can_reach(reach, layout, area):
			list.append("deixe um caminho livre até %s" % called)
		elif piece.seats > 0:
			tables += 1
	if tables == 0 and list.is_empty():
		list.append("ponha pelo menos uma mesa")
	return list


## Os pontos (em passos de STEP) aonde o garçom chega a pé desde a porta da rua,
## pelo terreno e pela beira da rua.
static func reachable(plot: Vector2, layout: Array) -> Dictionary:
	var blocked := {}
	for entry: Dictionary in layout:
		for area in blockers(piece_of(entry), entry):
			var wide := area.grow(BODY - 0.01)
			for x in range(ceili(wide.position.x / STEP), floori(wide.end.x / STEP) + 1):
				for z in range(ceili(wide.position.y / STEP), floori(wide.end.y / STEP) + 1):
					blocked[Vector2i(x, z)] = true
	var low := Vector2i.ONE * roundi(-STREET / STEP)
	var high := Vector2i(((plot + Vector2.ONE * STREET) / STEP).round())
	var start := Vector2i(((ENTRANCE + Vector2(1.0, 0.0)) / STEP).round())
	if blocked.has(start):
		return {}
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next := cell + step
			if next.x < low.x or next.y < low.y or next.x > high.x or next.y > high.y or seen.has(next) or blocked.has(next):
				continue
			seen[next] = true
			queue.append(next)
	return seen


## De algum desses pontos o garçom alcança a área, sem parede no meio?
static func can_reach(reach: Dictionary, layout: Array, area: Rect2) -> bool:
	var wide := area.grow(ARM)
	for x in range(ceili(wide.position.x / STEP), floori(wide.end.x / STEP) + 1):
		for z in range(ceili(wide.position.y / STEP), floori(wide.end.y / STEP) + 1):
			if not reach.has(Vector2i(x, z)):
				continue
			var spot := Vector2(x, z) * STEP
			if not wall_between(layout, spot, spot.clamp(area.position + area.size * 0.2, area.end - area.size * 0.2)):
				return true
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
