class_name Village
extends Node3D
## O vilarejo em volta da taverna, no fim da tarde: chão de grama com
## caminhos de terra e uma praça de pedra, casas de enxaimel com janelas
## acesas, o poço e uma barraca de feira na frente da taverna, uma horta
## cercada, um celeiro com uma carroça e postes de lampião. A leste uma trilha
## segue para o lado de fora (Wilds: a floresta e o rio), e o chão e
## o rio dele também são feitos aqui. O limite do mapa é a floresta fechada, que
## some na névoa; a
## boca de caverna da masmorra (montada pela DungeonTavern, em frente à
## porta) fica num morro de rocha na borda oeste.
##
## As casas, as árvores, as plantas e as pedras são modelos com textura do
## kit (VillageKit); o chão é um shader com texturas (grama, terra, pedra)
## e uma máscara pintada aqui com os caminhos, a praça e a horta. As plantas
## são MultiMesh em blocos, para custar pouco.

## Até onde o garçom anda, a partir das paredes da taverna. A oeste o limite
## é a linha da caverna (DungeonTavern.HALL_MARGIN).
const EAST_MARGIN := 22.0
const NORTH_MARGIN := 20.0
const SOUTH_MARGIN := 20.0
## Quanto a floresta avança além do limite.
const FOREST_DEPTH := 30.0
const FOREST_STEP := 3.0
## O mato baixo: até onde entra na floresta fechada e o passo da grade, em metros
## (passo maior = menos tufos).
const UNDERGROWTH_DEPTH := 12.0
const UNDERGROWTH_STEP := 0.6
## A máscara do chão: pixels por metro.
const MASK_RESOLUTION := 4.0

const LAMP_COLOR := Color("ffaa55")
## O vidro é mais laranja que a luz: aceso, o tonemap o puxa para o branco.
const LAMP_GLASS := Color("ff8a2e")
## Quanto a lanterna acende a névoa em volta dela (o halo).
const LAMP_FOG_ENERGY := 8.0
const PINES: Array[String] = ["Pine_1", "Pine_2", "Pine_3", "Pine_4", "Pine_5"]
const TREES: Array[String] = ["CommonTree_1", "CommonTree_2", "CommonTree_3", "CommonTree_4", "CommonTree_5"]

var room_width: float
var room_size: float
var entrance_z: float
var cave: Vector3

var _rng := RandomNumberGenerator.new()
var _materials := {}
var _mask: Image
var _mask_rect: Rect2
## Onde não nasce planta: [centro (x, z), raio].
var _blocked: Array = []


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
	_paint_mask()
	_build_ground()
	_build_cave_hill()
	_build_houses()
	_build_square()
	_build_farm()
	_build_lamps()
	_build_props()
	_build_forest()
	_build_ground_cover()
	_build_undergrowth()
	_build_meadow()


# --- Chão e caminhos -------------------------------------------------------------

## Pinta a máscara do chão: os caminhos de terra (vermelho), a praça de pedra
## (verde) e a terra arada da horta (azul).
func _paint_mask() -> void:
	var w := room_width
	var d := room_size
	_mask_rect = WildsMap.whole(w, d).grow(6.0)
	var size := Vector2i((_mask_rect.size * MASK_RESOLUTION).ceil())
	_mask = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	_mask.fill(Color.BLACK)
	var ring := [Vector2(-4.0, -7.0), Vector2(w + 7.0, -7.0), Vector2(w + 7.0, d + 7.0), Vector2(-4.0, d + 7.0)]
	var segments := [
		[Vector2(-0.4, entrance_z), Vector2(cave.x + 1.2, cave.z), 2.6],
		[Vector2(-0.4, entrance_z), Vector2(-4.0, entrance_z), 2.4],
		[Vector2(w * 0.5, -7.0), Vector2(w * 0.5, -10.0), 2.2],
		[Vector2(-1.5, -7.0), Vector2(-1.5, -12.5), 1.6],
		[Vector2(w + 1.0, -7.0), Vector2(w + 1.0, -13.0), 1.6],
		[Vector2(w + 7.0, 3.0), Vector2(w + 11.0, 3.0), 1.6],
		[Vector2(w + 7.0, 13.0), Vector2(w + 11.0, 13.0), 1.6],
		[Vector2(0.0, d + 7.0), Vector2(0.0, d + 11.5), 1.6],
		[Vector2(10.0, d + 7.0), Vector2(10.0, d + 12.0), 1.6],
		[Vector2(w + 7.0, d + 7.0), Vector2(w + 10.0, d + 10.0), 2.0],
	]
	for i in range(ring.size()):
		segments.append([ring[i], ring[(i + 1) % ring.size()], 2.4])
	segments.append_array(WildsMap.trail(room_width))
	for segment in segments:
		_paint_capsule(segment[0], segment[1], segment[2] * 0.5, 0)
	_paint_capsule(Vector2(w * 0.5, -10.5), Vector2(w * 0.5, -10.5), 5.0, 1)

	var farm := _farm_area()
	_paint_capsule(farm.get_center() - Vector2(farm.size.x * 0.5 - 2.2, 0.0), farm.get_center() + Vector2(farm.size.x * 0.5 - 2.2, 0.0), farm.size.y * 0.5 - 0.6, 2)


## Pinta um traço de pontas redondas, de `from` a `to`, no canal `channel`.
func _paint_capsule(from: Vector2, to: Vector2, radius: float, channel: int) -> void:
	var low := (Vector2(minf(from.x, to.x), minf(from.y, to.y)) - Vector2.ONE * (radius + 1.0) - _mask_rect.position) * MASK_RESOLUTION
	var high := (Vector2(maxf(from.x, to.x), maxf(from.y, to.y)) + Vector2.ONE * (radius + 1.0) - _mask_rect.position) * MASK_RESOLUTION
	for py in range(maxi(int(low.y), 0), mini(int(high.y) + 1, _mask.get_height())):
		for px in range(maxi(int(low.x), 0), mini(int(high.x) + 1, _mask.get_width())):
			var point := _mask_rect.position + (Vector2(px, py) + Vector2.ONE * 0.5) / MASK_RESOLUTION
			var along := clampf((point - from).dot(to - from) / maxf((to - from).length_squared(), 0.0001), 0.0, 1.0)
			var distance := point.distance_to(from.lerp(to, along))
			var amount := 1.0 - smoothstep(radius - 0.45, radius + 0.25, distance)
			if amount <= 0.0:
				continue
			var color := _mask.get_pixel(px, py)
			color[channel] = maxf(color[channel], amount)
			_mask.set_pixel(px, py, color)


## Quanto de caminho, praça ou horta há no ponto (x, z), de 0 a 1.
func _paved(point: Vector2) -> float:
	var pixel := Vector2i(((point - _mask_rect.position) * MASK_RESOLUTION).floor())
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= _mask.get_width() or pixel.y >= _mask.get_height():
		return 0.0
	var color := _mask.get_pixel(pixel.x, pixel.y)
	return maxf(color.r, maxf(color.g, color.b))


## O chão, com um buraco em cima do túnel da caverna (os degraus descem
## abaixo do chão) e outro ao longo do rio, que tem o leito dele.
func _build_ground() -> void:
	var outer := WildsMap.whole(room_width, room_size).grow(FOREST_DEPTH + 12.0)
	var river := WildRiver.hole(room_width, outer.position.y, outer.end.y)
	var hole := Rect2(Vector2(cave.x - 5.6, cave.z - 1.25), Vector2(5.1, 2.5))
	var pieces: Array[Rect2] = [
		Rect2(outer.position, Vector2(hole.position.x - outer.position.x, outer.size.y)),
		Rect2(Vector2(hole.end.x, outer.position.y), Vector2(river.position.x - hole.end.x, outer.size.y)),
		Rect2(Vector2(river.end.x, outer.position.y), Vector2(outer.end.x - river.end.x, outer.size.y)),
		Rect2(Vector2(hole.position.x, outer.position.y), Vector2(hole.size.x, hole.position.y - outer.position.y)),
		Rect2(Vector2(hole.position.x, hole.end.y), Vector2(hole.size.x, outer.end.y - hole.end.y)),
	]
	var material := VillageKit.terrain_material(ImageTexture.create_from_image(_mask), _mask_rect, bounds(room_width, room_size))
	for piece in pieces:
		var plane := PlaneMesh.new()
		plane.size = piece.size
		var ground := _mesh(self, plane, Vector3(piece.get_center().x, -0.01, piece.get_center().y), material, false)
		ground.name = "Ground"
	add_child(WildRiver.new(room_width, river, material))


# --- O morro da caverna -----------------------------------------------------------

## O morro de rocha da borda oeste, com a boca de caverna cavada na frente:
## montes de rocha calombudos com grama no alto, que não entram no túnel,
## pedras grandes nos pés e arbustos e samambaias em volta.
func _build_cave_hill() -> void:
	var hill := Node3D.new()
	hill.name = "CaveHill"
	add_child(hill)
	var material := VillageKit.rock_material(1.0, Color("c8bcb0"))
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
	# Pedrões nos pés do morro e dos dois lados da boca.
	var boulders := [
		[Vector3(0.4, -0.2, 3.4), 0.9, 0.4], [Vector3(0.2, -0.2, -3.5), 0.85, 2.1],
		[Vector3(0.9, -0.3, 5.6), 0.7, 1.2], [Vector3(0.6, -0.3, -5.8), 0.75, 3.3],
		[Vector3(-2.5, 1.2, 7.8), 1.1, 0.7], [Vector3(-2.8, 1.0, -8.0), 1.0, 2.6],
		[Vector3(-6.0, 3.6, 3.0), 1.3, 1.9], [Vector3(-7.0, 3.4, -4.0), 1.2, 0.2],
	]
	for i in range(boulders.size()):
		var boulder: Array = boulders[i]
		var model := VillageKit.place(hill, VillageKit.override(VillageKit.nature("Rock_Medium_%d" % (i % 3 + 1)), material) as Node3D, cave + boulder[0], boulder[2], boulder[1])
		if i < 4:
			DungeonTavern.rock_collider(hill, model)
	var ferns: Array[Transform3D] = []
	var bushes: Array[Transform3D] = []
	for i in range(18):
		var side := -1.0 if i % 2 == 0 else 1.0
		var spot := Vector3(_rng.randf_range(-21.0, -11.0), 0.0, cave.z + side * _rng.randf_range(10.5, 12.5))
		if i >= 12:
			spot = Vector3(_rng.randf_range(-10.6, -9.6), 0.0, cave.z + side * _rng.randf_range(6.5, 9.5))
		var transform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.2)), spot)
		if i % 3 == 0:
			ferns.append(transform.scaled_local(Vector3.ONE * 0.35))
		else:
			bushes.append(transform)
	VillageKit.scatter(hill, "Fern_1", ferns, false)
	VillageKit.scatter(hill, "Bush_Common_Flowers", bushes, true)
	_blocked.append([Vector2(cave.x - 10.0, cave.z), 11.0])


## Um monte de rocha: uma grade em anéis em volta de `center`, com a altura
## caindo do meio para a borda e calombos de ruído. Os triângulos na frente
## da boca de caverna, abaixo do alto dela, ficam de fora, para não tapar o
## túnel. A textura (rocha nos lados, grama no alto) vem do material.
func _mound(center: Vector2, radii: Vector2, height: float, seed_value: int) -> ArrayMesh:
	var shape := CaveDressing.noise(seed_value * 31, 0.18)
	var rings := 18
	var segments := 44
	var point := func(ring: int, segment: int) -> Vector3:
		var r := float(ring) / float(rings)
		var angle := TAU * float(segment % segments) / float(segments)
		var x := center.x + cos(angle) * r * radii.x
		var z := center.y + sin(angle) * r * radii.y
		var y := height * pow(1.0 - r * r, 0.6) + shape.get_noise_2d(x, z) * 1.1 * (1.0 - r * r * 0.6) - 0.25
		return Vector3(x, y, z)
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
				if absf(middle.z - cave.z) < 2.4 and middle.x > cave.x - 1.6 and middle.y < 3.6:
					continue
				for p: Vector3 in triangle:
					surface.add_vertex(p)
	surface.index()
	surface.generate_normals()
	return surface.commit()


# --- Casas -------------------------------------------------------------------------

func _build_houses() -> void:
	var w := room_width
	var d := room_size
	# [centro (x, z), módulos (largura, fundo), giro, andares, tijolo]. A
	# frente da casa (com a porta) olha para o caminho.
	var houses := [
		[Vector2(-1.5, -15.5), Vector2i(2, 3), 0.0, 2, false],
		[Vector2(w + 1.0, -16.0), Vector2i(3, 3), 0.0, 1, true],
		[Vector2(w + 14.0, 3.0), Vector2i(2, 3), -PI * 0.5, 2, false],
		[Vector2(w + 14.0, 13.0), Vector2i(3, 3), -PI * 0.5, 1, false],
		[Vector2(0.0, d + 14.5), Vector2i(3, 3), PI, 2, false],
		[Vector2(10.0, d + 14.5), Vector2i(2, 3), PI, 1, true],
	]
	for i in range(houses.size()):
		var spec: Array = houses[i]
		var house := VillageKit.house(self, Vector3(spec[0].x, 0.0, spec[0].y), spec[2], spec[1], spec[3], spec[4], 11 + i * 7)
		var door: Vector3 = house.get_meta("door")
		_lantern(house, door + Vector3(1.0, 2.35, 0.35), i < 4, true)
		_blocked.append([spec[0], 4.6])
	_barn(Vector3(w + 14.0, 0.0, d + 13.0), -PI * 0.75)


## O celeiro: uma casa larga de tijolo, com fardos de feno e uma carroça.
func _barn(center: Vector3, yaw: float) -> void:
	var barn := VillageKit.house(self, center, yaw, Vector2i(3, 4), 1, true, 90)
	barn.name = "Barn"
	_blocked.append([Vector2(center.x, center.z), 6.0])
	var hay := _plain("hay", Color("c9a64a"), 1.0)
	for spot in [Vector3(-3.6, 0.0, 5.4), Vector3(-2.8, 0.0, 6.4), Vector3(3.8, 0.0, 5.2)]:
		var bale := CylinderMesh.new()
		bale.top_radius = 0.55
		bale.bottom_radius = 0.55
		bale.height = 0.9
		bale.radial_segments = 14
		var piece := _mesh(barn, bale, spot + Vector3(0.0, 0.55, 0.0), hay, true)
		piece.rotation.z = PI * 0.5
		piece.rotation.y = _rng.randf() * TAU
		_collider(barn, Vector3(1.0, 1.1, 1.0), spot + Vector3(0.0, 0.55, 0.0))
	var wagon := VillageKit.place(barn, VillageKit.village("Prop_Wagon"), Vector3(1.6, 0.0, 6.6), 0.4)
	var bounds := DungeonTavern.mesh_bounds(wagon)
	var body := StaticBody3D.new()
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.position = wagon.position
	body.rotation.y = wagon.rotation.y
	barn.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = bounds.size
	shape.shape = box
	shape.position = bounds.get_center()
	body.add_child(shape)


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
	var stone := VillageKit.surface_material("stone", Color("b8b0a6"))
	var timber := VillageKit.surface_material("wood", Color("8a7060"))
	var well := Node3D.new()
	well.name = "Well"
	well.position = center
	add_child(well)
	var ring := CylinderMesh.new()
	ring.top_radius = 0.95
	ring.bottom_radius = 1.0
	ring.height = 0.85
	ring.radial_segments = 20
	_mesh(well, ring, Vector3(0.0, 0.425, 0.0), stone, true)
	var lip := TorusMesh.new()
	lip.inner_radius = 0.8
	lip.outer_radius = 1.05
	lip.rings = 20
	lip.ring_segments = 6
	var top_ring := _mesh(well, lip, Vector3(0.0, 0.86, 0.0), stone, true)
	top_ring.scale = Vector3(1.0, 0.6, 1.0)
	var water := CylinderMesh.new()
	water.top_radius = 0.8
	water.bottom_radius = 0.8
	water.height = 0.02
	_mesh(well, water, Vector3(0.0, 0.7, 0.0), _plain("well_water", Color("1d2a33"), 0.05), false)
	for side in [-1.0, 1.0]:
		_box(well, Vector3(0.16, 2.1, 0.16), Vector3(side * 0.85, 1.05, 0.0), timber)
	_box(well, Vector3(1.9, 0.12, 0.12), Vector3(0.0, 1.55, 0.0), timber)
	var bucket := CylinderMesh.new()
	bucket.top_radius = 0.16
	bucket.bottom_radius = 0.12
	bucket.height = 0.26
	_mesh(well, bucket, Vector3(0.25, 1.15, 0.0), timber, true)
	gabled_roof(well, Vector3(0.0, 2.1, 0.0), 2.1, 1.4, 0.65, 0.25, VillageKit.surface_material("roof"), timber, timber)
	_collider(well, Vector3(2.0, 1.2, 2.0), Vector3(0.0, 0.6, 0.0))
	# Bancos virados para o poço.
	for angle in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		var spot := center + Vector3(cos(angle), 0.0, sin(angle)) * 3.4
		_bench(spot, atan2(center.x - spot.x, center.z - spot.z))
	_stall(Vector3(room_width * 0.5 + 5.5, 0.0, -10.5), -PI * 0.5)
	# Vasos de flores e caixas em volta da praça.
	var flowers: Array[Transform3D] = []
	for angle in [PI * 0.0, PI * 0.5, PI * 1.0]:
		var spot := center + Vector3(cos(angle), 0.0, sin(angle)) * 4.6
		flowers.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * 0.35), spot))
	VillageKit.scatter(self, "Flower_3_Group", flowers, false)


func _bench(spot: Vector3, yaw: float) -> void:
	var bench := Node3D.new()
	bench.position = spot
	bench.rotation.y = yaw
	add_child(bench)
	var wood := VillageKit.surface_material("wood", Color("a08070"))
	_box(bench, Vector3(1.6, 0.08, 0.42), Vector3(0.0, 0.45, 0.0), wood)
	for side in [-0.65, 0.65]:
		_box(bench, Vector3(0.1, 0.45, 0.38), Vector3(side, 0.225, 0.0), wood)
	_collider(bench, Vector3(1.6, 0.5, 0.45), Vector3(0.0, 0.25, 0.0))


## Uma barraca de feira: balcão, quatro postes e um toldo listrado, com
## caixas e barris.
func _stall(spot: Vector3, yaw: float) -> void:
	var stall := Node3D.new()
	stall.name = "MarketStall"
	stall.position = spot
	stall.rotation.y = yaw
	add_child(stall)
	var wood := VillageKit.surface_material("wood", Color("a08070"))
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
	VillageKit.place(stall, VillageKit.village("Prop_Crate"), Vector3(1.95, 0.0, -0.1), 0.3, 0.6)
	VillageKit.place(stall, VillageKit.village("Prop_Crate"), Vector3(1.95, 0.64, -0.1), 0.9, 0.5)
	var barrel := DungeonTavern._load("barrel_small")
	barrel.position = Vector3(-1.9, 0.0, 0.0)
	barrel.scale = Vector3.ONE * 0.5
	stall.add_child(barrel)
	_collider(stall, Vector3(4.4, 1.2, 1.4), Vector3(0.0, 0.6, 0.35))
	_blocked.append([Vector2(spot.x, spot.z), 2.6])


func _farm_area() -> Rect2:
	return Rect2(Vector2(room_width + 8.5, -18.0), Vector2(9.0, 7.5))


## A horta cercada a nordeste, com fileiras de verduras e um espantalho.
func _build_farm() -> void:
	var area := _farm_area()
	_blocked.append([area.get_center(), 5.4])
	var crops: Array[Transform3D] = []
	var row := area.position.y + 1.2
	while row < area.end.y - 0.8:
		var x := area.position.x + 1.0
		while x < area.end.x - 0.8:
			crops.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.45, 0.6)), Vector3(x, 0.0, row)))
			x += 0.75
		row += 1.15
	VillageKit.scatter(self, "Plant_7", crops, false)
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
	var timber := VillageKit.surface_material("wood", Color("8a7060"))
	_box(self, Vector3(0.1, 2.0, 0.1), middle + Vector3(0.0, 1.0, 0.0), timber)
	_box(self, Vector3(1.3, 0.08, 0.08), middle + Vector3(0.0, 1.5, 0.0), timber)
	_box(self, Vector3(0.6, 0.7, 0.3), middle + Vector3(0.0, 1.35, 0.0), _plain("cloth_red", Color("a8382c"), 1.0))
	var head := SphereMesh.new()
	head.radius = 0.2
	head.height = 0.4
	_mesh(self, head, middle + Vector3(0.0, 1.95, 0.0), _plain("hay", Color("c9a64a"), 1.0), true)


## Uma cerca de madeira do kit (peças de 2 m), de `from` a `to` (x, z).
func _fence(from: Vector2, to: Vector2) -> void:
	var length := from.distance_to(to)
	var count := maxi(int(round(length / 2.0)), 1)
	var piece_length := length / float(count)
	var yaw := atan2(to.x - from.x, to.y - from.y) - PI * 0.5
	for i in range(count):
		var spot := from.lerp(to, (float(i) + 0.5) / float(count))
		VillageKit.place(self, VillageKit.village("Prop_WoodenFence_Single" if i % 2 == 0 else "Prop_WoodenFence_Extension1"), Vector3(spot.x, 0.0, spot.y), yaw, Vector3(piece_length / 2.0, 1.0, 1.0))
	var center := (from + to) * 0.5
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
		_blocked.append([spot, 0.6])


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
	_box(post, Vector3(0.3, 0.3, 0.3), Vector3(0.0, 0.15, 0.0), VillageKit.surface_material("stone", Color("a8a098")))
	_lantern(post, Vector3(0.42, 2.48, 0.0), true)
	_collider(post, Vector3(0.25, 2.8, 0.25), Vector3(0.0, 1.4, 0.0))


## Um lampião: caixinha de vidro aceso com armação de ferro, e a luz. `shadows`
## faz a luz desenhar a sombra de quem está perto (só nas portas das casas, e só
## de perto, para não pesar).
func _lantern(parent: Node3D, spot: Vector3, with_light: bool, shadows := false) -> void:
	var iron := _plain("iron", Color("2b2622"), 0.6)
	var parts: Array[MeshInstance3D] = [
		_box(parent, Vector3(0.22, 0.3, 0.22), spot, _lamp_material()),
		_box(parent, Vector3(0.3, 0.06, 0.3), spot + Vector3(0.0, 0.18, 0.0), iron),
		_box(parent, Vector3(0.27, 0.04, 0.27), spot + Vector3(0.0, -0.15, 0.0), iron),
	]
	# A armação nos cantos parte o vidro aceso, que era um quadrado chapado.
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		parts.append(_box(parent, Vector3(0.035, 0.32, 0.035), spot + Vector3(corner.x * 0.115, 0.0, corner.y * 0.115), iron))
	for part in parts:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not with_light:
		return
	var light := OmniLight3D.new()
	# Longe da parede e alcançando mais: um clarão largo, sem estourar o reboco.
	light.position = spot + Vector3(0.0, -0.15, 0.55)
	light.light_color = LAMP_COLOR
	light.light_energy = 0.9
	light.omni_range = 9.5
	light.omni_attenuation = 1.5
	light.light_volumetric_fog_energy = LAMP_FOG_ENERGY
	if shadows:
		light.shadow_enabled = true
		light.shadow_blur = 1.5
		light.shadow_opacity = 0.8
		light.distance_fade_enabled = true
		light.distance_fade_shadow = 14.0
		light.distance_fade_begin = 60.0
	parent.add_child(light)
	LightFlicker.add(light, 0.08, 0.015)


## Lenha, barris e caixas encostados na taverna e nas casas, e algumas
## árvores soltas pelo vilarejo (com colisão no tronco).
func _build_props() -> void:
	var w := room_width
	var d := room_size
	# A pilha de lenha encostada no fundo da taverna (a cozinha).
	var log_material := VillageKit.surface_material("wood", Color("b09070"))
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
		["crates_stacked", Vector3(w + 1.6, 0.0, 5.0), 0.4, 0.45],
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
		var piece := TREES[_rng.randi_range(0, TREES.size() - 1)]
		var transform := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.75, 0.95)), Vector3(spot.x, 0.0, spot.y))
		VillageKit.scatter(self, piece, [transform] as Array[Transform3D], true)
		_collider(self, Vector3(0.6, 3.0, 0.6), Vector3(spot.x, 1.5, spot.y))
		_blocked.append([spot, 1.0])


# --- Floresta ------------------------------------------------------------------------

## A floresta que fecha o mapa (o vilarejo e o lado de fora): uma grade com
## sorteio, mais rala na borda
## (com arbustos) e cada vez mais fechada e alta para dentro. Fica fora do
## morro da caverna, na frente dele.
func _build_forest() -> void:
	var inner := WildsMap.whole(room_width, room_size).grow(1.2)
	var outer := inner.grow(FOREST_DEPTH)
	var trees := {}
	var bushes: Array[Transform3D] = []
	var ferns: Array[Transform3D] = []
	var hill := Rect2(Vector2(cave.x - 20.0, cave.z - 11.0), Vector2(20.5, 22.0))
	var z := outer.position.y
	while z < outer.end.y:
		var x := outer.position.x
		while x < outer.end.x:
			var spot := Vector2(x + _rng.randf_range(-1.2, 1.2), z + _rng.randf_range(-1.2, 1.2))
			x += FOREST_STEP
			if inner.has_point(spot) or WildsMap.river_distance(room_width, spot) < 1.4:
				continue
			var depth := _distance_outside(inner, spot)
			if hill.has_point(spot) and spot.x > cave.x - 18.0:
				continue
			var yaw := Basis(Vector3.UP, _rng.randf() * TAU)
			if depth < 3.0:
				if _rng.randf() < 0.6:
					bushes.append(Transform3D(yaw.scaled(Vector3.ONE * _rng.randf_range(0.7, 1.2)), Vector3(spot.x, 0.0, spot.y)))
				if _rng.randf() < 0.4:
					ferns.append(Transform3D(yaw.scaled(Vector3.ONE * _rng.randf_range(0.3, 0.42)), Vector3(spot.x + 0.8, 0.0, spot.y - 0.6)))
				if _rng.randf() < 0.45:
					continue
			var size := _rng.randf_range(0.8, 1.1) + clampf(depth / FOREST_DEPTH, 0.0, 1.0) * 0.35
			var piece := PINES[_rng.randi_range(0, PINES.size() - 1)] if _rng.randf() < 0.55 else TREES[_rng.randi_range(0, TREES.size() - 1)]
			if not trees.has(piece):
				trees[piece] = [] as Array[Transform3D]
			(trees[piece] as Array[Transform3D]).append(Transform3D(yaw.scaled(Vector3.ONE * size), Vector3(spot.x, 0.0, spot.y)))
		z += FOREST_STEP
	for piece in trees:
		VillageKit.scatter(self, piece, trees[piece], true)
	VillageKit.scatter(self, "Bush_Common_Flowers", bushes, false)
	VillageKit.scatter(self, "Fern_1", ferns, false)


## Grama alta, flores, samambaias e pedrinhas soltas pelo vilarejo, fora dos
## caminhos, da praça, das casas e da taverna. Somem com a distância.
func _build_ground_cover() -> void:
	var area := bounds(room_width, room_size).grow(1.0)
	# O mato do terreno do restaurante é do BuildSite, que o tira a cada pedaço comprado.
	var tavern := Rect2(Vector2(-0.6, -0.6), Vector2(room_width + 1.2, room_size + 1.2))
	var pieces := {
		"Grass_Common_Short": [0.26, 0.36, 0.0],
		"Grass_Wispy_Tall": [0.22, 0.3, 0.0],
		"Grass_Common_Tall": [0.22, 0.3, 0.0],
		"Flower_3_Group": [0.22, 0.3, 0.0],
		"Flower_4_Group": [0.2, 0.28, 0.0],
		"Clover_1": [0.35, 0.5, 0.0],
		"Pebble_Round_1": [0.8, 1.4, 0.0],
		"Pebble_Round_2": [0.8, 1.4, 0.0],
	}
	var weights := ["Grass_Common_Short", "Grass_Common_Short", "Grass_Common_Short", "Grass_Common_Short", "Grass_Common_Short", "Grass_Wispy_Tall", "Grass_Wispy_Tall", "Grass_Wispy_Tall",
		"Grass_Common_Tall", "Flower_3_Group", "Flower_4_Group", "Clover_1", "Pebble_Round_1", "Pebble_Round_2"]
	var placed := {}
	var step := 0.75
	var z := area.position.y
	while z < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var spot := Vector2(x + _rng.randf_range(-0.5, 0.5), z + _rng.randf_range(-0.5, 0.5))
			x += step
			if tavern.has_point(spot) or _paved(spot) > 0.05 or _is_blocked(spot):
				continue
			if _rng.randf() < 0.2:
				continue
			var piece: String = weights[_rng.randi_range(0, weights.size() - 1)]
			var sizes: Array = pieces[piece]
			if not placed.has(piece):
				placed[piece] = [] as Array[Transform3D]
			var basis := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(sizes[0], sizes[1]))
			(placed[piece] as Array[Transform3D]).append(Transform3D(basis, Vector3(spot.x, 0.0, spot.y)))
		z += step
	var stone := VillageKit.rock_material(0.0, Color("b0a69a"))
	for piece in placed:
		VillageKit.scatter(self, piece, placed[piece], false, 34.0, stone if piece.begins_with("Pebble") else null)


## O mato baixo que enche o chão entre as plantas do _build_ground_cover e entra
## na beira da floresta: tufos curtos, trevos e pedrinhas em moitas (um ruído diz
## onde), fora dos caminhos, da água e de volta das plantas que se colhem.
func _build_undergrowth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5113
	var clumps := CaveDressing.noise(5113, 0.16)
	var area := WildsMap.whole(room_width, room_size).grow(UNDERGROWTH_DEPTH)
	var tavern := Rect2(Vector2(-0.6, -0.6), Vector2(room_width + 1.2, room_size + 1.2))
	var hill := Rect2(Vector2(cave.x - 24.0, cave.z - 13.0), Vector2(24.0, 26.0))
	var gathered: Array[Vector2] = []
	for spec: Dictionary in WildsMap.plants(GameState.world_seed, room_width):
		gathered.append(Vector2(spec["spot"].x, spec["spot"].z))
	# [modelo, tamanho mínimo e máximo, peso]
	var kinds := [["Grass_Common_Short", 0.2, 0.34, 0.8], ["Clover_1", 0.25, 0.4, 0.1], ["Pebble_Round_1", 0.5, 1.1, 0.05], ["Pebble_Round_2", 0.5, 1.1, 0.05]]
	var placed := {}
	var z := area.position.y
	while z < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var spot := Vector2(x + rng.randf_range(-0.35, 0.35), z + rng.randf_range(-0.35, 0.35))
			x += UNDERGROWTH_STEP
			if clumps.get_noise_2d(spot.x, spot.y) + rng.randf_range(-0.15, 0.15) < 0.0:
				continue
			if tavern.has_point(spot) or hill.has_point(spot) or _paved(spot) > 0.05 or _is_blocked(spot) or WildsMap.river_distance(room_width, spot) < 0.9:
				continue
			if gathered.any(func(plant: Vector2) -> bool: return plant.distance_squared_to(spot) < 0.8):
				continue
			var pick := rng.randf()
			for kind: Array in kinds:
				pick -= float(kind[3])
				if pick <= 0.0:
					if not placed.has(kind[0]):
						placed[kind[0]] = [] as Array[Transform3D]
					var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(kind[1], kind[2]))
					(placed[kind[0]] as Array[Transform3D]).append(Transform3D(basis, Vector3(spot.x, 0.0, spot.y)))
					break
		z += UNDERGROWTH_STEP
	var stone := VillageKit.rock_material(0.0, Color("b0a69a"))
	for piece: String in placed:
		VillageKit.scatter(self, piece, placed[piece], false, 28.0, stone if piece.begins_with("Pebble") else null)


## O tapete de grama com as florzinhas e o que flutua no ar (Meadow), no vilarejo, no
## lado de fora e na beira da floresta. O terreno do restaurante é do BuildSite.
func _build_meadow() -> void:
	var area := WildsMap.whole(room_width, room_size).grow(UNDERGROWTH_DEPTH)
	var village := bounds(room_width, room_size)
	var tavern := Rect2(Vector2.ZERO, Vector2(room_width, room_size))
	var hill := Rect2(Vector2(cave.x - 24.0, cave.z - 13.0), Vector2(24.0, 26.0))
	var gathered: Array[Vector2] = []
	for spec: Dictionary in WildsMap.plants(GameState.world_seed, room_width):
		gathered.append(Vector2(spec["spot"].x, spec["spot"].z))
	var grows := func(spot: Vector2) -> float:
		if tavern.has_point(spot) or hill.has_point(spot) or _is_blocked(spot) or WildsMap.river_distance(room_width, spot) < 0.5:
			return 0.0
		var paved := _paved(spot)
		if paved > 0.35:
			return 0.0
		# Baixa na beira dos caminhos e em volta do que se colhe, para não esconder.
		var tall := 1.0 - paved * 1.4
		for plant in gathered:
			if plant.distance_squared_to(spot) < 0.8:
				return tall * 0.5
		return tall
	Meadow.carpet(self, area, village, 6301, grows)
	Meadow.air(self, area, 88, func(spot: Vector2) -> float: return 0.0 if tavern.grow(1.6).has_point(spot) or _is_blocked(spot) else 1.0)


func _is_blocked(point: Vector2) -> bool:
	for entry in _blocked:
		if point.distance_to(entry[0]) < entry[1]:
			return true
	return false


func _distance_outside(rect: Rect2, point: Vector2) -> float:
	var dx := maxf(maxf(rect.position.x - point.x, point.x - rect.end.x), 0.0)
	var dy := maxf(maxf(rect.position.y - point.y, point.y - rect.end.y), 0.0)
	return Vector2(dx, dy).length()


# --- Materiais e peças -----------------------------------------------------------------

func _plain(key: String, color: Color, roughness: float) -> StandardMaterial3D:
	if not _materials.has(key):
		_materials[key] = CaveDressing.plain(color, roughness)
	return _materials[key]


func _lamp_material() -> StandardMaterial3D:
	if not _materials.has("lamp"):
		var material := CaveDressing.plain(LAMP_COLOR.darkened(0.7), 0.9)
		material.emission_enabled = true
		material.emission = LAMP_GLASS
		material.emission_energy_multiplier = 1.5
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
