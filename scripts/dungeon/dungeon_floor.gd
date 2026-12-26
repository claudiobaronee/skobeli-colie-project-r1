class_name DungeonFloor
extends Node3D
## Monta um andar da masmorra a partir da planta (DungeonLayout) com as peças
## do KayKit Dungeon Remastered (CC0): chão de pedra, paredes com colisão,
## pilares nos cantos, tochas, entulho e barris. Põe a escada de volta para a
## taverna na sala de entrada e o baú na sala mais funda.
##
## As peças são de 4 m e entram com metade do tamanho, como na taverna.
##
## O andar fica dentro da rocha maciça (RockMass), que se cava golpe a golpe e
## faz também o teto de tudo: as salas têm chão de pedra, paredes de tijolo
## (que caem junto com a rocha de trás) e tochas; as cavernas naturais, as
## galerias e os túneis têm chão de rocha bruta, e CaveHalls enfeita as
## cavernas.

const SCALE := 0.5
const WALL_HEIGHT_SCALE := 0.6
const WALL_HEIGHT := 4.0 * WALL_HEIGHT_SCALE
const WALL_THICKNESS := 0.5
const TORCH_COLOR := DungeonTavern.TORCH_COLOR

var layout: DungeonLayout
## Onde fica a escada para a taverna (o pé dela).
var stairs_spot := Vector3.ZERO
## Para onde o explorador olha ao chegar (para dentro da sala de entrada).
var arrival_spot := Vector3.ZERO
var chest_spot := Vector3.ZERO
var chest_lid: Node3D
## Catacumbas alagadas: poças grandes pelo chão, que deixam o explorador mais
## lento (in_water), e a luz das salas azul-esverdeada.
var flooded := false
## As poças que atrasam: {"center": Vector3, "size": Vector2, "yaw": float}.
var water: Array[Dictionary] = []
## Ninho das aranhas: teias pelo chão, que deixam o explorador mais lento
## (in_web), teias penduradas nos cantos e a luz fria, meio violeta.
var webbed := false
## As teias do chão: {"center": Vector3, "radius": float}.
var webs: Array[Dictionary] = []
## Biblioteca afundada: luz dourada fraca, estantes nas paredes, estantes
## caídas que seguram tiros (on_shelf) e poças com livros boiando.
var library := false
## Salão do Rei Esqueleto: luz vermelha, braseiros e estandartes rasgados, e a
## sala do baú vira a do trono, de teto alto.
var royal := false
## O meio do assento do trono e para onde ele olha (o meio da sala).
var throne_spot := Vector3.ZERO
var throne_forward := Vector3.BACK
## As luzes dos braseiros da sala do trono, mais fortes na segunda fase.
var throne_lights: Array[OmniLight3D] = []
const ROYAL_LIGHT := Color("ff6a48")
## O teto da sala do trono: o rei tem 2,8 m, e o resto do andar, 2,4 m de teto.
const THRONE_CEILING := 4.6
## Do meio da sala do trono até a parede, em metros.
const SPECIAL_REACH := DungeonLayout.SPECIAL_ROOM * DungeonLayout.TILE * 0.5
## As estantes caídas e o trono: {"center": Vector3, "yaw": float} e, no
## trono, "size" (largura e fundo).
var shelves: Array[Dictionary] = []
const LIBRARY_LIGHT := Color("ffc061")
const WEB_SHADER := preload("res://scripts/world/spider_web.gdshader")
const WEB_LIGHT := Color("b9a6e8")
## Altura da teia do chão (acima do ladrilho e da poça).
const WEB_HEIGHT := 0.04
const WATER_LIGHT := Color("7fd6c8")
## Altura da água acima do chão (o ladrilho tem 2,5 cm).
const WATER_HEIGHT := 0.03
## A pedra de esconder fica a esta distância do rogue, do lado da porta.
const HIDE_GAP := 1.1
## Os cantos com caixas, barris ou pedras, e os ladrilhos em volta deles.
var _props := {}
var _taken := {}
## Onde já agacha um rogue.
var _hiding_tiles: Array[Vector2i] = []
## A rocha que se cava (todo ladrilho de layout.rock).
var rock_mass: RockMass
## Os baús pequenos dos bolsões escondidos e o da câmara selada:
## {"spot": Vector3, "lid": Node3D, "opened": bool, "vault": bool}.
var caches: Array[Dictionary] = []
## Onde há algo com colisão no chão das cavernas (CaveHalls).
var cave_blocks: Array[Vector3] = []


## `floor_kind`: o chão especial do nível ("water", "webs", "library", "throne" ou "").
func _init(p_layout: DungeonLayout, floor_kind := "") -> void:
	name = "DungeonFloor"
	layout = p_layout
	flooded = floor_kind == "water"
	webbed = floor_kind == "webs"
	library = floor_kind == "library"
	royal = floor_kind == "throne"


## O chão especial do nível, a chave das cores dele em AmbienceStyle.level_tints.
func level_look() -> String:
	return "water" if flooded else ("webs" if webbed else ("library" if library else ("throne" if royal else "")))


func _ready() -> void:
	_build_environment()
	_build_ground()
	_build_tiles()
	rock_mass = RockMass.new(layout, {layout.treasure: THRONE_CEILING} if royal else {}, level_look())
	add_child(rock_mass)
	_build_walls()
	if royal:
		_raise_throne_walls()
	_build_pockets()
	for index in range(layout.rooms.size()):
		_dress_room(index)
	_build_stairs()
	_build_chest()
	_build_details()
	CaveHalls.new(self).build()
	if library:
		_build_library()
	if royal:
		_build_royal_rooms()
	if flooded or library:
		_build_water()
	if webbed:
		_build_webs()
	Weathering.apply(self)
	var grade := ScreenGrade.new()
	if flooded:
		grade.shadow_tint = Vector3(0.72, 1.0, 1.08)
		grade.light_tint = Vector3(0.8, 1.04, 1.02)
	elif webbed:
		grade.shadow_tint = Vector3(0.92, 0.86, 1.08)
		grade.light_tint = Vector3(0.98, 0.96, 1.04)
	elif library:
		grade.shadow_tint = Vector3(1.06, 0.94, 0.8)
		grade.light_tint = Vector3(1.05, 1.0, 0.88)
	elif royal:
		grade.shadow_tint = Vector3(1.1, 0.86, 0.88)
		grade.light_tint = Vector3(1.05, 0.95, 0.92)
	add_child(grade)


func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("0e0d1a")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("3f9a94") if flooded else (Color("5a4a7a") if webbed else (Color("8a6536") if library else Color("4a5888")))
	# Escuro entre as tochas, para a tocha do explorador pesar (nas
	# Catacumbas, um pouco mais de luz ambiente, que é azul-esverdeada).
	environment.ambient_light_energy = 0.45 if flooded else 0.2
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	# O fundo some numa névoa azul-escura, não num preto chapado.
	environment.fog_light_color = Color("0f2224") if flooded else (Color("1a1222") if webbed else (Color("1c140b") if library else Color("121022")))
	environment.fog_depth_begin = 9.0
	environment.fog_depth_end = 28.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.9
	environment.glow_bloom = 0.05
	environment.glow_hdr_threshold = 0.9
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.1
	environment.adjustment_saturation = 0.92
	CaveDressing.refine_environment(environment, Color("5fb3a8") if flooded else (Color("8a744c") if library else Color("6f8a86")), 0.04 if flooded else 0.02)
	if royal:
		environment.ambient_light_color = Color("8a3a3c")
		environment.fog_light_color = Color("1e0c0f")
	environment.ambient_light_energy *= PaintedMaterials.LOOK.cave_ambient
	# A câmera só vê até onde a névoa fecha (DungeonRun): o fundo é da cor dela.
	environment.background_color = environment.fog_light_color
	world.environment = environment
	add_child(world)
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-60.0, -35.0, 0.0)
	moon.light_color = Color("6fc8c0") if flooded else (Color("9a86c8") if webbed else (Color("c8a468") if library else Color("7f90c8")))
	if royal:
		moon.light_color = Color("c86a5a")
	moon.light_energy = 0.22
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 30.0
	add_child(moon)


## Um chão de colisão só, por baixo do andar todo.
func _build_ground() -> void:
	var span := Vector2(DungeonLayout.GRID * DungeonLayout.CELL) * DungeonLayout.TILE
	var ground := StaticBody3D.new()
	ground.name = "GroundCollider"
	add_child(ground)
	# Um plano sem fim: numa caixa do tamanho do andar a conta da colisão perde
	# precisão, e quem anda encostado em algo trava no chão.
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	# O chão de rocha bruta, que aparece nos túneis cavados.
	var plane := PlaneMesh.new()
	plane.size = span + Vector2.ONE * 4.0
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "CaveGround"
	floor_mesh.mesh = plane
	floor_mesh.position = Vector3(span.x * 0.5, 0.0, span.y * 0.5)
	floor_mesh.material_override = PaintedMaterials.cave_rock(level_look(), Color(0.72, 0.68, 0.68))
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)


func _build_tiles() -> void:
	for tile: Vector2i in layout.floor_tiles:
		if layout.is_cave(tile):
			continue
		var variant := absi(tile.x * 7 + tile.y * 13) % 9
		var piece := "floor_tile_large"
		if layout.in_pocket(tile) or layout.in_vault(tile):
			piece = "floor_tile_large_rocks"
		elif variant == 0:
			piece = "floor_tile_large_rocks"
		elif variant == 4 and not _is_corridor(tile) and not in_throne_room(tile):
			piece = "floor_tile_big_grate"
		var model := _model(piece, DungeonLayout.tile_to_world(tile), 0.0, Vector3.ONE * SCALE)
		if piece == "floor_tile_big_grate":
			model.position.y = 0.01


## O tom da rocha do teto: o mesmo de RockMass.
const CEILING_TINT := Color(0.82, 0.78, 0.74)
## O raio do buraco da saída, no teto em cima da escada.
const EXIT_HOLE_RADIUS := 0.7


## Se o ladrilho é da sala do trono (só no Salão do Rei).
func in_throne_room(tile: Vector2i) -> bool:
	return royal and (layout.rooms[layout.treasure]["rect"] as Rect2i).has_point(tile)


## A segunda fileira de paredes da sala do trono, que tem o teto alto. Ela fica
## no lugar quando se cava a de baixo.
func _raise_throne_walls() -> void:
	var rect: Rect2i = layout.rooms[layout.treasure]["rect"]
	var base := WALL_HEIGHT - 0.01
	var tall := (THRONE_CEILING - base) / 4.0
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var tile := Vector2i(x, y)
			for step in DungeonLayout.DIRECTIONS:
				if rect.has_point(tile + step):
					continue
				var offset := Vector3(step.x, 0.0, step.y) * (DungeonLayout.TILE * 0.5 + WALL_THICKNESS * 0.5) + Vector3(0.0, base, 0.0)
				var wall := _model("wall_cracked" if (x + y) % 4 == 0 else "wall", DungeonLayout.tile_to_world(tile) + offset, _wall_yaw(step), Vector3(SCALE, tall, SCALE))
				rock_mass.add_cover(wall, _wall_area(wall, step), base, THRONE_CEILING)


## Parede de tijolo em toda borda de sala que dá para a rocha, e um pilar em
## cada canto que fica para fora. A rocha atrás tem a colisão; a parede é só
## a vista, e cai quando o golpe tira a rocha de trás dela (RockMass.covers).
func _build_walls() -> void:
	var pillars := {}
	for room in layout.rooms:
		var rect: Rect2i = room["rect"]
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var tile := Vector2i(x, y)
				var center := DungeonLayout.tile_to_world(tile)
				for step in DungeonLayout.DIRECTIONS:
					# Sem parede na passagem para as cavernas.
					if rect.has_point(tile + step) or layout.is_cave(tile + step):
						continue
					var offset := Vector3(step.x, 0.0, step.y) * (DungeonLayout.TILE * 0.5 + WALL_THICKNESS * 0.5)
					var pieces := ["wall", "wall", "wall_cracked", "wall", "wall_arched", "wall", "wall_shelves", "wall"]
					var piece: String = pieces[absi(tile.x * 5 + tile.y * 3 + step.x) % pieces.size()]
					var wall := _model(piece, center + offset, _wall_yaw(step), Vector3(SCALE, WALL_HEIGHT_SCALE, SCALE))
					_cover(tile + step, wall, _wall_area(wall, step))
				for corner in [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]:
					if rect.has_point(tile + Vector2i(corner.x, 0)) or rect.has_point(tile + Vector2i(0, corner.y)):
						continue
					var spot := center + Vector3(corner.x, 0.0, corner.y) * (DungeonLayout.TILE * 0.5 + WALL_THICKNESS * 0.5)
					var key := Vector2i(roundi(spot.x * 4.0), roundi(spot.z * 4.0))
					if not pillars.has(key):
						pillars[key] = true
						var pillar := _model("pillar", spot, 0.0, Vector3(0.42, WALL_HEIGHT_SCALE * 1.04, 0.42))
						# O pilar cai quando a rocha em volta dele é cavada.
						_cover(tile + corner, pillar, Rect2(Vector2(spot.x, spot.z) - Vector2.ONE * 0.5, Vector2.ONE))


## A área que uma parede cobre no chão.
func _wall_area(wall: Node3D, step: Vector2i) -> Rect2:
	var across := Vector2(0.9, 2.1) if step.x != 0 else Vector2(2.1, 0.9)
	return Rect2(Vector2(wall.position.x, wall.position.z) - across * 0.5, across)


func _cover(rock_tile: Vector2i, node: Node3D, area: Rect2) -> void:
	if layout.is_rock(rock_tile):
		rock_mass.add_cover(node, area)


## A parede olha para dentro do ladrilho (o mesmo giro das paredes da taverna).
func _wall_yaw(step: Vector2i) -> float:
	if step == Vector2i.UP:
		return 0.0
	if step == Vector2i.DOWN:
		return PI
	if step == Vector2i.LEFT:
		return PI * 0.5
	return -PI * 0.5


func _is_corridor(tile: Vector2i) -> bool:
	return layout.is_tunnel(tile) or layout.is_cave(tile)


## Luz no meio da sala, duas tochas na parede de cima e alguns objetos nos
## cantos. Tudo depende só da planta, então o mesmo andar sai igual.
func _dress_room(index: int) -> void:
	var room := layout.rooms[index]
	var rect: Rect2i = room["rect"]
	var center := layout.room_center(index)
	var size := float(maxi(rect.size.x, rect.size.y)) * DungeonLayout.TILE
	var room_light := WATER_LIGHT if flooded else (TORCH_COLOR.lerp(WEB_LIGHT, 0.5) if webbed else (LIBRARY_LIGHT if library else (ROYAL_LIGHT if royal else TORCH_COLOR)))
	add_light(center + Vector3(0.0, 3.8 if royal and index == layout.treasure else 2.8, 0.0), room_light, (1.6 if room["kind"] == "entrance" else 1.3) * (0.6 if royal else 1.0), size * 0.9)
	# Tochas nas paredes de cima e de baixo, onde não há corredor.
	for row in [rect.position.y, rect.end.y - 1]:
		var outward := -1 if row == rect.position.y else 1
		for column in [rect.position.x + 1, rect.end.x - 2]:
			var tile := Vector2i(column, row)
			if layout.is_floor(tile + Vector2i(0, outward)):
				continue
			var wall_point := DungeonLayout.tile_to_world(tile) + Vector3(0.0, 1.5, outward * (DungeonLayout.TILE * 0.5 - 0.05))
			_torch(wall_point, 0.0 if outward < 0 else PI)
	if room["kind"] == "entrance":
		return
	var props := ["barrel_small", "crates_stacked", "rubble_half", "barrel_small_stack", "rubble_large", "box_stacked"]
	var corners := [
		Vector2i(rect.position.x, rect.position.y), Vector2i(rect.end.x - 1, rect.position.y),
		Vector2i(rect.position.x, rect.end.y - 1), Vector2i(rect.end.x - 1, rect.end.y - 1),
	]
	var seed_index := absi(layout.seed_value + index * 31)
	for i in range(2):
		var corner: Vector2i = corners[(seed_index + i * 3) % corners.size()]
		if _touches_corridor(corner):
			continue
		var piece: String = props[(seed_index / 3 + i) % props.size()]
		var inward := (Vector3(layout.room_center(index)) - DungeonLayout.tile_to_world(corner)).normalized() * 0.35
		var rock := DungeonTavern.is_big_rock(piece)
		var model := _model(piece, DungeonLayout.tile_to_world(corner) - inward * 0.6, float(seed_index % 7) * 0.5, Vector3.ONE * 0.5, 0 if rock else 1)
		if rock:
			DungeonTavern.rock_collider(self, model)
		# O canto e os ladrilhos ao lado dele (a pedra grande passa do canto).
		_props[corner] = true
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				_taken[corner + Vector2i(dx, dy)] = true


## Põe uma pedra grande na sala `index` para um rogue se esconder atrás e
## devolve {"spot": onde ele agacha, "rock": o corpo da pedra, "watch": a
## porta que ele vigia}; vazio se a sala não tem lugar. O lugar é o mais
## longe das portas, fora dos cantos com caixas, da linha das portas (por
## onde se cruza a sala) e das outras pedras de esconder.
func add_hiding_rock(index: int) -> Dictionary:
	var rect: Rect2i = layout.rooms[index]["rect"]
	var center := layout.room_center_tile(index)
	var doors := _door_tiles(rect)
	var best := Vector2i.ZERO
	var best_score := -1.0
	# Sala pequena e cheia: cada volta deixa uma regra de lado (primeiro o
	# espaço entre rogues, depois a volta dos cantos, depois a das portas).
	for strictness in [3, 2, 1, 0]:
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				var tile := Vector2i(x, y)
				if tile.x == center.x or tile.y == center.y or _props.has(tile) or _hiding_tiles.has(tile):
					continue
				if strictness >= 3 and _near_hiding_rock(tile):
					continue
				if strictness >= 2 and _taken.has(tile):
					continue
				var score := 99.0
				for door: Vector2i in doors:
					score = minf(score, Vector2(tile - door).length())
				if strictness >= 1 and score <= 1.5:
					continue
				if score > best_score:
					best_score = score
					best = tile
		if best_score >= 0.0:
			break
	if best_score < 0.0:
		return {}
	var spot := DungeonLayout.tile_to_world(best)
	var watch := layout.room_center(index)
	var nearest := INF
	for door: Vector2i in doors:
		var door_point := DungeonLayout.tile_to_world(door)
		if door_point.distance_to(spot) < nearest:
			nearest = door_point.distance_to(spot)
			watch = door_point
	var toward := watch - spot
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else Vector3.FORWARD
	# A pedra de frente para a porta, com o lado comprido atravessado.
	var model := _model("rubble_half", spot + toward * HIDE_GAP, atan2(toward.x, toward.z), Vector3.ONE * 0.5)
	var body := DungeonTavern.rock_collider(self, model)
	body.name = "HidingRock"
	_hiding_tiles.append(best)
	return {"spot": spot, "rock": body, "watch": watch}


func _near_hiding_rock(tile: Vector2i) -> bool:
	for other in _hiding_tiles:
		if absi(other.x - tile.x) <= 1 and absi(other.y - tile.y) <= 1:
			return true
	return false


## Os ladrilhos da borda da sala por onde entra um corredor.
func _door_tiles(rect: Rect2i) -> Array[Vector2i]:
	var doors: Array[Vector2i] = []
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var tile := Vector2i(x, y)
			for step in DungeonLayout.DIRECTIONS:
				if not rect.has_point(tile + step) and layout.is_floor(tile + step):
					doors.append(tile)
					break
	return doors


func _touches_corridor(tile: Vector2i) -> bool:
	for step in DungeonLayout.DIRECTIONS:
		var next := tile + step
		if layout.is_floor(next) and _is_corridor(next):
			return true
	return false


## A escada de volta: uma escada de mão de madeira encostada na parede da
## esquerda da sala de entrada, subindo para a luz da taverna.
func _build_stairs() -> void:
	var rect: Rect2i = layout.rooms[layout.entrance]["rect"]
	var row := layout.room_center_tile(layout.entrance).y
	var wall_tile := Vector2i(rect.position.x, row)
	var wall_x := DungeonLayout.tile_to_world(wall_tile).x - DungeonLayout.TILE * 0.5
	stairs_spot = Vector3(wall_x + 0.9, 0.0, DungeonLayout.tile_to_world(wall_tile).z)
	arrival_spot = stairs_spot + Vector3(3.4, 0.0, 0.0)
	var ladder := Node3D.new()
	ladder.name = "Ladder"
	ladder.position = Vector3(wall_x + 0.62, 0.0, stairs_spot.z)
	ladder.rotation.z = deg_to_rad(12.0)
	add_child(ladder)
	var wood := VillageKit.surface_material("wood", Color("b07c50"))
	for side in [-0.32, 0.32]:
		_box(ladder, Vector3(0.09, 4.2, 0.09), Vector3(0.0, 2.1, side), wood)
	var rung := 0.3
	while rung < 4.0:
		_box(ladder, Vector3(0.07, 0.06, 0.7), Vector3(0.0, rung, 0.0), wood)
		rung += 0.36
	# A luz quente da taverna descendo pela abertura.
	var spot := SpotLight3D.new()
	spot.position = Vector3(wall_x + 0.6, 5.5, stairs_spot.z)
	spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	spot.light_color = Color("ffcf8a")
	spot.light_energy = 6.0
	spot.spot_range = 8.0
	spot.spot_angle = 26.0
	add_child(spot)
	add_light(stairs_spot + Vector3(0.6, 1.0, 0.0), Color("ffc27a"), 0.8, 3.5)
	_model("candle_triple", stairs_spot + Vector3(0.2, 0.0, 1.1), 0.0, Vector3.ONE * 0.5)
	# Onde a escada entra no teto, um buraco escuro na pedra: a saída.
	var ladder_top := tan(ladder.rotation.z) * WALL_HEIGHT
	_build_exit_hole(Vector3(wall_x + 0.62 - ladder_top + 0.5, WALL_HEIGHT, stairs_spot.z))


## O buraco da saída no teto, só de vista: uma boca irregular preta por dentro,
## que escurece até a borda, e pedras quebradas em volta.
func _build_exit_hole(center: Vector3) -> void:
	var hole := Node3D.new()
	hole.name = "ExitHole"
	hole.position = center
	add_child(hole)
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 31 + 7
	var points := 18
	var radii: Array[float] = []
	for i in range(points):
		radii.append(EXIT_HOLE_RADIUS * rng.randf_range(0.78, 1.12))
	# O miolo preto e, em volta, um anel que vai do preto ao transparente.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var black := Color(0.0, 0.0, 0.0, 1.0)
	var clear := Color(0.0, 0.0, 0.0, 0.0)
	for i in range(points):
		var a0 := TAU * i / points
		var a1 := TAU * (i + 1) / points
		var inner0 := Vector3(cos(a0), 0.0, sin(a0)) * radii[i]
		var inner1 := Vector3(cos(a1), 0.0, sin(a1)) * radii[(i + 1) % points]
		var outer0 := inner0 * 1.35
		var outer1 := inner1 * 1.35
		for vertex in [[Vector3.ZERO, black], [inner0, black], [inner1, black],
				[inner0, black], [outer0, clear], [outer1, clear],
				[inner0, black], [outer1, clear], [inner1, black]]:
			surface.set_color(vertex[1])
			surface.set_normal(Vector3.DOWN)
			surface.add_vertex(vertex[0])
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mouth := MeshInstance3D.new()
	mouth.name = "Mouth"
	mouth.mesh = surface.commit()
	mouth.material_override = material
	# Um pouco abaixo do teto, que é calombudo.
	mouth.position.y = -0.14
	mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.add_child(mouth)
	# Uma luz fraca logo abaixo, para o teto em volta aparecer e o buraco se
	# destacar escuro nele.
	var glow := OmniLight3D.new()
	glow.position = Vector3(0.9, -0.9, 0.0)
	glow.light_color = Color("ffc27a")
	glow.light_energy = 0.9
	glow.omni_range = 3.2
	hole.add_child(glow)
	# A borda de rocha quebrada.
	var rock := PaintedMaterials.cave_rock(level_look(), CEILING_TINT)
	for i in range(points):
		if rng.randf() < 0.35:
			continue
		var angle := TAU * i / points + rng.randf_range(-0.1, 0.1)
		var chunk := MeshInstance3D.new()
		chunk.mesh = CaveDressing.rock_blob(60 + i, Color("3d3530"), Color("8a7c6c"), 0.3)
		chunk.material_override = rock
		chunk.position = Vector3(cos(angle), 0.0, sin(angle)) * radii[i] * 1.12 + Vector3(0.0, -0.06, 0.0)
		chunk.scale = Vector3(rng.randf_range(0.09, 0.15), rng.randf_range(0.05, 0.09), rng.randf_range(0.09, 0.15))
		chunk.rotation.y = rng.randf() * TAU
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hole.add_child(chunk)


## O baú da sala mais funda, com uma luz dourada.
func _build_chest() -> void:
	chest_spot = layout.room_center(layout.treasure)
	var yaw := 0.0
	if royal:
		_place_throne()
		yaw = atan2(throne_forward.x, throne_forward.z)
	var chest := _model("chest", chest_spot, yaw, Vector3.ONE * 0.6, 1)
	for node in chest.find_children("*", "Node3D", true, false):
		if String(node.name) == "chest_lid":
			chest_lid = node
	_model("coin_stack_large", chest_spot + (Vector3(1.1, 0.0, 0.0) if royal else Vector3(1.0, 0.0, 0.5)).rotated(Vector3.UP, yaw), 0.6, Vector3.ONE * 0.5)
	add_light(chest_spot + Vector3(0.0, 1.6, 0.0), Color("ffd27a"), 1.3, 4.0)


## O trono, encostado na parede mais longe da entrada, com o baú atrás dele,
## quatro braseiros e os estandartes da sala.
func _place_throne() -> void:
	var center := layout.room_center(layout.treasure)
	var away := center - layout.room_center(layout.entrance)
	var out := Vector3(signf(away.x), 0.0, 0.0) if absf(away.x) >= absf(away.z) else Vector3(0.0, 0.0, signf(away.z))
	throne_forward = -out
	throne_spot = center + out * 2.5
	chest_spot = center + out * 4.25
	var yaw := atan2(throne_forward.x, throne_forward.z)
	KingDressing.throne(self, throne_spot, yaw)
	shelves.append({"center": throne_spot, "yaw": yaw, "size": Vector2(KingDressing.THRONE.x, KingDressing.THRONE.z)})
	var side := Vector3(out.z, 0.0, -out.x)
	for spot: Vector3 in [throne_spot + side * 1.7, throne_spot - side * 1.7, center - out * 3.9 + side * 2.6, center - out * 3.9 - side * 2.6]:
		KingDressing.brazier(self, spot)
		throne_lights.append(add_light(spot + Vector3(0.0, 1.6, 0.0), ROYAL_LIGHT, 0.9, 5.0))
	var half := SPECIAL_REACH
	for wall: Vector3 in [out, -out, side, -side]:
		var along := Vector3(wall.z, 0.0, -wall.x)
		for shift: float in [-2.0, 2.0]:
			KingDressing.banner(self, center + wall * (half - 0.08) + along * shift + Vector3(0.0, 4.2, 0.0), atan2(-wall.x, -wall.z), Vector2(1.15, 2.2), int(shift) + 2 + int(wall.x * 3.0 + wall.z))


## A segunda fase do rei: os braseiros da sala dele ardem mais forte.
func flare_throne() -> void:
	for light in throne_lights:
		for child in light.get_children():
			if child is LightFlicker:
				(child as LightFlicker).base_energy *= 1.9
				(child as LightFlicker).amount = 0.3


## As outras salas do Salão: um braseiro perto do meio e estandartes rasgados
## nas paredes de cima e de baixo (caem com elas quando se cava atrás).
func _build_royal_rooms() -> void:
	for index in range(layout.rooms.size()):
		if index == layout.treasure:
			continue
		var rect: Rect2i = layout.rooms[index]["rect"]
		if index != layout.entrance:
			var spot := layout.room_center(index) + Vector3(0.0, 0.0, -float(rect.size.y) * 0.5 * DungeonLayout.TILE + 0.7)
			KingDressing.brazier(self, spot)
			add_light(spot + Vector3(0.0, 1.5, 0.0), ROYAL_LIGHT, 0.7, 4.0)
		for row in [rect.position.y, rect.end.y - 1]:
			var step := Vector2i(0, -1 if row == rect.position.y else 1)
			for column in range(rect.position.x, rect.end.x):
				var tile := Vector2i(column, row)
				if column == rect.position.x + 1 or column == rect.end.x - 2 or _props.has(tile) or (column + row) % 2 != 0:
					continue
				var hook := DungeonLayout.tile_to_world(tile) + Vector3(0.0, 2.2, step.y * (DungeonLayout.TILE * 0.5 - 0.06))
				var banner := KingDressing.banner(self, hook, _wall_yaw(step), Vector2(0.9, 1.5), column)
				_cover(tile + step, banner, Rect2(Vector2(hook.x, hook.z) - Vector2(1.05, 0.45), Vector2(2.1, 0.9)))


## A Biblioteca: estantes cheias encostadas nas paredes (caem com elas quando
## se cava atrás), estantes caídas nas salas, livros espalhados e velas.
func _build_library() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 19 + 11
	var parent := Node3D.new()
	parent.name = "Library"
	add_child(parent)
	for index in range(layout.rooms.size()):
		var rect: Rect2i = layout.rooms[index]["rect"]
		_line_walls_with_books(parent, rect, rng)
		if layout.rooms[index]["kind"] == "entrance":
			continue
		_drop_bookcases(parent, index, rng)
		var center := layout.room_center(index)
		var reach := Vector2(rect.size) * DungeonLayout.TILE * 0.5 - Vector2.ONE * 0.8
		for i in range(rng.randi_range(5, 8)):
			var spot := center + Vector3(rng.randf_range(-reach.x, reach.x), 0.025, rng.randf_range(-reach.y, reach.y))
			LibraryDressing.piece(parent, LibraryDressing.book_mesh(rng.randi()), spot, Vector3(0.0, rng.randf() * TAU, 0.0))


## Uma estante em metade dos ladrilhos das paredes de cima e de baixo, menos
## onde fica uma tocha.
func _line_walls_with_books(parent: Node3D, rect: Rect2i, rng: RandomNumberGenerator) -> void:
	for row in [rect.position.y, rect.end.y - 1]:
		var step := Vector2i(0, -1 if row == rect.position.y else 1)
		for column in range(rect.position.x, rect.end.x):
			var tile := Vector2i(column, row)
			if column == rect.position.x + 1 or column == rect.end.x - 2 or _props.has(tile) or layout.is_floor(tile + step) or rng.randf() < 0.35:
				continue
			var spot := DungeonLayout.tile_to_world(tile) + Vector3(0.0, 0.0, step.y) * (DungeonLayout.TILE * 0.5 - 0.02)
			var bookcase := LibraryDressing.piece(parent, LibraryDressing.bookcase_mesh(rng.randi()), spot, Vector3(0.0, _wall_yaw(step), 0.0))
			_cover(tile + step, bookcase, Rect2(Vector2(spot.x, spot.z) - Vector2(1.05, 0.45), Vector2(2.1, 0.9)))
			if rng.randf() < 0.5:
				var candle := _model("candle_triple", spot + Vector3(rng.randf_range(-0.4, 0.4), LibraryDressing.CASE.y, -step.y * 0.2), 0.0, Vector3.ONE * 0.4)
				_cover(tile + step, candle, Rect2(Vector2(spot.x, spot.z) - Vector2(1.05, 0.45), Vector2(2.1, 0.9)))


## Uma ou duas estantes caídas por sala, nos cantos sem caixas, longe do meio
## (onde fica o baú), com uma vela e livros em volta.
func _drop_bookcases(parent: Node3D, index: int, rng: RandomNumberGenerator) -> void:
	var rect: Rect2i = layout.rooms[index]["rect"]
	var center := layout.room_center(index)
	var size := Vector2(rect.size) * DungeonLayout.TILE
	var wanted := 2 if mini(rect.size.x, rect.size.y) >= 5 else 1
	var first := rng.randi_range(0, 3)
	for i in range(4):
		if wanted <= 0:
			return
		# Primeiro um canto, depois o oposto, depois os outros dois.
		var corner: Vector2 = [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1)][(first + i) % 4]
		var spot := center + Vector3(corner.x * size.x, 0.0, corner.y * size.y) * 0.3
		var free := true
		for prop: Vector2i in _props:
			free = free and DungeonLayout.tile_to_world(prop).distance_to(spot) > 2.2
		if not free:
			continue
		wanted -= 1
		# Meio atravessada, com as prateleiras para o meio da sala.
		var yaw := atan2(-corner.x, -corner.y) + rng.randf_range(-0.35, 0.35)
		LibraryDressing.fallen_bookcase(parent, spot, yaw, rng.randi())
		shelves.append({"center": spot, "yaw": yaw})
		var outward := Vector3(corner.x, 0.0, corner.y).normalized()
		var candle_spot := spot + outward * 0.75
		_model("candle_triple", candle_spot, rng.randf() * TAU, Vector3.ONE * 0.5)
		add_light(candle_spot + Vector3(0.0, 0.7, 0.0), LIBRARY_LIGHT, 0.7, 3.2)
		for book in range(4):
			var fallen := spot - outward * rng.randf_range(0.5, 1.1) + Vector3(-outward.z, 0.0, outward.x) * rng.randf_range(-1.0, 1.0)
			LibraryDressing.piece(parent, LibraryDressing.book_mesh(rng.randi()), fallen + Vector3(0.0, 0.025, 0.0), Vector3(0.0, rng.randf() * TAU, 0.0))


## Se o ponto está numa estante caída ou no trono (com `margin` metros de folga).
func on_shelf(point: Vector3, margin := 0.0) -> bool:
	for shelf in shelves:
		var offset: Vector3 = (point - shelf["center"]).rotated(Vector3.UP, -float(shelf["yaw"]))
		var size: Vector2 = shelf.get("size", Vector2(LibraryDressing.CASE.y, LibraryDressing.CASE.z))
		if absf(offset.x) <= size.x * 0.5 + margin and absf(offset.z) <= size.y * 0.5 + margin:
			return true
	return false


## As poças das Catacumbas: duas ou três grandes em cada sala (menos na de
## entrada) e algumas nos corredores. Cada uma entra em `water`. As da
## Biblioteca são iguais, com livros boiando.
func _build_water() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 13 + 5
	var pools := Node3D.new()
	pools.name = "Water"
	add_child(pools)
	var books: FloatingBooks = null
	if library:
		books = FloatingBooks.new()
		books.name = "FloatingBooks"
		add_child(books)
	for index in range(layout.rooms.size()):
		var room := layout.rooms[index]
		if room["kind"] == "entrance":
			continue
		var rect: Rect2i = room["rect"]
		var inner := Rect2(Vector2(rect.position) * DungeonLayout.TILE + Vector2.ONE, Vector2(rect.size) * DungeonLayout.TILE - Vector2.ONE * 2.0)
		for i in range(rng.randi_range(2, 3)):
			var spot := Vector3(rng.randf_range(inner.position.x, inner.end.x), 0.0, rng.randf_range(inner.position.y, inner.end.y))
			var size := Vector2(rng.randf_range(2.0, 3.4), rng.randf_range(1.6, 2.6))
			add_pool(pools, spot, size, rng.randf() * TAU, i % 3)
			if books != null:
				for book in range(rng.randi_range(2, 3)):
					var drift := Vector3(rng.randf_range(-0.28, 0.28) * size.y, WATER_HEIGHT * 2.0, rng.randf_range(-0.28, 0.28) * size.y)
					if not on_shelf(spot + drift, 0.3):
						books.add_book(spot + drift, rng.randf() * TAU, rng.randi())
	for tile: Vector2i in layout.floor_tiles:
		if _is_corridor(tile) and rng.randf() < 0.2:
			add_pool(pools, DungeonLayout.tile_to_world(tile), Vector2(1.8, 1.4), rng.randf() * TAU, 1)


func add_pool(parent: Node3D, spot: Vector3, size: Vector2, yaw: float, variant: int) -> void:
	water.append({"center": spot, "size": size, "yaw": yaw})
	if library:
		LibraryDressing.pool(parent, spot + Vector3(0.0, WATER_HEIGHT * 2.0, 0.0), size, yaw)
		return
	# O ladrilho do chão tem 2,5 cm de altura: a água fica por cima dele.
	var pool := CaveDressing.puddle(parent, spot + Vector3(0.0, WATER_HEIGHT, 0.0), size, yaw, variant)
	var material := pool.material_override as StandardMaterial3D
	if material != null:
		material.albedo_color = Color(0.14, 0.42, 0.44, 0.92)
		material.emission_enabled = true
		material.emission = Color(0.06, 0.22, 0.24)


## As teias do Ninho: duas ou três no chão de cada sala (menos na de
## entrada), cada uma entra em `webs`; e uma pendurada em cada canto da sala.
func _build_webs() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 17 + 9
	var parent := Node3D.new()
	parent.name = "Webs"
	add_child(parent)
	for index in range(layout.rooms.size()):
		var room := layout.rooms[index]
		var rect: Rect2i = room["rect"]
		var low := Vector2(rect.position) * DungeonLayout.TILE
		var high := Vector2(rect.end) * DungeonLayout.TILE
		# Nos quatro cantos, uma teia atravessada no alto, de parede a parede.
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var at := Vector2(lerpf(low.x, high.x, corner.x), lerpf(low.y, high.y, corner.y))
			var inward := Vector2(1.0 - corner.x * 2.0, 1.0 - corner.y * 2.0)
			var reach := rng.randf_range(1.0, 1.5)
			# De frente para o meio da sala, a corda do canto: a teia vai de
			# uma parede à outra, com o centro no alto.
			var size := reach * 1.45
			var quad := _web_quad(parent, size, rng, Vector2(0.5, 0.0))
			quad.position = Vector3(at.x + inward.x * reach * 0.5, WALL_HEIGHT - size * 0.5 - 0.1, at.y + inward.y * reach * 0.5)
			quad.rotation.y = atan2(inward.x, inward.y)
		if room["kind"] == "entrance":
			continue
		var inner := Rect2(low + Vector2.ONE, high - low - Vector2.ONE * 2.0)
		for i in range(rng.randi_range(2, 3)):
			var center := Vector3(rng.randf_range(inner.position.x, inner.end.x), 0.0, rng.randf_range(inner.position.y, inner.end.y))
			var radius := rng.randf_range(0.9, 1.4)
			add_floor_web(parent, center, radius, rng)


## Uma teia no chão, que atrasa quem passa.
func add_floor_web(parent: Node3D, center: Vector3, radius: float, rng: RandomNumberGenerator) -> void:
	var web := _web_quad(parent, radius * 2.0, rng, Vector2(0.5, 0.5))
	web.position = center + Vector3(0.0, WEB_HEIGHT, 0.0)
	web.rotation = Vector3(-PI * 0.5, rng.randf() * TAU, 0.0)
	webs.append({"center": center, "radius": radius})


## Se um ponto de caverna tem rocha livre em volta e nada em cima (pedra, caixa,
## cogumelo): dá para um mob nascer ou uma coisa cair ali.
func cave_spot_free(spot: Vector3) -> bool:
	for side: Vector3 in [Vector3.ZERO, Vector3(0.6, 0.0, 0.0), Vector3(-0.6, 0.0, 0.0), Vector3(0.0, 0.0, 0.6), Vector3(0.0, 0.0, -0.6)]:
		if rock_mass.is_solid(spot + side + Vector3(0.0, 0.6, 0.0)):
			return false
	for block in cave_blocks:
		if block.distance_to(spot) < 0.9:
			return false
	return true


## Um objeto do KayKit com colisão (as caixas dos acampamentos).
func add_prop(piece: String, spot: Vector3, yaw: float) -> void:
	_model(piece, spot, yaw, Vector3.ONE * 0.5, 1)
	cave_blocks.append(spot)


func _web_quad(parent: Node3D, size: float, rng: RandomNumberGenerator, web_center: Vector2) -> MeshInstance3D:
	var material := ShaderMaterial.new()
	material.shader = WEB_SHADER
	material.set_shader_parameter("center", web_center)
	material.set_shader_parameter("twist", rng.randf() * TAU)
	material.set_shader_parameter("spokes", float(rng.randi_range(10, 14)))
	material.set_shader_parameter("rings", float(rng.randi_range(6, 9)))
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size
	var quad := MeshInstance3D.new()
	quad.mesh = mesh
	quad.material_override = material
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(quad)
	return quad


## Se o ponto está numa teia do chão do Ninho (conta um pouco menos que o
## desenho, que some na borda).
func in_web(point: Vector3) -> bool:
	for web in webs:
		var offset: Vector3 = point - web["center"]
		if Vector2(offset.x, offset.z).length() <= float(web["radius"]) * 0.8:
			return true
	return false


## Se o ponto está numa poça das Catacumbas. A mancha da poça não enche o
## retângulo; conta a elipse dentro dele, um pouco menor.
func in_water(point: Vector3) -> bool:
	for pool in water:
		var offset: Vector3 = point - pool["center"]
		var local := Vector2(offset.x, offset.z).rotated(float(pool["yaw"]))
		var half: Vector2 = pool["size"] * 0.5 * 0.8
		if pow(local.x / half.x, 2.0) + pow(local.y / half.y, 2.0) <= 1.0:
			return true
	return false


func _torch(position: Vector3, yaw: float) -> void:
	_model("torch_mounted", position, yaw, Vector3.ONE * 0.6)
	var forward := Vector3(sin(yaw), 0.0, cos(yaw))
	# Nas Catacumbas as tochas queimam com uma chama fria.
	add_light(position + forward * 0.6 + Vector3(0.0, 0.5, 0.0), TORCH_COLOR.lerp(WATER_LIGHT, 0.6) if flooded else TORCH_COLOR, 1.5, 6.0)
	CaveDressing.embers(self, position + forward * 0.32 + Vector3(0.0, 0.42, 0.0))


func add_light(position: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = position
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	# Além da névoa (28 m) ninguém a vê: com o andar grande, isso poupa muito.
	light.distance_fade_enabled = true
	light.distance_fade_begin = 26.0
	light.distance_fade_length = 6.0
	add_child(light)
	LightFlicker.add(light, 0.14)
	return light


func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = position
	piece.material_override = material
	parent.add_child(piece)


## Um modelo do KayKit; com `layer`, ganha uma caixa de colisão do tamanho
## do que mostra.
func _model(piece: String, position: Vector3, yaw: float, model_scale: Vector3, layer := 0) -> Node3D:
	var model := DungeonTavern._load(piece)
	model.position = position
	model.rotation.y = yaw
	model.scale = model_scale
	add_child(model)
	if layer != 0:
		var bounds := DungeonTavern.mesh_bounds(model)
		var body := StaticBody3D.new()
		body.collision_layer = layer
		body.position = position
		body.rotation.y = yaw
		add_child(body)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = bounds.size
		shape.shape = box
		shape.position = bounds.get_center()
		body.add_child(shape)
	return model


## Detalhes postos à mão, sem colisão: ossos, poças e manchas de umidade no
## chão, musgo e correntes nas paredes, cogumelos que brilham nos cantos das
## salas. Tudo pequeno, para não atrapalhar a luta nem o caminho.
func _build_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 7 + 3
	var details := Node3D.new()
	details.name = "Details"
	add_child(details)
	var half := DungeonLayout.TILE * 0.5
	for index in range(layout.rooms.size()):
		var room := layout.rooms[index]
		var rect: Rect2i = room["rect"]
		var inner := Rect2(Vector2(rect.position) * DungeonLayout.TILE + Vector2.ONE * 0.6, Vector2(rect.size) * DungeonLayout.TILE - Vector2.ONE * 1.2)
		var random_spot := func() -> Vector3:
			return Vector3(rng.randf_range(inner.position.x, inner.end.x), 0.0, rng.randf_range(inner.position.y, inner.end.y))
		# Umidade escura e um pouco de musgo no chão.
		for i in range(4):
			var moss := rng.randf() < 0.35
			CaveDressing.stain(details, random_spot.call(), Vector2.ONE * rng.randf_range(0.8, 2.2),
					Color(0.12, 0.22, 0.1, 0.5) if moss else Color(0.03, 0.04, 0.05, 0.45), Vector3.UP, i % 3, rng.randf() * TAU)
		if room["kind"] != "entrance":
			for i in range(rng.randi_range(1, 2)):
				CaveDressing.bones(details, random_spot.call(), rng.randf() * TAU, rng)
		if rng.randf() < 0.7:
			CaveDressing.puddle(details, random_spot.call(), Vector2(rng.randf_range(0.7, 1.4), rng.randf_range(0.5, 1.0)), rng.randf() * TAU, index % 3)
		# Musgo subindo do pé das paredes de cima e de baixo.
		for row in [rect.position.y, rect.end.y - 1]:
			var outward := -1 if row == rect.position.y else 1
			for column in range(rect.position.x, rect.end.x):
				var tile := Vector2i(column, row)
				if layout.is_floor(tile + Vector2i(0, outward)) or rng.randf() > 0.35:
					continue
				var wall := DungeonLayout.tile_to_world(tile) + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.2, 0.7), outward * (half - 0.02))
				CaveDressing.stain(details, wall, Vector2(rng.randf_range(0.8, 1.6), rng.randf_range(0.6, 1.2)),
						Color(0.16, 0.3, 0.13, 0.6), Vector3(0.0, 0.0, -outward), column % 3)
		# Uma corrente numa parede lateral sem passagem.
		var chain_tile := Vector2i(rect.position.x, rect.position.y + rect.size.y / 2)
		if not layout.is_floor(chain_tile + Vector2i(-1, 0)):
			var top := DungeonLayout.tile_to_world(chain_tile) + Vector3(-(half - 0.03), 2.05, rng.randf_range(-0.4, 0.4))
			CaveDressing.chain(details, top, rng.randi_range(6, 10), Vector3.RIGHT)
		# Cogumelos que brilham nos cantos (só onde não há caixa nem passagem).
		var corners := [
			Vector2i(rect.position.x, rect.position.y), Vector2i(rect.end.x - 1, rect.position.y),
			Vector2i(rect.position.x, rect.end.y - 1), Vector2i(rect.end.x - 1, rect.end.y - 1),
		]
		var lit := 0
		for corner: Vector2i in corners:
			if lit >= 2 or _touches_corridor(corner) or rng.randf() < 0.45:
				continue
			var toward := (Vector3(layout.room_center(index)) - DungeonLayout.tile_to_world(corner)).normalized()
			var spot := DungeonLayout.tile_to_world(corner) - Vector3(signf(toward.x), 0.0, signf(toward.z)) * (half - 0.25)
			CaveDressing.glow_mushrooms(details, spot, rng, lit == 0)
			lit += 1
	# Nos corredores, de vez em quando, um osso ou uma poça.
	for tile: Vector2i in layout.floor_tiles:
		if not _is_corridor(tile):
			continue
		var roll := rng.randf()
		var spot := DungeonLayout.tile_to_world(tile) + Vector3(rng.randf_range(-0.6, 0.6), 0.0, rng.randf_range(-0.6, 0.6))
		if roll < 0.06:
			CaveDressing.bones(details, spot, rng.randf() * TAU, rng)
		elif roll < 0.1:
			CaveDressing.puddle(details, spot, Vector2(rng.randf_range(0.6, 1.0), rng.randf_range(0.4, 0.8)), rng.randf() * TAU)
		elif roll < 0.25:
			CaveDressing.stain(details, spot, Vector2.ONE * rng.randf_range(0.8, 1.6), Color(0.03, 0.04, 0.05, 0.45), Vector3.UP, tile.x % 3, rng.randf() * TAU)


## Os bolsões escondidos na rocha: o chão de pedra solta, um baú
## pequeno no meio, cogumelos que brilham e uma luz fraca, para o explorador
## ver que achou alguma coisa assim que a rocha cai.
func _build_pockets() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed_value * 17 + 9
	for index in range(layout.pockets.size()):
		var center := layout.pocket_center(index)
		_add_cache(center + Vector3(0.0, 0.0, -0.4), rng.randf_range(-0.4, 0.4), 0.42, false)
		add_light(center + Vector3(0.0, 1.8, 0.0), WATER_LIGHT if flooded else Color("9fb0ff"), 0.8, 4.5)
		var corner := center + Vector3(rng.randf_range(-1.6, 1.6), 0.0, 1.6)
		CaveDressing.glow_mushrooms(self, corner, rng, false)
		CaveDressing.bones(self, center + Vector3(1.3, 0.0, 0.6), rng.randf() * TAU, rng)
	# A câmara selada: um baú maior, com luz dourada.
	var vault_spot := layout.vault_center()
	_add_cache(vault_spot, 0.0, 0.55, true)
	add_light(vault_spot + Vector3(0.0, 1.8, 0.0), Color("ffd27a"), 1.2, 5.0)
	for side in [-1.0, 1.0]:
		_model("coin_stack_large", vault_spot + Vector3(side * 1.3, 0.0, -0.9), side, Vector3.ONE * 0.5)


## Um baú que não é o do fundo.
func _add_cache(spot: Vector3, yaw: float, size: float, is_vault: bool) -> void:
	var chest := _model("chest", spot, yaw, Vector3.ONE * size, 1)
	var lid: Node3D = null
	for node in chest.find_children("*", "Node3D", true, false):
		if String(node.name) == "chest_lid":
			lid = node
	caches.append({"spot": spot, "lid": lid, "opened": false, "vault": is_vault})
