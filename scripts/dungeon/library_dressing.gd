class_name LibraryDressing
extends RefCounted
## As peças da Biblioteca afundada (nível 5 da masmorra), montadas com caixas:
## livros, estantes cheias, estantes caídas e livros que boiam nas poças.
## Cada peça é uma malha só, com as cores nos vértices, e as malhas ficam
## guardadas, para uma sala cheia de livros não pesar.

const WOOD := Color("5a3820")
const WOOD_DARK := Color("3f2615")
const PAPER := Color("e4d5ae")
const COVERS: Array[Color] = [Color("7a2430"), Color("2f4a63"), Color("3d5a34"), Color("8a6424"), Color("4b2f57"), Color("6a4a30")]
## A estante em pé: largura, altura e fundo. Caída de lado, o comprimento é a
## altura dela, e a altura é a largura.
const CASE := Vector3(1.4, 2.1, 0.42)
const CASE_VARIANTS := 3
const WATER := Color("1d5a5c")
const BOARD := 0.05
## As estantes caídas, que os mobs contornam (SkeletonEnemy).
const SHELF_GROUP := "fallen_bookcase"

static var _material: StandardMaterial3D
static var _water: StandardMaterial3D
static var _books: Array[ArrayMesh] = []
static var _cases: Array[ArrayMesh] = []
static var _fallen: Array[ArrayMesh] = []


static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.9
	return _material


## Um livro deitado, com a base na origem.
static func book_mesh(variant: int) -> ArrayMesh:
	if _books.is_empty():
		for cover in COVERS:
			var surface := _begin()
			_book(surface, Transform3D.IDENTITY, Vector3(0.34, 0.09, 0.46), cover)
			_books.append(_finish(surface))
	return _books[absi(variant) % _books.size()]


## Uma estante em pé, encostada na parede (o fundo fica em z = 0 e a frente
## para +z), com a base na origem.
static func bookcase_mesh(variant: int) -> ArrayMesh:
	if _cases.is_empty():
		for index in range(CASE_VARIANTS):
			_cases.append(_build_case(index * 37 + 5, 0.9))
	return _cases[absi(variant) % _cases.size()]


## A mesma estante quase vazia, para as caídas: os livros estão pelo chão.
static func fallen_mesh(variant: int) -> ArrayMesh:
	if _fallen.is_empty():
		for index in range(CASE_VARIANTS):
			_fallen.append(_build_case(index * 53 + 11, 0.4))
	return _fallen[absi(variant) % _fallen.size()]


static func piece(parent: Node3D, mesh: Mesh, spot: Vector3, rotation := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material()
	node.position = spot
	node.rotation = rotation
	parent.add_child(node)
	return node


## Uma estante caída de lado, com o meio dela em `spot`, e o corpo que segura
## o explorador, os mobs e os tiros. Devolve o corpo.
static func fallen_bookcase(parent: Node3D, spot: Vector3, yaw: float, variant: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "FallenBookcase"
	body.add_to_group(SHELF_GROUP)
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.collision_mask = 0
	body.position = spot
	body.rotation.y = yaw
	parent.add_child(body)
	# Deitada: o que era altura vira comprimento (x).
	piece(body, fallen_mesh(variant), Vector3(CASE.y * 0.5, CASE.x * 0.5, -CASE.z * 0.5), Vector3(0.0, 0.0, PI * 0.5))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(CASE.y, CASE.x, CASE.z)
	shape.shape = box
	shape.position.y = CASE.x * 0.5
	body.add_child(shape)
	return body


## Uma poça de água parada: uma mancha cheia, de borda irregular que some no
## fim. Fica do tamanho da área que atrasa (DungeonFloor.in_water).
static func pool(parent: Node3D, spot: Vector3, size: Vector2, yaw: float) -> MeshInstance3D:
	if _water == null:
		_water = StandardMaterial3D.new()
		_water.vertex_color_use_as_albedo = true
		_water.vertex_color_is_srgb = true
		_water.cull_mode = BaseMaterial3D.CULL_DISABLED
		_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water.roughness = 0.05
		_water.metallic_specular = 0.9
		_water.emission_enabled = true
		_water.emission = Color(0.01, 0.05, 0.05)
	var surface := _begin()
	surface.set_normal(Vector3.UP)
	var points := 28
	var rim: Array[Vector3] = []
	for index in range(points):
		var angle := TAU * float(index) / float(points)
		var wobble := 0.8 + 0.07 * sin(angle * 3.0 + yaw * 5.0) + 0.05 * sin(angle * 5.0 + yaw * 9.0)
		rim.append(Vector3(cos(angle) * size.x * 0.5, 0.0, sin(angle) * size.y * 0.5) * wobble)
	var deep := Color(WATER, 0.9)
	var shore := Color(WATER.lightened(0.15), 0.75)
	var clear := Color(WATER, 0.0)
	for index in range(points):
		var a := rim[index]
		var b := rim[(index + 1) % points]
		for vertex: Array in [[Vector3.ZERO, deep], [a, shore], [b, shore], [a, shore], [a * 1.12, clear], [b * 1.12, clear], [a, shore], [b * 1.12, clear], [b, shore]]:
			surface.set_color(vertex[1])
			surface.add_vertex(vertex[0])
	var node := piece(parent, _finish(surface), spot, Vector3(0.0, yaw, 0.0))
	node.material_override = _water
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


static func _build_case(seed_value: int, fill: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var surface := _begin()
	var half := CASE.x * 0.5
	var middle := CASE.z * 0.5
	for side in [-1.0, 1.0]:
		_box(surface, Transform3D(Basis.IDENTITY, Vector3(side * (half - BOARD * 0.5), CASE.y * 0.5, middle)), Vector3(BOARD, CASE.y, CASE.z), WOOD)
	_box(surface, Transform3D(Basis.IDENTITY, Vector3(0.0, CASE.y * 0.5, 0.015)), Vector3(CASE.x, CASE.y, 0.03), WOOD_DARK)
	var levels := 5
	var gap := (CASE.y - BOARD) / float(levels - 1)
	for level in range(levels):
		var y := BOARD * 0.5 + gap * float(level)
		_box(surface, Transform3D(Basis.IDENTITY, Vector3(0.0, y, middle)), Vector3(CASE.x - BOARD * 2.0, BOARD, CASE.z), WOOD)
		if level == levels - 1:
			break
		var x := -half + BOARD + 0.01
		while x < half - BOARD - 0.09:
			var width := rng.randf_range(0.05, 0.09)
			if rng.randf() < fill:
				var height := rng.randf_range(0.3, 0.42)
				var tilt := rng.randf_range(0.08, 0.2) if rng.randf() < 0.12 else 0.0
				var depth := rng.randf_range(0.24, 0.32)
				_box(surface, Transform3D(Basis(Vector3.BACK, -tilt), Vector3(x + width * 0.5, y + BOARD * 0.5 + height * 0.5, 0.04 + depth * 0.5)),
						Vector3(width, height, depth), COVERS[rng.randi_range(0, COVERS.size() - 1)].darkened(rng.randf_range(0.0, 0.3)))
			x += width + 0.008
	return _finish(surface)


## Um livro: duas capas, a lombada e o miolo de papel.
static func _book(surface: SurfaceTool, at: Transform3D, size: Vector3, cover: Color) -> void:
	var leaf := 0.014
	for y in [leaf * 0.5, size.y - leaf * 0.5]:
		_box(surface, at * Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), Vector3(size.x, leaf, size.z), cover)
	_box(surface, at * Transform3D(Basis.IDENTITY, Vector3(-size.x * 0.5 + leaf * 0.5, size.y * 0.5, 0.0)), Vector3(leaf, size.y, size.z), cover)
	_box(surface, at * Transform3D(Basis.IDENTITY, Vector3(0.0, size.y * 0.5, 0.0)), Vector3(size.x - 0.04, size.y - leaf * 2.0, size.z - 0.04), PAPER)


static func _begin() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


static func _finish(surface: SurfaceTool) -> ArrayMesh:
	surface.index()
	return surface.commit()


static func _box(surface: SurfaceTool, at: Transform3D, size: Vector3, color: Color) -> void:
	for axis in range(3):
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := normal.cross(u)
			var corners: Array[Vector3] = []
			for step: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
				corners.append(at * ((normal + u * step.x + v * step.y) * size * 0.5))
			surface.set_color(color)
			surface.set_normal((at.basis * normal).normalized())
			for index in [0, 1, 2, 0, 2, 3]:
				surface.add_vertex(corners[index])
