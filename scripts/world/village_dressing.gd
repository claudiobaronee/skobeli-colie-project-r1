class_name VillageDressing
extends RefCounted
## Os enfeites do vilarejo feitos em código: a fumaça das chaminés, as placas das lojas,
## os vasos e degraus das portas, as floreiras, os lampiões e as bandeirolas. Só vista,
## sem colisão, e com sorteio próprio: o do Village decide onde as plantas nascem, e
## não pode mudar.

const LOOK := PaintedMaterials.LOOK
const TIMBER := Color("8a5a3a")
const TIMBER_LIGHT := Color("b98553")
const IRON := Color("3b3540")
const CLAY: Array[Color] = [Color("c9693f"), Color("4f8f98"), Color("d9a24a")]
const PETALS: Array[Color] = [Color("f58fb0"), Color("ffd05a"), Color("fff4e0"), Color("b592f0"), Color("f2705a")]
const GREENS: Array[Color] = [Color("4d8a4a"), Color("7fae4c"), Color("3f7455")]
const GLASS := Color("ff9f45")
## O lugar da loja (Town) -> o desenho da placa e a cor da tábua.
const SIGNS := {
	"hospedaria": ["stew", Color("9c4a5c")], "ferraria": ["hammer", Color("4a5a72")], "armazem": ["backpack", Color("4f7a4a")],
	"casa_da_ponte": ["fish", Color("2f7580")], "mansao": ["shield", Color("6a4a86")], "casa_do_beco": ["mushroom", Color("a8693a")],
}


## A fumaça que sai de `spot` (no espaço de `parent`).
static func smoke(parent: Node3D, spot: Vector3) -> void:
	if LOOK.smoke_puffs <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spot)
	var quad := QuadMesh.new()
	quad.material = PaintedMaterials.smoke()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad
	multi.instance_count = LOOK.smoke_puffs
	for index in range(LOOK.smoke_puffs):
		multi.set_instance_transform(index, Transform3D.IDENTITY)
		multi.set_instance_custom_data(index, Color((index + rng.randf() * 0.7) / LOOK.smoke_puffs, rng.randf(), rng.randf(), rng.randf()))
	var height := LOOK.smoke_height
	var node := MultiMeshInstance3D.new()
	node.name = "Smoke"
	node.multimesh = multi
	node.position = spot
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-height, -1.0, -height), Vector3(height * 2.0, height + 3.0, height * 2.0))
	node.visibility_range_end = LOOK.smoke_distance
	parent.add_child(node)


## O escuro morno de dentro de uma casa: uma caixa por trás das paredes, para as treliças e
## as frestas da porta não mostrarem o outro lado da rua.
static func warm_inside(house: Node3D, size: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = PaintedMaterials.inside()
	var node := PropMesh.show(house, box, Vector3(0.0, size.y * 0.5 + 0.05, 0.0), 0.0, false)
	node.name = "Inside"


## Um lampião de ferro com vidro aceso, com o meio do vidro na origem e a argola em cima.
static func lantern_mesh() -> ArrayMesh:
	return PropMesh.cached("lantern", func(shape: PropMesh) -> void:
		shape.lathe(PackedVector2Array([Vector2(0.07, -0.13), Vector2(0.105, 0.0), Vector2(0.085, 0.13)]), Vector3.ZERO, GLASS, PropMesh.GLOW, 6)
		shape.lathe(PackedVector2Array([Vector2(0.001, -0.2), Vector2(0.05, -0.18), Vector2(0.115, -0.15), Vector2(0.115, -0.125), Vector2(0.001, -0.12)]), Vector3.ZERO, IRON, PropMesh.METAL, 6)
		shape.lathe(PackedVector2Array([Vector2(0.001, 0.12), Vector2(0.15, 0.125), Vector2(0.15, 0.145), Vector2(0.06, 0.21), Vector2(0.03, 0.25), Vector2(0.001, 0.26)]), Vector3.ZERO, IRON, PropMesh.METAL, 6)
		for index in range(6):
			var way := Vector2.from_angle(TAU * index / 6.0)
			shape.rod(Vector3(way.x * 0.082, -0.13, way.y * 0.082), Vector3(way.x * 0.114, 0.0, way.y * 0.114), 0.009, IRON, PropMesh.METAL, 4)
			shape.rod(Vector3(way.x * 0.114, 0.0, way.y * 0.114), Vector3(way.x * 0.095, 0.13, way.y * 0.095), 0.009, IRON, PropMesh.METAL, 4)
		for index in range(8):
			var a := Vector2.from_angle(TAU * index / 8.0) * 0.035
			var b := Vector2.from_angle(TAU * (index + 1) / 8.0) * 0.035
			shape.rod(Vector3(a.x, 0.285 + a.y, 0.0), Vector3(b.x, 0.285 + b.y, 0.0), 0.008, IRON, PropMesh.METAL, 4)
	)


## O que fica em volta da porta de uma casa e nas janelas dela, numa malha só. `door` é o
## pé da porta, por fora; `place` a loja dela (SIGNS), ou "".
static func doorstep(house: Node3D, door: Vector3, place: String, seed_value: int) -> void:
	if not LOOK.trinkets:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 5
	var shape := PropMesh.new(seed_value)
	# O degrau de lajes e os vasos dos dois lados.
	for slab: Array in [[Vector3(0.95, 0.07, 0.5), Vector3(0.0, 0.035, 0.28)], [Vector3(0.6, 0.05, 0.34), Vector3(-0.12, 0.025, 0.72)]]:
		shape.box(slab[0], door + slab[1], Color("a79cae"), PropMesh.MATTE, Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), 0.03)
	for side: float in [-1.0, 1.0]:
		_pot(shape, door + Vector3(side * 0.8, 0.0, 0.26), rng.randf_range(0.85, 1.15), CLAY[rng.randi() % CLAY.size()], rng)
	# A ferradura em cima da porta e o braço do lampião.
	for index in range(7):
		var a := deg_to_rad(lerpf(-235.0, 55.0, index / 7.0))
		var b := deg_to_rad(lerpf(-235.0, 55.0, (index + 1) / 7.0))
		var middle := door + Vector3(0.0, 2.62, -0.09)
		shape.rod(middle + Vector3(cos(a), -sin(a), 0.0) * 0.09, middle + Vector3(cos(b), -sin(b), 0.0) * 0.09, 0.017, Color("8f8a98"), PropMesh.METAL, 5)
	shape.rod(door + Vector3(1.0, 2.7, -0.15), door + Vector3(1.0, 2.7, 0.42), 0.02, IRON, PropMesh.METAL)
	shape.rod(door + Vector3(1.0, 2.4, -0.13), door + Vector3(1.0, 2.7, 0.3), 0.014, IRON, PropMesh.METAL)
	shape.rod(door + Vector3(1.0, 2.62, 0.35), door + Vector3(1.0, 2.71, 0.35), 0.008, IRON, PropMesh.METAL, 4)
	for spot: Transform3D in house.get_meta("windows", []):
		if rng.randf() < 0.65:
			_window_box(shape, spot, rng)
	if SIGNS.has(place):
		_sign(house, shape, door + Vector3(-1.0, 2.62, 0.05), SIGNS[place])
	PropMesh.show(house, shape.commit(), Vector3.ZERO, 0.0, true, LOOK.trinket_distance).name = "Trinkets"


static func _pot(shape: PropMesh, spot: Vector3, size: float, clay: Color, rng: RandomNumberGenerator) -> void:
	var profile := PackedVector2Array()
	for point: Vector2 in [Vector2(0.001, 0.0), Vector2(0.1, 0.0), Vector2(0.16, 0.14), Vector2(0.15, 0.24), Vector2(0.18, 0.25), Vector2(0.18, 0.3), Vector2(0.14, 0.3), Vector2(0.13, 0.26), Vector2(0.001, 0.26)]:
		profile.append(point * size)
	shape.lathe(profile, spot, clay, PropMesh.MATTE, 12)
	_bouquet(shape, spot + Vector3(0.0, 0.3 * size, 0.0), Vector2(0.15, 0.15) * size, 9, rng)


## Um punhado de folhas e flores redondas em cima de `spot`.
static func _bouquet(shape: PropMesh, spot: Vector3, spread: Vector2, count: int, rng: RandomNumberGenerator) -> void:
	var petal := PETALS[rng.randi() % PETALS.size()]
	for index in range(count):
		var offset := Vector3(rng.randf_range(-1.0, 1.0) * spread.x, rng.randf_range(0.0, 0.1), rng.randf_range(-1.0, 1.0) * spread.y)
		shape.ball(Vector3(0.075, 0.06, 0.075) * rng.randf_range(0.8, 1.3), spot + offset, GREENS[rng.randi() % GREENS.size()], PropMesh.MATTE, 6)
	for index in range(count):
		var offset := Vector3(rng.randf_range(-1.1, 1.1) * spread.x, rng.randf_range(0.07, 0.2), rng.randf_range(-1.1, 1.1) * spread.y)
		var size := rng.randf_range(0.026, 0.042)
		shape.ball(Vector3(size, size * 0.6, size), spot + offset, petal if rng.randf() < 0.75 else PETALS[2], PropMesh.MATTE, 6)
		shape.ball(Vector3.ONE * size * 0.45, spot + offset + Vector3(0.0, size * 0.5, 0.0), Color("ffd05a"), PropMesh.MATTE, 5)


static func _window_box(shape: PropMesh, spot: Transform3D, rng: RandomNumberGenerator) -> void:
	shape.at = spot
	shape.box(Vector3(1.0, 0.17, 0.2), Vector3(0.0, 0.98, 0.17), TIMBER_LIGHT, PropMesh.MATTE, Basis.IDENTITY, 0.02)
	for side: float in [-0.36, 0.36]:
		shape.box(Vector3(0.05, 0.16, 0.16), Vector3(side, 0.84, 0.12), TIMBER, PropMesh.MATTE, Basis(Vector3.RIGHT, 0.5))
	_bouquet(shape, Vector3(0.0, 1.06, 0.17), Vector2(0.44, 0.06), 16, rng)
	# Um ramo que cai pela frente.
	for index in range(5):
		shape.ball(Vector3(0.05, 0.06, 0.03), Vector3(rng.randf_range(-0.42, 0.42), rng.randf_range(0.86, 1.0), 0.28), GREENS[rng.randi() % GREENS.size()], PropMesh.MATTE, 6)
	shape.at = Transform3D.IDENTITY


## A placa pendurada de lado, para quem vem pela rua: braço de ferro, correntes, a tábua
## pintada com moldura e o desenho da loja nas duas faces.
static func _sign(house: Node3D, shape: PropMesh, spot: Vector3, look: Array) -> void:
	shape.rod(spot, spot + Vector3(0.0, 0.0, 0.85), 0.022, IRON, PropMesh.METAL)
	shape.rod(spot + Vector3(0.0, -0.3, 0.0), spot + Vector3(0.0, 0.0, 0.45), 0.015, IRON, PropMesh.METAL)
	shape.ball(Vector3.ONE * 0.035, spot + Vector3(0.0, 0.0, 0.86), IRON, PropMesh.METAL)
	var middle := spot + Vector3(0.0, -0.36, 0.5)
	for z: float in [-0.18, 0.18]:
		shape.rod(middle + Vector3(0.0, 0.24, z), middle + Vector3(0.0, 0.36, z), 0.009, IRON, PropMesh.METAL, 4)
	shape.box(Vector3(0.045, 0.46, 0.5), middle, look[1], PropMesh.MATTE, Basis.IDENTITY, 0.02)
	for side: float in [-1.0, 1.0]:
		shape.box(Vector3(0.065, 0.05, 0.58), middle + Vector3(0.0, side * 0.24, 0.0), TIMBER_LIGHT)
		shape.box(Vector3(0.065, 0.5, 0.05), middle + Vector3(0.0, 0.0, side * 0.265), TIMBER_LIGHT)
	var drawing := StandardMaterial3D.new()
	drawing.albedo_texture = load("res://assets/ui_icons/%s.svg" % look[0])
	drawing.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	drawing.alpha_scissor_threshold = 0.4
	drawing.roughness = 0.95
	drawing.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.36
	quad.material = drawing
	for side: float in [-1.0, 1.0]:
		PropMesh.show(house, quad, middle + Vector3(side * 0.027, 0.0, 0.0), side * PI * 0.5, false, 30.0).name = "SignIcon"


## Um varal de bandeirolas de `from` a `to`, com a barriga no meio.
static func bunting(parent: Node3D, from: Vector3, to: Vector3) -> void:
	if not LOOK.trinkets or LOOK.bunting_colors.is_empty():
		return
	var length := from.distance_to(to)
	var count := int(length / 0.42)
	var along := (to - from).normalized()
	var face := along.cross(Vector3.UP).normalized()
	var point := func(amount: float) -> Vector3:
		return from.lerp(to, amount) - Vector3(0.0, 4.0 * amount * (1.0 - amount) * length * 0.07, 0.0)
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cord := PropMesh.new(3)
	for index in range(count):
		var a: Vector3 = point.call(float(index) / count)
		var b: Vector3 = point.call(float(index + 1) / count)
		cord.rod(a, b, 0.008, Color("d8c49a"), PropMesh.MATTE, 4)
		var middle := (a + b) * 0.5
		var color: Color = LOOK.bunting_colors[index % LOOK.bunting_colors.size()]
		for corner: Array in [[middle - along * 0.14, Vector2(0.0, 0.0)], [middle + along * 0.14, Vector2(1.0, 0.0)], [middle - Vector3(0.0, 0.3, 0.0), Vector2(0.5, 1.0)]]:
			cloth.set_color(color)
			cloth.set_normal(face)
			cloth.set_uv(corner[1])
			cloth.add_vertex(corner[0])
	var flags := cloth.commit()
	flags.surface_set_material(0, PaintedMaterials.bunting())
	PropMesh.show(parent, flags, Vector3.ZERO, 0.0, true, LOOK.trinket_distance * 1.4).name = "Bunting"
	PropMesh.show(parent, cord.commit(), Vector3.ZERO, 0.0, false, LOOK.trinket_distance).name = "BuntingCord"


## Cortina de duas folhas no lado de dentro de uma janela de 1 m (a parede em z = 0, a
## sala para -z).
static func curtains(parent: Node3D, top: float, height: float, z: float) -> void:
	if not LOOK.trinkets:
		return
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var columns := 10
		for column in range(columns):
			for row in range(4):
				for corner: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var u := float(column + corner[0]) / columns
					var v := float(row + corner[1]) / 4.0
					# Presa a dois terços da altura: afina ali e abre de novo.
					var width := 0.34 - 0.2 * exp(-pow((v - 0.68) / 0.22, 2.0))
					cloth.set_uv(Vector2(u * 0.5, v * 0.3))
					cloth.set_normal(Vector3(cos(u * 25.0) * 0.6, 0.0, -1.0).normalized())
					cloth.add_vertex(Vector3(side * (0.66 - u * width), top - v * height, z - 0.03 - sin(u * 25.0) * 0.022))
	var mesh := cloth.commit()
	mesh.surface_set_material(0, PaintedMaterials.cloth(LOOK.curtain_color))
	PropMesh.show(parent, mesh, Vector3.ZERO, 0.0, false, 25.0).name = "Curtains"
	var rail := PropMesh.cached("curtain_rail", func(shape: PropMesh) -> void:
		shape.rod(Vector3(-0.76, 0.0, 0.0), Vector3(0.76, 0.0, 0.0), 0.018, TIMBER)
		for side: float in [-1.0, 1.0]:
			shape.ball(Vector3.ONE * 0.035, Vector3(side * 0.77, 0.0, 0.0), TIMBER_LIGHT)
			shape.box(Vector3(0.09, 0.03, 0.05), Vector3(side * 0.56, -0.95, 0.0), Color("e8c067"))
	)
	PropMesh.show(parent, rail, Vector3(0.0, top + 0.01, z - 0.035), 0.0, false, 25.0).name = "CurtainRail"


## Ervas, alhos e pimentas pendurados de cabeça para baixo numa viga; o gancho na origem.
static func hanging_herbs(variant: int) -> ArrayMesh:
	return PropMesh.cached("herbs_%d" % (variant % 3), func(shape: PropMesh) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 91 + variant % 3
		shape.rod(Vector3.ZERO, Vector3(0.0, -0.14, 0.0), 0.008, Color("c9b48a"), PropMesh.MATTE, 4)
		if variant % 3 == 1:
			for index in range(9):
				var side := -1.0 if index % 2 == 0 else 1.0
				shape.ball(Vector3(0.04, 0.045, 0.04), Vector3(side * 0.03, -0.14 - index * 0.035, rng.randf_range(-0.02, 0.02)), Color("f0e4d2"), PropMesh.MATTE, 7)
			return
		var leaf := Color("6f9a55") if variant % 3 == 0 else Color("c9503c")
		for index in range(11):
			var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.02, 0.1)
			var tip := Vector3(way.x, -0.14 - rng.randf_range(0.16, 0.3), way.y)
			shape.rod(Vector3(0.0, -0.13, 0.0), tip, 0.006, leaf.darkened(0.25), PropMesh.MATTE, 4)
			shape.ball(Vector3(0.026, 0.055, 0.026), tip, leaf, PropMesh.MATTE, 6)
		shape.lathe(PackedVector2Array([Vector2(0.022, -0.02), Vector2(0.022, 0.02)]), Vector3(0.0, -0.15, 0.0), Color("e0c27a"), PropMesh.MATTE, 6)
	)


## Uma chama de desenho, com o pé em `spot`.
static func flame(parent: Node3D, spot: Vector3, size: Vector2) -> void:
	var quad := QuadMesh.new()
	quad.center_offset = Vector3(0.0, 0.5, 0.0)
	quad.material = PaintedMaterials.flame()
	var node := PropMesh.show(parent, quad, spot, 0.0, false, 40.0)
	node.name = "Flame"
	node.scale = Vector3(size.x, size.y, size.x)
	node.extra_cull_margin = 0.5
