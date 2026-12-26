class_name BuildSite
extends Node3D
## O terreno do restaurante e tudo o que o jogador construiu nele (GameState.building).
## Mostra as peças, põe sozinho os postes dos cantos, o forro, os lampiões do teto e o
## telhado do que as paredes fecham, e enche de mato os pedaços de terreno que ainda
## não são dele.

## O que está construído mudou.
signal rebuilt

const PLOT := Vector2(GameState.PLOT, GameState.PLOT)
## Visto de cima, as paredes ficam desta altura, para não tapar o que está atrás.
const CUT_HEIGHT := 0.34
## Um lampião no teto a cada tantos metros.
const LANTERN_STEP := 8.0
## Quanto a porta leva para abrir ou fechar.
const DOOR_SWING_TIME := 0.6

## Os quadrados de 2 m fechados por paredes (BuildRules.enclosed).
var inside := {}
## O que falta para abrir o salão.
var missing: PackedStringArray = []
var _pieces: Node3D
## Os postes e lampiões, refeitos quando as paredes mudam.
var _trim: Node3D
## O forro e o telhado, que somem na vista de cima.
var _roof: Node3D
var _land: Node3D
## Chave da peça -> {"node", "body"}: o que não mudou não se refaz.
var _shown := {}
var _roof_key := ""
var _land_key := ""
var _cut := false
var _door_open := true
var _door_tween: Tween


func _init() -> void:
	name = "BuildSite"


func _ready() -> void:
	_pieces = Node3D.new()
	_pieces.name = "Pieces"
	add_child(_pieces)
	refresh()


func layout() -> Array:
	return GameState.building


## Os pedaços de terreno comprados.
static func land() -> Array[Rect2]:
	var list: Array[Rect2] = []
	for index in GameState.parcels:
		list.append(GameState.parcel_rect(index))
	return list


## Está no terreno ou logo ao lado dele?
static func near(point: Vector3) -> bool:
	return Rect2(Vector2.ZERO, PLOT).grow(3.0).has_point(Vector2(point.x, point.z))


static func is_entrance(entry: Dictionary) -> bool:
	return BuildRules.piece_of(entry).is_edge() and BuildRules.at(entry).is_equal_approx(BuildRules.ENTRANCE)


func is_inside(point: Vector3) -> bool:
	return inside.has(Vector2i(floori(point.x / BuildRules.MODULE), floori(point.z / BuildRules.MODULE)))


## A primeira peça com este papel (PieceData.role), ou {}.
func find_role(role: String) -> Dictionary:
	for entry: Dictionary in layout():
		if BuildRules.piece_of(entry).role == role:
			return entry
	return {}


## O modelo da peça na cena, ou null.
func node_of(entry: Dictionary) -> Node3D:
	return _shown[_key(entry)]["node"] if not entry.is_empty() and _shown.has(_key(entry)) else null


## O chão que se pisa neste ponto: "madeira", "pedra" ou "terra".
func ground_at(point: Vector3) -> String:
	var spot := Vector2(point.x, point.z)
	for entry: Dictionary in layout():
		var piece := BuildRules.piece_of(entry)
		if piece.kind == PieceData.Kind.FLOOR and BuildRules.footprint(piece, entry).has_point(spot):
			return "madeira" if piece.look == "floor_wood" else "terra"
	return "terra"


# --- Mostrar --------------------------------------------------------------------

func _key(entry: Dictionary) -> String:
	return "%s %s %s %d" % [entry["piece"], entry["x"], entry["z"], _turn_of(entry)]


## Põe na cena o que mudou no que está guardado.
func refresh() -> void:
	var list := layout()
	inside = BuildRules.enclosed(PLOT, list)
	missing = BuildRules.missing(PLOT, list)
	var keep := {}
	for entry: Dictionary in list:
		var key := _key(entry)
		keep[key] = true
		if not _shown.has(key):
			_shown[key] = _show_piece(entry)
	for key: String in _shown.keys():
		if not keep.has(key):
			(_shown[key]["node"] as Node).queue_free()
			(_shown[key]["body"] as Node).queue_free()
			_shown.erase(key)
	var walls := ""
	for entry: Dictionary in list:
		if BuildRules.piece_of(entry).is_edge():
			walls += _key(entry) + ";"
	if walls != _roof_key:
		_roof_key = walls
		_build_trim(list)
	if str(GameState.parcels) != _land_key:
		_land_key = str(GameState.parcels)
		_build_land()
	_apply_cut()
	set_door_open(_door_open, false)
	rebuilt.emit()


func _show_piece(entry: Dictionary) -> Dictionary:
	var piece := BuildRules.piece_of(entry)
	var node := PieceModels.make(piece)
	_pieces.add_child(node)
	place(node, piece, entry)
	return {"node": node, "body": _add_body(node, piece), "piece": piece}


## O giro da peça na cena. A parede entre o lado de dentro e o de fora vira
## sozinha a face certa para a rua.
func _turn_of(entry: Dictionary, rooms := inside) -> int:
	var turn := int(entry["turn"])
	if BuildRules.piece_of(entry).is_edge() and not rooms.is_empty():
		var normal := BuildRules.facing(turn)
		var front := rooms.has(BuildRules._cell(BuildRules.at(entry) + normal))
		var back := rooms.has(BuildRules._cell(BuildRules.at(entry) - normal))
		if front and not back:
			turn += 2
	return posmod(turn, 4)


## Põe o modelo no lugar da peça; `rooms` são os quadrados fechados.
func place(node: Node3D, piece: PieceData, entry: Dictionary, rooms := inside) -> void:
	var spot := BuildRules.at(entry)
	var turn := _turn_of(entry, rooms)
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


## O que barra o garçom, num corpo separado do modelo (que encolhe na vista de cima).
func _add_body(node: Node3D, piece: PieceData) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = piece.id + "Body"
	body.collision_mask = 0
	body.collision_layer = (DungeonTavern.WALL_LAYER if piece.is_edge() and not piece.low else 0) | 1
	body.position = node.position
	body.rotation = node.rotation
	_pieces.add_child(body)
	for area in BuildRules.blockers(piece, {"piece": piece.id, "x": 0.0, "z": 0.0, "turn": 0}):
		var box := BoxShape3D.new()
		box.size = Vector3(area.size.x, piece.height, area.size.y)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = Vector3(area.get_center().x, piece.height * 0.5, area.get_center().y)
		body.add_child(shape)
	return body


# --- Vista de cima ----------------------------------------------------------------

## Tira o telhado e abaixa as paredes (a vista de quem constrói), ou os devolve.
func set_cut(cut: bool) -> void:
	_cut = cut
	_apply_cut()


func is_cut() -> bool:
	return _cut


func _apply_cut() -> void:
	_roof.visible = not _cut
	for key: String in _shown:
		var piece: PieceData = _shown[key]["piece"]
		if (piece.is_edge() and not piece.low) or piece.kind == PieceData.Kind.HANG:
			(_shown[key]["node"] as Node3D).scale.y = CUT_HEIGHT if _cut else 1.0
	_trim.scale.y = CUT_HEIGHT if _cut else 1.0


# --- A porta da rua -----------------------------------------------------------------

func _door_leaf() -> Node3D:
	for entry: Dictionary in layout():
		if is_entrance(entry):
			var node := node_of(entry)
			return node.find_child(PieceModels.LEAF, true, false) as Node3D if node != null else null
	return null


## Abre ou fecha a folha da porta em que a fila espera.
func set_door_open(open: bool, animate := true) -> void:
	_door_open = open
	var leaf := _door_leaf()
	if leaf == null:
		return
	var target := PieceModels.LEAF_OPEN if open else 0.0
	if _door_tween != null:
		_door_tween.kill()
	if not animate or not is_inside_tree():
		leaf.rotation.y = target
		return
	_door_tween = create_tween()
	_door_tween.tween_property(leaf, "rotation:y", target, DOOR_SWING_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func is_door_open() -> bool:
	var leaf := _door_leaf()
	return leaf != null and absf(leaf.rotation.y) > 0.1


# --- Postes, forro e telhado -----------------------------------------------------------

func _build_trim(list: Array) -> void:
	for old in [_trim, _roof]:
		if old != null:
			remove_child(old)
			old.queue_free()
	_trim = Node3D.new()
	_trim.name = "Trim"
	add_child(_trim)
	_roof = Node3D.new()
	_roof.name = "Roofs"
	add_child(_roof)
	_build_corners(list)
	for group in BuildRules.regions(inside):
		_build_roof(group)


## Um poste em cada canto em que duas paredes se encontram, e um pilar de madeira
## onde uma parede acaba sozinha ou várias se cruzam.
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
	var timber := VillageKit.surface_material("wood", PieceModels.TIMBER)
	for corner: Vector2i in ends:
		var arms: Array = ends[corner]
		var straight: bool = arms.size() == 2 and arms[0][0] == -(arms[1][0] as Vector2i)
		if straight:
			continue
		if arms.any(func(arm: Array) -> bool: return String(arm[1]).ends_with("stone")):
			var pillar := DungeonTavern._load("pillar")
			Weathering.apply(pillar)
			VillageKit.place(_trim, pillar, Vector3(corner.x, 0.0, corner.y), 0.0, Vector3(0.38, 0.62, 0.38))
			continue
		if arms.size() != 2:
			PieceModels._box(_trim, Vector3(0.44, VillageKit.STOREY, 0.44), Vector3(corner.x, VillageKit.STOREY * 0.5, corner.y), timber)
			continue
		var outward := -Vector2(arms[0][0] + arms[1][0])
		# No canto que entra na sala (o de um L), o lado de fora é o outro.
		if inside.has(BuildRules._cell(Vector2(corner) + outward)) and not inside.has(BuildRules._cell(Vector2(corner) - outward)):
			outward = -outward
			# Por dentro, a ponta das duas paredes fica à vista: um pilar as fecha.
			PieceModels._box(_trim, Vector3(0.4, VillageKit.STOREY, 0.4), Vector3(corner.x - outward.x * 0.05, VillageKit.STOREY * 0.5, corner.y - outward.y * 0.05), timber)
		var brick := String(arms[0][1]).ends_with("brick") and String(arms[1][1]).ends_with("brick")
		var spot := Vector2(corner) + outward * PieceModels.WALL_SHIFT
		VillageKit.place(_trim, VillageKit.village("Corner_Exterior_Brick" if brick else "Corner_Exterior_Wood"), Vector3(spot.x, 0.0, spot.y), atan2(outward.x, outward.y) - PI * 0.25)


## O forro, o telhado e os lampiões de um grupo de quadrados fechados. O retângulo
## dos tamanhos do kit ganha o telhado dele; qualquer outro formato, o RoofShape.
func _build_roof(cells: Array) -> void:
	var low := cells[0] as Vector2i
	var high := low
	for cell: Vector2i in cells:
		low = low.min(cell)
		high = high.max(cell)
	var size := (high - low + Vector2i.ONE) * 2
	var center := Vector2(low) * BuildRules.MODULE + Vector2(size) * 0.5
	var plank := VillageKit.surface_material("wood", Color("9a7c60"))
	var beam := VillageKit.surface_material("wood", PieceModels.TIMBER)
	var top := VillageKit.STOREY
	for cell: Vector2i in cells:
		var spot := (Vector2(cell) + Vector2.ONE * 0.5) * BuildRules.MODULE
		PieceModels._box(_roof, Vector3(2.0, 0.1, 2.0), Vector3(spot.x, top, spot.y), plank)
		PieceModels._box(_roof, Vector3(2.0, 0.18, 0.16), Vector3(spot.x, top - 0.12, spot.y), beam)
		# De duas em duas vigas, um maço de ervas; no meio da sala não, que é do lampião.
		if PaintedMaterials.LOOK.trinkets and posmod(cell.x * 3 + cell.y * 5, 4) == 0 and spot.distance_to(center) > 1.2:
			PropMesh.show(_roof, VillageDressing.hanging_herbs(cell.x + cell.y * 2), Vector3(spot.x + 0.45, top - 0.2, spot.y), float(cell.x), false, 25.0)
	if cells.size() * 4 != size.x * size.y or not _kit_roof(center, size, top):
		_shaped_roof(cells, top)
	var count := Vector2i((Vector2(size) / LANTERN_STEP).ceil())
	for x in range(count.x):
		for z in range(count.y):
			var spot := Vector2(low) * BuildRules.MODULE + (Vector2(x, z) + Vector2.ONE * 0.5) * Vector2(size) / Vector2(count)
			if inside.has(BuildRules._cell(spot)):
				_lantern(Vector3(spot.x, top - 0.6, spot.y), clampf(float(maxi(size.x, size.y)), 5.0, 9.0))


func _kit_roof(center: Vector2, size: Vector2i, top: float) -> bool:
	for turned: bool in [false, true]:
		var shape := Vector2i(size.y, size.x) if turned else size
		var model := "Roof_RoundTiles_%dx%d" % [shape.x, shape.y]
		if not ResourceLoader.exists(VillageKit.VILLAGE_DIR + model + ".gltf"):
			continue
		var roof := Node3D.new()
		roof.name = "Roof"
		roof.position = Vector3(center.x, top, center.y)
		roof.rotation.y = PI * 0.5 if turned else 0.0
		_roof.add_child(roof)
		VillageKit.place(roof, VillageKit.village(model), Vector3.ZERO)
		for side in [1.0, -1.0]:
			VillageKit.place(roof, VillageKit.village("Roof_Front_Brick%d" % shape.x), Vector3(0.0, 0.0, side * shape.y * 0.5), 0.0 if side > 0.0 else PI)
		return true
	return false


func _shaped_roof(cells: Array, top: float) -> void:
	var roof := MeshInstance3D.new()
	roof.name = "Roof"
	roof.mesh = RoofShape.mesh(cells)
	roof.material_override = PaintedMaterials.roof(0, true)
	# O beiral desce um pouco abaixo do alto da parede; o forro fica por baixo.
	roof.position.y = top + 0.12
	_roof.add_child(roof)
	var wood := VillageKit.surface_material("wood", PieceModels.TIMBER)
	for line in RoofShape.eaves(cells):
		var from: Vector2 = line[0]
		var to: Vector2 = line[1]
		var middle := (from + to) * 0.5
		var size := Vector3(absf(to.x - from.x) + 0.08, 0.2, absf(to.y - from.y) + 0.08)
		PieceModels._box(_roof, size, Vector3(middle.x, top + 0.02 - RoofShape.STEP * RoofShape.SLOPE, middle.y), wood)


func _lantern(spot: Vector3, reach: float) -> void:
	PieceModels._box(_roof, Vector3(0.02, 0.32, 0.02), spot + Vector3(0.0, 0.42, 0.0), PaintedMaterials.metal(VillageDressing.IRON))
	PropMesh.show(_roof, VillageDressing.lantern_mesh(), spot, 0.0, false).scale = Vector3.ONE * 1.25
	# A luz fica fora do telhado, para continuar acesa na vista de cima.
	var look := PaintedMaterials.LOOK
	var light := OmniLight3D.new()
	light.position = spot + Vector3(0.0, -0.3, 0.0)
	light.light_color = look.lamp_light
	light.light_energy = look.lamp_energy
	light.omni_range = reach
	light.omni_attenuation = 1.2
	light.shadow_enabled = look.lamp_shadows
	light.shadow_blur = 2.0
	light.shadow_opacity = 0.65
	light.distance_fade_enabled = true
	light.distance_fade_shadow = 12.0
	light.distance_fade_begin = 60.0
	_trim.add_child(light)
	LightFlicker.add(light, 0.1, 0.0)


# --- O terreno --------------------------------------------------------------------------

## O mato, as pedras, as estacas e a corda dos pedaços que ainda estão à venda.
func _build_land() -> void:
	if _land != null:
		remove_child(_land)
		_land.queue_free()
	_land = Node3D.new()
	_land.name = "WildLand"
	add_child(_land)
	var wood := VillageKit.surface_material("wood", Color("b09070"))
	var rope := CaveDressing.plain(Color("c9b48a"), 1.0)
	var sizes := {"Grass_Wispy_Tall": [0.4, 0.7, 60], "Grass_Common_Tall": [0.4, 0.7, 50], "Fern_1": [0.3, 0.5, 9], "Bush_Common": [0.5, 0.9, 5], "Flower_3_Group": [0.25, 0.4, 7], "Rock_Medium_1": [0.2, 0.45, 3]}
	var weeds := {}
	for index in range(GameState.PARCELS * GameState.PARCELS):
		if GameState.owns_parcel(index):
			continue
		var area := GameState.parcel_rect(index)
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + index
		for piece: String in sizes:
			if not weeds.has(piece):
				weeds[piece] = [] as Array[Transform3D]
			for _count in range(int(sizes[piece][2])):
				var spot := area.position + Vector2(rng.randf_range(0.7, area.size.x - 0.7), rng.randf_range(0.7, area.size.y - 0.7))
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(sizes[piece][0], sizes[piece][1]))
				(weeds[piece] as Array[Transform3D]).append(Transform3D(basis, Vector3(spot.x, 0.0, spot.y)))
		Meadow.carpet(_land, area.grow(-0.3), Rect2(Vector2.ZERO, PLOT), 940 + index, func(_spot: Vector2) -> float: return 1.0)
		for corner: Vector2 in [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]:
			var inner := corner.move_toward(area.get_center(), 0.35)
			PieceModels._box(_land, Vector3(0.09, 0.7, 0.09), Vector3(inner.x, 0.35, inner.y), wood)
		var center := area.get_center()
		for side: float in [-1.0, 1.0]:
			PieceModels._box(_land, Vector3(area.size.x - 0.5, 0.02, 0.02), Vector3(center.x, 0.58, center.y + side * (area.size.y * 0.5 - 0.25)), rope)
			PieceModels._box(_land, Vector3(0.02, 0.02, area.size.y - 0.5), Vector3(center.x + side * (area.size.x * 0.5 - 0.25), 0.58, center.y), rope)
	for piece: String in weeds:
		VillageKit.scatter(_land, piece, weeds[piece], piece.begins_with("Rock") or piece.begins_with("Bush"), 45.0, VillageKit.rock_material(0.2, Color("b0a69a")) if piece.begins_with("Rock") else null)
