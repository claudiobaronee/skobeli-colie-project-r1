class_name Village
extends Node3D
## O vilarejo em volta da taverna, no fim da tarde: chão de grama com
## caminhos de terra, casas de enxaimel com janelas acesas, a praça com o
## poço e uma barraca de feira na frente da taverna, uma horta cercada, um
## celeiro com feno e postes de lampião. O limite do mapa é a floresta, que
## fecha o vilarejo por todos os lados e some na névoa; a boca de caverna da
## masmorra (montada pela DungeonTavern, em frente à porta) fica num morro de
## rocha na borda oeste.
##
## Tudo é feito no código, com malhas simples (caixas, prismas, cilindros e
## esferas de poucas faces), no estilo dos modelos KayKit. As árvores da
## floresta são MultiMesh, uma por parte, para custar pouco.

## Até onde o garçom anda, a partir das paredes da taverna. A oeste o limite
## é a linha da caverna (DungeonTavern.HALL_MARGIN).
const EAST_MARGIN := 22.0
const NORTH_MARGIN := 20.0
const SOUTH_MARGIN := 20.0
## Quanto a floresta avança além do limite.
const FOREST_DEPTH := 30.0
const FOREST_STEP := 2.4

const GRASS_DARK := Color("3d5a2c")
const GRASS_LIGHT := Color("5f7d3a")
const DIRT := Color("6e5536")
const COBBLE := Color("6f6a64")
const PLASTER: Array[Color] = [Color("d8ccb0"), Color("cdbf9e"), Color("e0d6c0")]
const TIMBER := Color("3f2a1c")
const ROOF: Array[Color] = [Color("7a3a2a"), Color("5b4a44"), Color("8a5a32")]
const STONE := Color("7d776f")
const WINDOW_LIGHT := Color("ffc070")
const LAMP_COLOR := Color("ffb45e")
const PINE_GREENS: Array[Color] = [Color("2c5236"), Color("244a33"), Color("35603c")]
const LEAF_GREENS: Array[Color] = [Color("4a7a3a"), Color("557f3c"), Color("3f6e35")]
const TRUNK := Color("4a3424")

var room_width: float
var room_size: float
var entrance_z: float
var cave: Vector3

var _rng := RandomNumberGenerator.new()
var _materials := {}


func _init(p_room_width: float, p_room_size: float, p_entrance_z: float) -> void:
	name = "Village"
	room_width = p_room_width
	room_size = p_room_size
	entrance_z = p_entrance_z
	cave = DungeonTavern.cave_center(p_entrance_z)


## A área onde o garçom anda lá fora (x, z), em volta da taverna.
static func bounds(p_room_width: float, p_room_size: float) -> Rect2:
	var west := DungeonTavern.HALL_MARGIN
	return Rect2(Vector2(-west, -NORTH_MARGIN), Vector2(p_room_width + west + EAST_MARGIN, p_room_size + NORTH_MARGIN + SOUTH_MARGIN))


func _ready() -> void:
	_rng.seed = 4021
	_build_ground()
	_build_paths()
	_build_cave_hill()
	_build_houses()
	_build_square()
	_build_farm()
	_build_lamps()
	_build_props()
	_build_forest()


# --- Chão e caminhos -------------------------------------------------------------

## A grama, com um buraco em cima do túnel da caverna (os degraus descem
## abaixo do chão).
func _build_ground() -> void:
	var outer := bounds(room_width, room_size).grow(FOREST_DEPTH + 12.0)
	var hole := Rect2(Vector2(cave.x - 5.6, cave.z - 1.25), Vector2(5.1, 2.5))
	var pieces: Array[Rect2] = [
		Rect2(outer.position, Vector2(hole.position.x - outer.position.x, outer.size.y)),
		Rect2(Vector2(hole.end.x, outer.position.y), Vector2(outer.end.x - hole.end.x, outer.size.y)),
		Rect2(Vector2(hole.position.x, outer.position.y), Vector2(hole.size.x, hole.position.y - outer.position.y)),
		Rect2(Vector2(hole.position.x, hole.end.y), Vector2(hole.size.x, outer.end.y - hole.end.y)),
	]
	var grass := _ground_material("grass", GRASS_DARK, GRASS_LIGHT, 0.06)
	for piece in pieces:
		var plane := PlaneMesh.new()
		plane.size = piece.size
		var ground := _mesh(self, plane, Vector3(piece.get_center().x, -0.01, piece.get_center().y), grass, false)
		ground.name = "Grass"


## Material de chão com manchas de ruído em coordenadas do mundo.
func _ground_material(key: String, dark: Color, light: Color, scale: float) -> StandardMaterial3D:
	if _materials.has(key):
		return _materials[key]
	var noise := FastNoiseLite.new()
	noise.seed = key.hash()
	noise.frequency = 0.03
	noise.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.set_color(0, dark)
	ramp.set_color(1, light)
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * scale
	material.roughness = 1.0
	material.metallic_specular = 0.15
	_materials[key] = material
	return material


## Os caminhos de terra: da porta à caverna, em volta da taverna e até as
## casas. Cada trecho é uma faixa com as pontas redondas.
func _build_paths() -> void:
	var w := room_width
	var d := room_size
	var ring := [Vector2(-4.0, -7.0), Vector2(w + 7.0, -7.0), Vector2(w + 7.0, d + 7.0), Vector2(-4.0, d + 7.0)]
	var segments := [
		[Vector2(-0.4, entrance_z), Vector2(cave.x + 1.2, cave.z), 2.6],
		[Vector2(-0.4, entrance_z), Vector2(-4.0, entrance_z), 2.4],
		[Vector2(w * 0.5, -7.0), Vector2(w * 0.5, -10.0), 2.2],
		[Vector2(-2.9, -7.0), Vector2(-2.9, -13.0), 1.6],
		[Vector2(w + 2.2, -7.0), Vector2(w + 2.2, -13.2), 1.6],
		[Vector2(w + 7.0, 3.0), Vector2(w + 11.0, 3.0), 1.6],
		[Vector2(w + 7.0, 13.0), Vector2(w + 11.0, 13.0), 1.6],
		[Vector2(1.4, d + 7.0), Vector2(1.4, d + 12.0), 1.6],
		[Vector2(8.8, d + 7.0), Vector2(8.8, d + 12.0), 1.6],
		[Vector2(w + 7.0, d + 7.0), Vector2(w + 10.0, d + 10.0), 2.0],
	]
	for i in range(ring.size()):
		segments.append([ring[i], ring[(i + 1) % ring.size()], 2.4])
	var dirt := _ground_material("dirt", DIRT.darkened(0.15), DIRT.lightened(0.1), 0.12)
	for segment in segments:
		_path(segment[0], segment[1], segment[2], dirt)
	# A praça de pedra na frente da taverna.
	var square := CylinderMesh.new()
	square.top_radius = 5.0
	square.bottom_radius = 5.0
	square.height = 0.02
	square.radial_segments = 24
	_mesh(self, square, Vector3(w * 0.5, 0.0, -10.5), _ground_material("cobble", COBBLE.darkened(0.2), COBBLE.lightened(0.1), 0.35), false)


func _path(from: Vector2, to: Vector2, width: float, material: Material) -> void:
	var length := from.distance_to(to)
	var center := (from + to) * 0.5
	if length > 0.01:
		var strip := PlaneMesh.new()
		strip.size = Vector2(width, length)
		var piece := _mesh(self, strip, Vector3(center.x, 0.004, center.y), material, false)
		piece.rotation.y = atan2(to.x - from.x, to.y - from.y)
	for end in [from, to]:
		var cap := CylinderMesh.new()
		cap.top_radius = width * 0.5
		cap.bottom_radius = width * 0.5
		cap.height = 0.01
		cap.radial_segments = 16
		_mesh(self, cap, Vector3(end.x, 0.0, end.y), material, false)


# --- O morro da caverna -----------------------------------------------------------

## O morro de rocha da borda oeste, com a boca de caverna cavada na frente:
## montes de rocha calombudos (mais verdes no alto), que não entram no túnel,
## pedras grandes nos pés e arbustos em volta.
func _build_cave_hill() -> void:
	var hill := Node3D.new()
	hill.name = "CaveHill"
	add_child(hill)
	var material := CaveDressing.rock_material()
	material.vertex_color_is_srgb = true
	# [centro (x, z), raios (x, z), altura, semente]. O da frente começa logo
	# atrás da boca; os de trás são mais altos, para o morro subir.
	var mounds := [
		[Vector2(cave.x - 7.8, cave.z), Vector2(7.4, 8.5), 6.5, 1],
		[Vector2(cave.x - 15.0, cave.z + 3.0), Vector2(8.5, 11.0), 9.0, 2],
		[Vector2(cave.x - 14.0, cave.z - 8.0), Vector2(7.0, 7.0), 6.0, 3],
		[Vector2(cave.x - 4.6, cave.z + 6.6), Vector2(4.5, 3.6), 3.4, 4],
		[Vector2(cave.x - 4.8, cave.z - 6.8), Vector2(4.6, 3.8), 3.0, 5],
	]
	for mound in mounds:
		var piece := MeshInstance3D.new()
		piece.name = "Mound"
		piece.mesh = _mound(mound[0], mound[1], mound[2], mound[3])
		piece.material_override = material
		hill.add_child(piece)
	# Pedras grandes dos dois lados da boca.
	for spot in [Vector3(0.6, 0.0, 3.2), Vector3(0.3, 0.0, -3.3), Vector3(0.9, 0.0, 5.0), Vector3(0.6, 0.0, -5.4)]:
		var stone := DungeonTavern._load("rubble_large" if absf(spot.z) < 4.0 else "rubble_half")
		stone.position = cave + spot
		stone.rotation.y = _rng.randf() * TAU
		stone.scale = Vector3.ONE * _rng.randf_range(0.45, 0.6)
		hill.add_child(stone)
		DungeonTavern.rock_collider(hill, stone)
	# Arbustos nos pés do morro.
	var bush := _leaf_material()
	for i in range(14):
		var side := -1.0 if i % 2 == 0 else 1.0
		var spot := Vector3(_rng.randf_range(-21.0, -11.0), 0.0, cave.z + side * _rng.randf_range(10.5, 12.0))
		if i >= 10:
			spot = Vector3(_rng.randf_range(-10.6, -9.9), 0.0, cave.z + side * _rng.randf_range(6.5, 9.5))
		var lump := SphereMesh.new()
		var radius := _rng.randf_range(0.5, 1.0)
		lump.radius = radius
		lump.height = radius * 1.4
		lump.radial_segments = 8
		lump.rings = 4
		_mesh(hill, lump, spot + Vector3(0.0, radius * 0.4, 0.0), bush, true)


## Um monte de rocha: uma grade em anéis em volta de `center`, com a altura
## caindo do meio para a borda e calombos de ruído, colorida pelos vértices
## (rocha nos lados, musgo e grama no alto). Os triângulos na frente da boca
## de caverna, abaixo do alto dela, ficam de fora, para não tapar o túnel.
func _mound(center: Vector2, radii: Vector2, height: float, seed_value: int) -> ArrayMesh:
	var shape := CaveDressing.noise(seed_value * 31, 0.18)
	var shade := CaveDressing.noise(seed_value * 31 + 5, 0.5)
	var rings := 16
	var segments := 40
	var point := func(ring: int, segment: int) -> Vector3:
		var r := float(ring) / float(rings)
		var angle := TAU * float(segment % segments) / float(segments)
		var x := center.x + cos(angle) * r * radii.x
		var z := center.y + sin(angle) * r * radii.y
		var y := height * pow(1.0 - r * r, 0.6) + shape.get_noise_2d(x, z) * 1.1 * (1.0 - r * r * 0.6) - 0.25
		return Vector3(x, y, z)
	var color := func(p: Vector3) -> Color:
		var tone := clampf(shade.get_noise_2d(p.x * 2.0, p.z * 2.0) * 0.5 + 0.5, 0.0, 1.0)
		var rock := Color("4a423c").lerp(Color("8d8274"), tone)
		var green := clampf((p.y / height - 0.45) * 2.5, 0.0, 1.0)
		return rock.lerp(Color("4f6a34").lerp(Color("6c7c45"), tone), green * 0.85)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in range(rings):
		for segment in range(segments):
			var a: Vector3 = point.call(ring, segment)
			var b: Vector3 = point.call(ring, segment + 1)
			var c: Vector3 = point.call(ring + 1, segment + 1)
			var d: Vector3 = point.call(ring + 1, segment)
			for triangle in [[a, c, b], [a, d, c]]:
				var middle: Vector3 = (triangle[0] + triangle[1] + triangle[2]) / 3.0
				if absf(middle.z - cave.z) < 1.6 and middle.x > cave.x - 1.6 and middle.y < 3.6:
					continue
				for p: Vector3 in triangle:
					surface.set_color(color.call(p))
					surface.add_vertex(p)
	surface.generate_normals()
	return surface.commit()


# --- Casas -------------------------------------------------------------------------

func _build_houses() -> void:
	var w := room_width
	var d := room_size
	# [centro (x, z), tamanho (largura, fundo), giro, estilo]. A frente da casa
	# (com a porta) olha para o caminho.
	var houses := [
		[Vector2(-1.5, -15.5), Vector2(6.5, 5.0), 0.0, 0],
		[Vector2(w + 1.0, -16.0), Vector2(6.0, 5.5), 0.0, 1],
		[Vector2(w + 14.0, 3.0), Vector2(6.0, 5.0), -PI * 0.5, 1],
		[Vector2(w + 14.0, 13.0), Vector2(6.5, 5.5), -PI * 0.5, 0],
		[Vector2(0.0, d + 14.5), Vector2(6.5, 5.0), PI, 2],
		[Vector2(10.0, d + 14.5), Vector2(6.0, 5.0), PI, 1],
	]
	for house in houses:
		_house(Vector3(house[0].x, 0.0, house[0].y), house[1], house[2], house[3])
	_barn(Vector3(w + 14.0, 0.0, d + 13.0), -PI * 0.75)


## Uma casa de enxaimel: base de pedra, paredes de reboco com vigas escuras,
## telhado de duas águas, chaminé, porta, janelas acesas e um lampião na
## porta. A frente (+z do nó) tem a porta.
func _house(center: Vector3, size: Vector2, yaw: float, style: int) -> void:
	var house := Node3D.new()
	house.name = "House"
	house.position = center
	house.rotation.y = yaw
	add_child(house)
	var w := size.x
	var d := size.y
	var wall_height := 2.7 if style != 1 else 3.4
	var plaster := _plain("plaster_%d" % style, PLASTER[style % PLASTER.size()], 0.95)
	var timber := _plain("timber", TIMBER, 0.85)
	var stone := _plain("stone", STONE, 0.95)
	_box(house, Vector3(w + 0.14, 0.55, d + 0.14), Vector3(0.0, 0.275, 0.0), stone)
	_box(house, Vector3(w, wall_height, d), Vector3(0.0, wall_height * 0.5, 0.0), plaster)
	# Vigas: cantos, a de cima e a do meio, em volta da casa toda.
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_box(house, Vector3(0.2, wall_height, 0.2), Vector3(corner.x * w * 0.5, wall_height * 0.5, corner.y * d * 0.5), timber)
	for y in [wall_height - 0.09, 1.35]:
		for side in [-1.0, 1.0]:
			_box(house, Vector3(w + 0.04, 0.16, 0.08), Vector3(0.0, y, side * (d * 0.5 + 0.03)), timber)
			_box(house, Vector3(0.08, 0.16, d + 0.04), Vector3(side * (w * 0.5 + 0.03), y, 0.0), timber)
	# Mãos-francesas em diagonal entre as vigas, nas laterais.
	for side in [-1.0, 1.0]:
		var brace := _box(house, Vector3(0.07, 1.6, 0.12), Vector3(side * (w * 0.5 + 0.04), (1.35 + wall_height) * 0.5, -d * 0.2), timber)
		brace.rotation.x = side * 0.7
	# A porta e o degrau.
	var door_x := -w * 0.22 if style % 2 == 0 else w * 0.2
	_box(house, Vector3(1.0, 1.85, 0.1), Vector3(door_x, 0.925, d * 0.5 + 0.05), _plain("door", Color("5a3a22"), 0.8))
	_box(house, Vector3(1.3, 0.12, 0.5), Vector3(door_x, 0.06, d * 0.5 + 0.3), stone)
	# Janelas: na frente (longe da porta) e uma em cada lado.
	var lit := _window_material()
	var spots := [
		[Vector3(-door_x * 0.9 + signf(-door_x) * 0.4, 1.55, d * 0.5 + 0.04), 0.0],
		[Vector3(w * 0.5 + 0.04, 1.55, d * 0.1), PI * 0.5],
		[Vector3(-w * 0.5 - 0.04, 1.55, -d * 0.1), PI * 0.5],
	]
	if style == 1:
		spots.append([Vector3(door_x, 2.75, d * 0.5 + 0.04), 0.0])
		spots.append([Vector3(-door_x, 2.75, d * 0.5 + 0.04), 0.0])
	for spot in spots:
		var frame := _box(house, Vector3(0.86, 0.8, 0.06), spot[0], timber)
		frame.rotation.y = spot[1]
		var glass := _box(house, Vector3(0.66, 0.62, 0.08), spot[0], lit)
		glass.rotation.y = spot[1]
	# Telhado e chaminé.
	var rise := d * 0.42
	gabled_roof(house, Vector3(0.0, wall_height, 0.0), w, d, rise, 0.5, _plain("roof_%d" % style, ROOF[style % ROOF.size()], 0.9), plaster, timber)
	_box(house, Vector3(0.55, rise + 1.0, 0.55), Vector3(w * 0.28, wall_height + rise * 0.5 + 0.5, -d * 0.18), stone)
	# O lampião da porta (luz só nas casas da frente, para poupar luzes).
	_lantern(house, Vector3(door_x + 0.85, 2.05, d * 0.5 + 0.22), style != 2)
	_collider(house, Vector3(w + 0.2, wall_height + 0.6, d + 0.2), Vector3(0.0, (wall_height + 0.6) * 0.5, 0.0))


## O celeiro: madeira vermelha escura, porta grande e telhado alto.
func _barn(center: Vector3, yaw: float) -> void:
	var barn := Node3D.new()
	barn.name = "Barn"
	barn.position = center
	barn.rotation.y = yaw
	add_child(barn)
	var w := 7.0
	var d := 6.0
	var wall_height := 3.2
	var boards := _plain("barn", Color("6a2e22"), 0.9)
	var trim := _plain("barn_trim", Color("d8ccb0"), 0.9)
	_box(barn, Vector3(w, wall_height, d), Vector3(0.0, wall_height * 0.5, 0.0), boards)
	# Tábuas na vertical, em relevo.
	var x := -w * 0.5 + 0.35
	while x < w * 0.5:
		_box(barn, Vector3(0.06, wall_height, 0.05), Vector3(x, wall_height * 0.5, d * 0.5 + 0.03), _plain("barn_dark", Color("57251c"), 0.9))
		x += 0.7
	_box(barn, Vector3(2.4, 2.5, 0.1), Vector3(0.0, 1.25, d * 0.5 + 0.06), _plain("door", Color("5a3a22"), 0.8))
	for diagonal in [0.8, -0.8]:
		var cross := _box(barn, Vector3(0.12, 3.2, 0.06), Vector3(0.0, 1.25, d * 0.5 + 0.12), trim)
		cross.rotation.z = diagonal
	gabled_roof(barn, Vector3(0.0, wall_height, 0.0), w, d, d * 0.55, 0.5, _plain("roof_1", ROOF[1], 0.9), boards, _plain("timber", TIMBER, 0.85))
	_collider(barn, Vector3(w + 0.2, wall_height + 0.5, d + 0.2), Vector3(0.0, (wall_height + 0.5) * 0.5, 0.0))
	# Fardos de feno na frente.
	var hay := _plain("hay", Color("c9a64a"), 1.0)
	for spot in [Vector3(-3.0, 0.0, d * 0.5 + 1.4), Vector3(-2.2, 0.0, d * 0.5 + 2.4), Vector3(3.2, 0.0, d * 0.5 + 1.2)]:
		var bale := CylinderMesh.new()
		bale.top_radius = 0.55
		bale.bottom_radius = 0.55
		bale.height = 0.9
		bale.radial_segments = 12
		var piece := _mesh(barn, bale, spot + Vector3(0.0, 0.55, 0.0), hay, true)
		piece.rotation.z = PI * 0.5
		piece.rotation.y = _rng.randf() * TAU
		_collider(barn, Vector3(1.0, 1.1, 1.0), spot + Vector3(0.0, 0.55, 0.0))


## Um telhado de duas águas com a cumeeira no eixo x de `parent`: o oitão
## (o triângulo, cheio, do material `gable`) e as duas águas com beiral.
## `base` é o meio do alto das paredes; `length` vai em x e `span` em z.
static func gabled_roof(parent: Node3D, base: Vector3, length: float, span: float, rise: float, overhang: float, roof: Material, gable: Material, ridge: Material) -> void:
	var prism := PrismMesh.new()
	prism.size = Vector3(span, rise, length)
	var attic := MeshInstance3D.new()
	attic.name = "Gable"
	attic.mesh = prism
	attic.material_override = gable
	attic.position = base + Vector3(0.0, rise * 0.5, 0.0)
	attic.rotation.y = PI * 0.5
	parent.add_child(attic)
	var half := span * 0.5
	var angle := atan2(rise, half)
	var slope := (half + overhang) / cos(angle)
	var thickness := 0.2
	for side in [-1.0, 1.0]:
		var slab := BoxMesh.new()
		slab.size = Vector3(length + overhang * 2.0, thickness, slope)
		var piece := MeshInstance3D.new()
		piece.name = "RoofSide"
		piece.mesh = slab
		piece.material_override = roof
		var down := Vector3(0.0, -sin(angle), side * cos(angle))
		var normal := Vector3(0.0, cos(angle), side * sin(angle))
		piece.position = base + Vector3(0.0, rise, 0.0) + down * slope * 0.5 + normal * thickness * 0.5
		piece.rotation.x = side * angle
		parent.add_child(piece)
	var beam := BoxMesh.new()
	beam.size = Vector3(length + overhang * 2.0 + 0.1, 0.18, 0.22)
	var top := MeshInstance3D.new()
	top.name = "Ridge"
	top.mesh = beam
	top.material_override = ridge
	top.position = base + Vector3(0.0, rise + thickness / cos(angle), 0.0)
	parent.add_child(top)


# --- Praça, horta e enfeites ---------------------------------------------------------

## O poço no meio da praça, bancos em volta e a barraca de feira.
func _build_square() -> void:
	var center := Vector3(room_width * 0.5, 0.0, -10.5)
	var stone := _plain("stone", STONE, 0.95)
	var timber := _plain("timber", TIMBER, 0.85)
	var well := Node3D.new()
	well.name = "Well"
	well.position = center
	add_child(well)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.95
	ring.bottom_radius = 1.0
	ring.height = 0.85
	ring.radial_segments = 14
	_mesh(well, ring, Vector3(0.0, 0.425, 0.0), stone, true)
	var water := CylinderMesh.new()
	water.top_radius = 0.75
	water.bottom_radius = 0.75
	water.height = 0.02
	_mesh(well, water, Vector3(0.0, 0.8, 0.0), _plain("well_water", Color("1d2a33"), 0.1), false)
	for side in [-1.0, 1.0]:
		_box(well, Vector3(0.14, 2.0, 0.14), Vector3(side * 0.85, 1.0, 0.0), timber)
	_box(well, Vector3(1.9, 0.1, 0.1), Vector3(0.0, 1.55, 0.0), timber)
	gabled_roof(well, Vector3(0.0, 2.0, 0.0), 2.0, 1.3, 0.6, 0.25, _plain("roof_0", ROOF[0], 0.9), timber, timber)
	_collider(well, Vector3(2.0, 1.2, 2.0), Vector3(0.0, 0.6, 0.0))
	# Bancos virados para o poço.
	for angle in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		var spot := center + Vector3(cos(angle), 0.0, sin(angle)) * 3.4
		_bench(spot, atan2(center.x - spot.x, center.z - spot.z))
	_stall(Vector3(room_width * 0.5 + 5.5, 0.0, -10.5), -PI * 0.5)


func _bench(spot: Vector3, yaw: float) -> void:
	var bench := Node3D.new()
	bench.position = spot
	bench.rotation.y = yaw
	add_child(bench)
	var wood := _plain("bench", Color("6b4428"), 0.9)
	_box(bench, Vector3(1.6, 0.08, 0.42), Vector3(0.0, 0.45, 0.0), wood)
	for side in [-0.65, 0.65]:
		_box(bench, Vector3(0.1, 0.45, 0.38), Vector3(side, 0.225, 0.0), wood)
	_collider(bench, Vector3(1.6, 0.5, 0.45), Vector3(0.0, 0.25, 0.0))


## Uma barraca de feira: balcão, quatro postes e um toldo listrado, com
## caixas e barris do KayKit.
func _stall(spot: Vector3, yaw: float) -> void:
	var stall := Node3D.new()
	stall.name = "MarketStall"
	stall.position = spot
	stall.rotation.y = yaw
	add_child(stall)
	var wood := _plain("bench", Color("6b4428"), 0.9)
	_box(stall, Vector3(2.6, 0.9, 0.9), Vector3(0.0, 0.45, 0.4), wood)
	for corner in [Vector2(-1.3, -0.1), Vector2(1.3, -0.1), Vector2(-1.3, 0.85), Vector2(1.3, 0.85)]:
		var height := 2.4 if corner.y < 0.0 else 2.0
		_box(stall, Vector3(0.1, height, 0.1), Vector3(corner.x, height * 0.5, corner.y), wood)
	var stripes := [_plain("cloth_red", Color("a8382c"), 1.0), _plain("cloth_cream", Color("e6d8b8"), 1.0)]
	for i in range(6):
		var cloth := _box(stall, Vector3(0.47, 0.04, 1.3), Vector3(-1.2 + i * 0.48, 2.22, 0.38), stripes[i % 2])
		cloth.rotation.x = -0.32
	# Frutas e legumes em cima do balcão.
	var colors := [Color("c9452f"), Color("d9a83a"), Color("6b9a3a")]
	for i in range(9):
		var fruit := SphereMesh.new()
		fruit.radius = 0.09
		fruit.height = 0.18
		fruit.radial_segments = 8
		fruit.rings = 4
		_mesh(stall, fruit, Vector3(-1.0 + (i % 5) * 0.4 + _rng.randf_range(-0.05, 0.05), 0.98, 0.25 + (i / 5) * 0.3), _plain("fruit_%d" % (i % 3), colors[i % 3], 0.6), false)
	var crates := DungeonTavern._load("crates_stacked")
	crates.position = Vector3(1.9, 0.0, -0.2)
	crates.scale = Vector3.ONE * 0.4
	stall.add_child(crates)
	var barrel := DungeonTavern._load("barrel_small")
	barrel.position = Vector3(-1.9, 0.0, 0.0)
	barrel.scale = Vector3.ONE * 0.5
	stall.add_child(barrel)
	_collider(stall, Vector3(4.4, 1.2, 1.4), Vector3(0.0, 0.6, 0.35))


## A horta cercada a nordeste, com fileiras de verduras e um espantalho.
func _build_farm() -> void:
	var area := Rect2(Vector2(room_width + 8.5, -18.0), Vector2(9.0, 7.5))
	var soil := _plain("soil", Color("4a3626"), 1.0)
	var bed := PlaneMesh.new()
	bed.size = area.size - Vector2.ONE * 0.6
	_mesh(self, bed, Vector3(area.get_center().x, 0.006, area.get_center().y), soil, false)
	var leaf := _leaf_material()
	var row := area.position.y + 1.0
	while row < area.end.y - 0.6:
		var x := area.position.x + 0.9
		while x < area.end.x - 0.6:
			var sprout := SphereMesh.new()
			sprout.radius = 0.22
			sprout.height = 0.3
			sprout.radial_segments = 6
			sprout.rings = 3
			_mesh(self, sprout, Vector3(x, 0.12, row), leaf, false)
			x += 0.7
		row += 1.1
	var corners := [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
	for i in range(corners.size()):
		# Abertura na cerca do lado da estrada (lado oeste, o último).
		if i == 3:
			_fence(corners[3], corners[3].lerp(corners[0], 0.35))
			_fence(corners[3].lerp(corners[0], 0.6), corners[0])
		else:
			_fence(corners[i], corners[(i + 1) % corners.size()])
	# O espantalho.
	var middle := Vector3(area.get_center().x, 0.0, area.get_center().y)
	var timber := _plain("timber", TIMBER, 0.85)
	_box(self, Vector3(0.1, 2.0, 0.1), middle + Vector3(0.0, 1.0, 0.0), timber)
	_box(self, Vector3(1.3, 0.08, 0.08), middle + Vector3(0.0, 1.5, 0.0), timber)
	_box(self, Vector3(0.6, 0.7, 0.3), middle + Vector3(0.0, 1.35, 0.0), _plain("cloth_red", Color("a8382c"), 1.0))
	var head := SphereMesh.new()
	head.radius = 0.2
	head.height = 0.4
	_mesh(self, head, middle + Vector3(0.0, 1.95, 0.0), _plain("hay", Color("c9a64a"), 1.0), true)


## Uma cerca de estacas com duas travessas, de `from` a `to` (x, z).
func _fence(from: Vector2, to: Vector2) -> void:
	var wood := _plain("fence", Color("7a5a3a"), 0.9)
	var length := from.distance_to(to)
	var count := maxi(int(ceil(length / 1.8)), 1)
	for i in range(count + 1):
		var spot := from.lerp(to, float(i) / float(count))
		_box(self, Vector3(0.12, 1.0, 0.12), Vector3(spot.x, 0.5, spot.y), wood)
	var center := (from + to) * 0.5
	for height in [0.45, 0.82]:
		var rail := _box(self, Vector3(0.06, 0.08, length), Vector3(center.x, height, center.y), wood)
		rail.rotation.y = atan2(to.x - from.x, to.y - from.y)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(center.x, 0.5, center.y)
	body.rotation.y = atan2(to.x - from.x, to.y - from.y)
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 1.0, length)
	shape.shape = box
	body.add_child(shape)


## Postes de lampião nos cantos da estrada em volta da taverna e na praça.
func _build_lamps() -> void:
	var w := room_width
	var d := room_size
	for spot in [Vector2(-5.6, -5.6), Vector2(w + 5.6, -5.6), Vector2(w + 5.6, d + 5.6), Vector2(-5.6, d + 5.6),
			Vector2(w * 0.5 - 4.2, -15.0), Vector2(w * 0.5 + 4.2, -4.6), Vector2(-5.6, entrance_z - 3.0)]:
		_lamp_post(Vector3(spot.x, 0.0, spot.y))


func _lamp_post(spot: Vector3) -> void:
	var post := Node3D.new()
	post.name = "LampPost"
	post.position = spot
	add_child(post)
	var iron := _plain("iron", Color("2b2622"), 0.6)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.06
	pole.bottom_radius = 0.09
	pole.height = 2.8
	pole.radial_segments = 8
	_mesh(post, pole, Vector3(0.0, 1.4, 0.0), iron, true)
	_box(post, Vector3(0.5, 0.06, 0.06), Vector3(0.22, 2.7, 0.0), iron)
	_lantern(post, Vector3(0.42, 2.48, 0.0), true)
	_collider(post, Vector3(0.25, 2.8, 0.25), Vector3(0.0, 1.4, 0.0))


## Um lampião: caixinha de vidro aceso com tampa de ferro, e a luz.
func _lantern(parent: Node3D, spot: Vector3, with_light: bool) -> void:
	_box(parent, Vector3(0.24, 0.3, 0.24), spot, _lamp_material())
	_box(parent, Vector3(0.3, 0.06, 0.3), spot + Vector3(0.0, 0.18, 0.0), _plain("iron", Color("2b2622"), 0.6))
	if not with_light:
		return
	var light := OmniLight3D.new()
	light.position = spot + Vector3(0.0, -0.1, 0.0)
	light.light_color = LAMP_COLOR
	light.light_energy = 1.5
	light.omni_range = 7.0
	light.omni_attenuation = 1.3
	parent.add_child(light)
	LightFlicker.add(light, 0.08, 0.015)


## Lenha, barris e caixas encostados na taverna e nas casas, e algumas
## árvores soltas pelo vilarejo (com colisão no tronco).
func _build_props() -> void:
	var w := room_width
	var d := room_size
	# A pilha de lenha encostada no fundo da taverna (a cozinha).
	var log_material := _plain("log", Color("6b4a2e"), 0.95)
	for row in range(3):
		for i in range(6 - row):
			var piece := CylinderMesh.new()
			piece.top_radius = 0.14
			piece.bottom_radius = 0.14
			piece.height = 1.2
			piece.radial_segments = 8
			var stick := _mesh(self, piece, Vector3(2.0 + i * 0.3 + row * 0.15, 0.14 + row * 0.25, d + 1.1), log_material, true)
			stick.rotation.x = PI * 0.5
	_collider(self, Vector3(2.0, 0.8, 1.4), Vector3(2.75, 0.4, d + 1.1))
	for prop in [
		["barrel_small_stack", Vector3(w - 2.5, 0.0, d + 1.2), 0.3, 0.5],
		["barrel_large", Vector3(w - 4.0, 0.0, d + 1.1), 0.0, 0.45],
		["crates_stacked", Vector3(w + 1.4, 0.0, 5.0), 0.4, 0.45],
		["box_stacked", Vector3(w + 1.2, 0.0, 7.0), 0.0, 0.45],
		["keg_decorated", Vector3(-1.4, 0.0, entrance_z - 2.4), 0.6, 0.5],
	]:
		var model := DungeonTavern._load(prop[0])
		model.position = prop[1]
		model.rotation.y = prop[2]
		model.scale = Vector3.ONE * prop[3]
		add_child(model)
		var bounds := DungeonTavern.mesh_bounds(model)
		_collider(self, bounds.size, prop[1] + bounds.get_center())
	for spot in [Vector2(-7.0, -14.0), Vector2(-7.5, d + 12.0), Vector2(w + 19.0, -3.0), Vector2(5.0, d + 17.0), Vector2(w + 19.0, d + 4.0)]:
		_tree(Vector3(spot.x, 0.0, spot.y), _rng.randf_range(0.9, 1.2), _rng.randf() < 0.5)


## Uma árvore solta, com colisão no tronco.
func _tree(spot: Vector3, size: float, pine: bool) -> void:
	var transforms: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), spot)]
	var colors: Array[Color] = [(PINE_GREENS if pine else LEAF_GREENS)[_rng.randi_range(0, 2)]]
	for part in (_pine_parts() if pine else _leaf_parts()):
		_multi(part[0], part[1], part[2], transforms, colors)
	_collider(self, Vector3(0.5, 2.0, 0.5) * size, spot + Vector3(0.0, size, 0.0))


# --- Floresta ------------------------------------------------------------------------

## A floresta que fecha o vilarejo: uma grade com sorteio, mais rala na borda
## (com arbustos) e cada vez mais fechada e alta para dentro. Fica fora do
## morro da caverna, na frente dele.
func _build_forest() -> void:
	var inner := bounds(room_width, room_size).grow(1.2)
	var outer := inner.grow(FOREST_DEPTH)
	var pines: Array[Transform3D] = []
	var pine_colors: Array[Color] = []
	var leaves: Array[Transform3D] = []
	var leaf_colors: Array[Color] = []
	var bushes: Array[Transform3D] = []
	var bush_colors: Array[Color] = []
	var hill := Rect2(Vector2(cave.x - 20.0, cave.z - 11.0), Vector2(20.5, 22.0))
	var z := outer.position.y
	while z < outer.end.y:
		var x := outer.position.x
		while x < outer.end.x:
			var spot := Vector2(x + _rng.randf_range(-0.9, 0.9), z + _rng.randf_range(-0.9, 0.9))
			x += FOREST_STEP
			if inner.has_point(spot):
				continue
			var depth := _distance_outside(inner, spot)
			if hill.has_point(spot) and spot.x > cave.x - 18.0:
				continue
			if depth < 2.2:
				if _rng.randf() < 0.55:
					var bush := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.6, 1.1)), Vector3(spot.x, 0.0, spot.y))
					bushes.append(bush)
					bush_colors.append(LEAF_GREENS[_rng.randi_range(0, 2)].darkened(_rng.randf_range(0.0, 0.2)))
				if _rng.randf() < 0.45:
					continue
			var size := _rng.randf_range(0.85, 1.25) + clampf(depth / FOREST_DEPTH, 0.0, 1.0) * 0.5
			var transform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(spot.x, 0.0, spot.y))
			if _rng.randf() < 0.65:
				pines.append(transform)
				pine_colors.append(PINE_GREENS[_rng.randi_range(0, 2)].darkened(_rng.randf_range(0.0, 0.15)))
			else:
				leaves.append(transform)
				leaf_colors.append(LEAF_GREENS[_rng.randi_range(0, 2)].darkened(_rng.randf_range(0.0, 0.15)))
		z += FOREST_STEP
	for part in _pine_parts():
		_multi(part[0], part[1], part[2], pines, pine_colors)
	for part in _leaf_parts():
		_multi(part[0], part[1], part[2], leaves, leaf_colors)
	var bush_mesh := SphereMesh.new()
	bush_mesh.radius = 0.9
	bush_mesh.height = 1.2
	bush_mesh.radial_segments = 8
	bush_mesh.rings = 4
	_multi(bush_mesh, _tinted_material(), Transform3D(Basis(), Vector3(0.0, 0.4, 0.0)), bushes, bush_colors)


func _distance_outside(rect: Rect2, point: Vector2) -> float:
	var dx := maxf(maxf(rect.position.x - point.x, point.x - rect.end.x), 0.0)
	var dy := maxf(maxf(rect.position.y - point.y, point.y - rect.end.y), 0.0)
	return Vector2(dx, dy).length()


## As partes de um pinheiro: [malha, material, deslocamento]. O tronco usa a
## cor do tronco; as copas, a cor de cada árvore.
func _pine_parts() -> Array:
	if _materials.has("pine_parts"):
		return _materials["pine_parts"]
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.14
	trunk.bottom_radius = 0.2
	trunk.height = 1.6
	trunk.radial_segments = 7
	var parts := [[trunk, _plain("trunk", TRUNK, 1.0), Transform3D(Basis(), Vector3(0.0, 0.8, 0.0))]]
	for layer in [[1.75, 2.4, 2.2], [1.3, 2.0, 3.4], [0.85, 1.7, 4.5]]:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = layer[0]
		cone.height = layer[1]
		cone.radial_segments = 8
		cone.rings = 1
		parts.append([cone, _tinted_material(), Transform3D(Basis(), Vector3(0.0, layer[2], 0.0))])
	_materials["pine_parts"] = parts
	return parts


## As partes de uma árvore de copa redonda.
func _leaf_parts() -> Array:
	if _materials.has("leaf_parts"):
		return _materials["leaf_parts"]
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.24
	trunk.height = 2.4
	trunk.radial_segments = 7
	var parts := [[trunk, _plain("trunk", TRUNK, 1.0), Transform3D(Basis(), Vector3(0.0, 1.2, 0.0))]]
	for blob in [[1.6, Vector3(0.0, 3.3, 0.0)], [1.15, Vector3(0.85, 4.0, 0.3)], [1.05, Vector3(-0.7, 3.85, -0.45)]]:
		var sphere := SphereMesh.new()
		sphere.radius = blob[0]
		sphere.height = blob[0] * 1.8
		sphere.radial_segments = 9
		sphere.rings = 5
		parts.append([sphere, _tinted_material(), Transform3D(Basis(), blob[1])])
	_materials["leaf_parts"] = parts
	return parts


## Uma MultiMesh de uma parte, com uma instância por árvore.
func _multi(mesh: Mesh, material: Material, offset: Transform3D, transforms: Array[Transform3D], colors: Array[Color]) -> void:
	if transforms.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in range(transforms.size()):
		multi.set_instance_transform(i, transforms[i] * offset)
		multi.set_instance_color(i, colors[i] if i < colors.size() else Color.WHITE)
	var instance := MultiMeshInstance3D.new()
	instance.name = "Forest"
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


# --- Materiais e peças -----------------------------------------------------------------

func _plain(key: String, color: Color, roughness: float) -> StandardMaterial3D:
	if not _materials.has(key):
		_materials[key] = CaveDressing.plain(color, roughness)
	return _materials[key]


## Material que pega a cor de cada instância da MultiMesh.
func _tinted_material() -> StandardMaterial3D:
	if not _materials.has("tinted"):
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.95
		material.metallic_specular = 0.2
		_materials["tinted"] = material
	return _materials["tinted"]


func _leaf_material() -> StandardMaterial3D:
	return _plain("leaf", LEAF_GREENS[0], 0.95)


func _window_material() -> StandardMaterial3D:
	if not _materials.has("window"):
		var material := CaveDressing.plain(WINDOW_LIGHT.darkened(0.3), 0.4)
		material.emission_enabled = true
		material.emission = WINDOW_LIGHT
		material.emission_energy_multiplier = 1.4
		_materials["window"] = material
	return _materials["window"]


func _lamp_material() -> StandardMaterial3D:
	if not _materials.has("lamp"):
		var material := CaveDressing.plain(LAMP_COLOR, 0.4)
		material.emission_enabled = true
		material.emission = LAMP_COLOR
		material.emission_energy_multiplier = 2.4
		_materials["lamp"] = material
	return _materials["lamp"]


func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(parent, box, position, material, true)


func _mesh(parent: Node3D, mesh: Mesh, position: Vector3, material: Material, shadows: bool) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## Uma caixa de colisão (o garçom não atravessa; a câmera também desvia).
func _collider(parent: Node3D, size: Vector3, position: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.collision_mask = 0
	body.position = position
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
