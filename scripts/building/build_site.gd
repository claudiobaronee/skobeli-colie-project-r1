class_name BuildSite
extends Node3D
## Um lugar onde o jogador constrói: o terreno comprado na cidade ou, depois da
## escritura, o salão da taverna. Mostra as peças guardadas em
## GameState.buildings e, no terreno, põe sozinho os postes dos cantos, o forro e o
## telhado do que as paredes fecham.

const LOT := "terreno"
const TAVERN := "taverna"
## O terreno fica atrás da taverna, entre a casa do beco e o celeiro.
const LOT_SIZE := Vector2(8.0, 10.0)

var id: String
## O lote no chão (x, z), em coordenadas do mundo.
var rect: Rect2
## O lote já tem paredes em volta (a taverna).
var walled: bool
var _pieces: Node3D
var _marks: Node3D


static func lot_rect(room_size: float) -> Rect2:
	return Rect2(Vector2(13.0, room_size + 9.0), LOT_SIZE)


func _init(p_id: String, p_rect: Rect2) -> void:
	id = p_id
	name = "BuildSite_" + p_id
	rect = p_rect
	walled = p_id == TAVERN
	position = Vector3(p_rect.position.x, 0.0, p_rect.position.y)


func _ready() -> void:
	refresh()


func layout() -> Array:
	return GameState.building(id)


func is_owned() -> bool:
	return GameState.owns_property(id)


func to_plot(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z) - rect.position


## A distância do lote até um ponto (0 dentro dele).
func distance_to(point: Vector3) -> float:
	var flat := Vector2(point.x, point.z)
	return flat.distance_to(flat.clamp(rect.position, rect.end))


## Há piso de tábuas ou de pedra neste ponto?
func has_floor(point: Vector3) -> bool:
	var spot := to_plot(point)
	return layout().any(func(entry: Dictionary) -> bool:
		var piece := BuildRules.piece_of(entry)
		return piece.kind == PieceData.Kind.FLOOR and BuildRules.footprint(piece, entry).has_point(spot))


func allows(piece: PieceData) -> bool:
	return piece.in_tavern if walled else piece.on_lot


# --- Mostrar --------------------------------------------------------------------

## Remonta tudo o que está guardado.
func refresh() -> void:
	if _pieces != null:
		remove_child(_pieces)
		_pieces.queue_free()
	_pieces = Node3D.new()
	_pieces.name = "Pieces"
	add_child(_pieces)
	var list := layout()
	var inside := BuildRules.enclosed(rect.size, list) if not walled else {}
	for index in range(list.size()):
		var entry: Dictionary = list[index]
		var piece := BuildRules.piece_of(entry)
		var node := PieceModels.make(piece)
		_pieces.add_child(node)
		place(node, piece, entry, inside)
		_add_body(node, piece, index)
	_build_corners(list)
	if not walled:
		for group in BuildRules.regions(inside):
			_build_roof(group)
		_build_marks(list.is_empty())


## Põe o modelo no lugar da peça. A parede entre o lado de dentro e o de fora
## vira sozinha a face certa para a rua.
func place(node: Node3D, piece: PieceData, entry: Dictionary, inside := {}) -> void:
	var spot := BuildRules.at(entry)
	var turn := int(entry["turn"])
	if piece.is_edge() and not inside.is_empty():
		var normal := BuildRules.facing(turn)
		var front := inside.has(Vector2i(((spot + normal) / BuildRules.MODULE).floor()))
		var back := inside.has(Vector2i(((spot - normal) / BuildRules.MODULE).floor()))
		if front and not back:
			turn += 2
	if piece.kind == PieceData.Kind.HANG:
		spot += BuildRules.facing(turn) * hang_offset(entry)
	node.position = Vector3(spot.x, 0.0, spot.y)
	node.rotation.y = float(turn) * PI * 0.5


## Do meio da parede até a face dela.
func hang_offset(entry: Dictionary) -> float:
	for other: Dictionary in layout():
		var wall := BuildRules.piece_of(other)
		if wall.is_edge() and BuildRules.at(other).is_equal_approx(BuildRules.at(entry)):
			return BuildRules.half_wall(wall)
	return 0.0


## Um corpo por peça, com o índice dela em "piece" para a mira achar. O que se
## pendura e o que fica no chão só servem à mira (camada AIM_LAYER).
const AIM_LAYER := 1 << 10


func _add_body(node: Node3D, piece: PieceData, index: int) -> void:
	var body := StaticBody3D.new()
	body.collision_mask = 0
	body.set_meta("piece", index)
	node.add_child(body)
	var still := {"piece": piece.id, "x": 0.0, "z": 0.0, "turn": 0}
	var boxes := BuildRules.blockers(piece, still)
	var height := piece.height
	var bottom := 0.0
	body.collision_layer = (DungeonTavern.WALL_LAYER if piece.is_edge() else 0) | 1
	if boxes.is_empty():
		body.collision_layer = AIM_LAYER
		boxes.append(BuildRules.footprint(piece, still))
		height = 0.06
		if piece.kind == PieceData.Kind.HANG:
			boxes[0] = Rect2(-0.4, 0.0, 0.8, 0.3)
			bottom = 0.9
			height = 1.4
	for area in boxes:
		var box := BoxShape3D.new()
		box.size = Vector3(area.size.x, height, area.size.y)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = Vector3(area.get_center().x, bottom + height * 0.5, area.get_center().y)
		body.add_child(shape)


## Um poste em cada canto em que duas paredes do vilarejo se encontram.
func _build_corners(list: Array) -> void:
	var ends := {}
	for entry: Dictionary in list:
		var piece := BuildRules.piece_of(entry)
		if not piece.is_edge() or piece.low:
			continue
		var along := Vector2i.RIGHT if posmod(int(entry["turn"]), 2) == 0 else Vector2i.DOWN
		var center := Vector2i(BuildRules.at(entry).round())
		for side in [1, -1]:
			var corner: Vector2i = center - along * side
			if not ends.has(corner):
				ends[corner] = []
			(ends[corner] as Array).append([along * side, piece.look])
	for corner: Vector2i in ends:
		var arms: Array = ends[corner]
		if arms.size() != 2 or (arms[0][0] as Vector2i).x * (arms[1][0] as Vector2i).x + (arms[0][0] as Vector2i).y * (arms[1][0] as Vector2i).y != 0:
			continue
		var outward := -Vector2(arms[0][0] + arms[1][0])
		if String(arms[0][1]).ends_with("stone") or String(arms[1][1]).ends_with("stone"):
			var pillar := DungeonTavern._load("pillar")
			Weathering.apply(pillar)
			VillageKit.place(_pieces, pillar, Vector3(corner.x, 0.0, corner.y), 0.0, Vector3(0.38, 0.62, 0.38))
			continue
		var brick := String(arms[0][1]).ends_with("brick") and String(arms[1][1]).ends_with("brick")
		var spot := Vector2(corner) + outward * PieceModels.WALL_SHIFT
		VillageKit.place(_pieces, VillageKit.village("Corner_Exterior_Brick" if brick else "Corner_Exterior_Wood"), Vector3(spot.x, 0.0, spot.y), atan2(outward.x, outward.y) - PI * 0.25)


## O forro, o telhado e um lampião para um grupo de quadrados fechados. Num
## retângulo entra um telhado do kit; o resto ganha uma laje de tábuas.
func _build_roof(cells: Array) -> void:
	var low := cells[0] as Vector2i
	var high := low
	for cell: Vector2i in cells:
		low = low.min(cell)
		high = high.max(cell)
	var size := (high - low + Vector2i.ONE) * 2
	var center := Vector2(low) * BuildRules.MODULE + Vector2(size) * 0.5
	var full := cells.size() * 4 == size.x * size.y
	var wood := VillageKit.surface_material("wood", Color("9a7c60"))
	var top := VillageKit.STOREY
	for cell: Vector2i in cells:
		var spot := (Vector2(cell) + Vector2.ONE * 0.5) * BuildRules.MODULE
		PieceModels._box(_pieces, Vector3(2.0, 0.1, 2.0) if full else Vector3(2.5, 0.22, 2.5), Vector3(spot.x, top + (0.0 if full else 0.08), spot.y), wood)
	if full:
		_pitched_roof(center, size, top)
	var middle := Vector2(cells[cells.size() / 2] as Vector2i) * BuildRules.MODULE + Vector2.ONE if not full else center
	_lantern(Vector3(middle.x, top - 0.5, middle.y), maxf(float(maxi(size.x, size.y)), 4.0))


func _pitched_roof(center: Vector2, size: Vector2i, top: float) -> void:
	var base := Vector3(center.x, top, center.y)
	for turned: bool in [false, true]:
		var shape := Vector2i(size.y, size.x) if turned else size
		var model := "Roof_RoundTiles_%dx%d" % [shape.x, shape.y]
		if not ResourceLoader.exists(VillageKit.VILLAGE_DIR + model + ".gltf"):
			continue
		var roof := Node3D.new()
		roof.name = "Roof"
		roof.position = base
		roof.rotation.y = PI * 0.5 if turned else 0.0
		_pieces.add_child(roof)
		VillageKit.place(roof, VillageKit.village(model), Vector3.ZERO)
		for side in [1.0, -1.0]:
			VillageKit.place(roof, VillageKit.village("Roof_Front_Brick%d" % shape.x), Vector3(0.0, 0.0, side * shape.y * 0.5), 0.0 if side > 0.0 else PI)
		return
	# Fora dos tamanhos do kit: duas águas feitas na hora, com a cumeeira no lado maior.
	var holder := Node3D.new()
	holder.name = "Roof"
	holder.position = base
	var length := float(maxi(size.x, size.y))
	var across := float(mini(size.x, size.y))
	holder.rotation.y = 0.0 if size.x >= size.y else PI * 0.5
	_pieces.add_child(holder)
	Village.gabled_roof(holder, Vector3.ZERO, length + 0.4, across + 0.4, across * 0.6, 0.4, VillageKit.surface_material("roof"), VillageKit.surface_material("plaster"), VillageKit.surface_material("wood", PieceModels.TIMBER))


func _lantern(spot: Vector3, reach: float) -> void:
	var iron := CaveDressing.plain(Color("2b2622"), 0.6)
	var glass := CaveDressing.plain(Village.LAMP_COLOR, 0.4)
	glass.emission_enabled = true
	glass.emission = Village.LAMP_COLOR
	glass.emission_energy_multiplier = 2.0
	PieceModels._box(_pieces, Vector3(0.02, 0.45, 0.02), spot + Vector3(0.0, 0.3, 0.0), iron)
	PieceModels._box(_pieces, Vector3(0.2, 0.24, 0.2), spot, glass)
	PieceModels._box(_pieces, Vector3(0.26, 0.05, 0.26), spot + Vector3(0.0, 0.14, 0.0), iron)
	PieceModels._light(_pieces, spot + Vector3(0.0, -0.3, 0.0), Village.LAMP_COLOR, 1.6, reach)


## As estacas do lote e a placa, enquanto não há nada construído.
func _build_marks(empty: bool) -> void:
	if _marks != null:
		remove_child(_marks)
		_marks.queue_free()
		_marks = null
	if not empty:
		return
	_marks = Node3D.new()
	add_child(_marks)
	var wood := VillageKit.surface_material("wood", Color("b09070"))
	var rope := CaveDressing.plain(Color("c9b48a"), 1.0)
	for corner: Vector2 in [Vector2.ZERO, Vector2(rect.size.x, 0.0), rect.size, Vector2(0.0, rect.size.y)]:
		PieceModels._box(_marks, Vector3(0.09, 0.7, 0.09), Vector3(corner.x, 0.35, corner.y), wood)
	for z in [0.0, rect.size.y]:
		PieceModels._box(_marks, Vector3(rect.size.x, 0.02, 0.02), Vector3(rect.size.x * 0.5, 0.58, z), rope)
	for x in [0.0, rect.size.x]:
		PieceModels._box(_marks, Vector3(0.02, 0.02, rect.size.y), Vector3(x, 0.58, rect.size.y * 0.5), rope)
