class_name HerbPie
extends RefCounted
## A torta de ervas, no tamanho dos modelos de comida do KayKit: um pratinho
## com a torta dourada, a borda em ondas e folhas de erva por cima. É uma
## malha só, para as mordidas (Leftovers) atravessarem a torta inteira. A torta
## de amora é a mesma, com o recheio roxo.

## O nome em RecipeData.model.
const MODEL := "herb_pie"
const BERRY_MODEL := "berry_pie"
const SEGMENTS := 32
## As cores, uma por coluna da textura.
const COLORS: Array[Color] = [Color("e9e2d2"), Color("b9743a"), Color("e8b566"), Color("8aa63a"), Color("4f8a3c")]

const BERRY_COLORS: Array[Color] = [Color("e9e2d2"), Color("b9743a"), Color("e8b566"), Color("5b2a6e"), Color("8a3f9a")]

enum Tint { PLATE, SIDE, CRUST, FILLING, LEAF }

static var _meshes: Dictionary = {}


static func create(berry := false) -> Node3D:
	if not _meshes.has(berry):
		_meshes[berry] = _build(BERRY_COLORS if berry else COLORS)
	var pie := MeshInstance3D.new()
	pie.name = "BerryPie" if berry else "HerbPie"
	pie.mesh = _meshes[berry]
	return pie


static func _build(colors: Array[Color]) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# O perfil da torta, de fora para dentro: [raio, altura, cor da faixa].
	# O pratinho fica abaixo de Leftovers.PLATE_TOP e não é mordido.
	var profile := [
		[0.34, 0.0, Tint.PLATE], [0.52, 0.09, Tint.PLATE], [0.4, 0.06, Tint.PLATE],
		[0.36, 0.06, Tint.SIDE], [0.43, 0.27, Tint.SIDE], [0.46, 0.32, Tint.CRUST], [0.41, 0.37, Tint.CRUST],
		[0.36, 0.32, Tint.CRUST], [0.2, 0.37, Tint.FILLING], [0.0, 0.38, Tint.FILLING],
	]
	for ring in range(profile.size() - 1):
		for segment in range(SEGMENTS):
			var a := _point(profile[ring], ring, segment)
			var b := _point(profile[ring], ring, segment + 1)
			var c := _point(profile[ring + 1], ring + 1, segment)
			var d := _point(profile[ring + 1], ring + 1, segment + 1)
			_triangle(surface, a, c, b, profile[ring + 1][2])
			_triangle(surface, b, c, d, profile[ring + 1][2])
	# Tiras de massa cruzadas por cima do recheio.
	for offset: float in [-0.2, 0.0, 0.2]:
		var half := sqrt(0.37 * 0.37 - offset * offset)
		_strip(surface, Vector3(offset, 0.4, 0.0), Vector3(0.035, 0.0, 0.0), Vector3(0.0, 0.0, half))
		_strip(surface, Vector3(0.0, 0.415, offset), Vector3(0.0, 0.0, 0.035), Vector3(half, 0.0, 0.0))
	for index in range(3):
		var angle := TAU * float(index) / 3.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-out.z, 0.0, out.x)
		var root := Vector3(0.0, 0.44, 0.0)
		var middle := out * 0.1 + Vector3(0.0, 0.49, 0.0)
		var tip := out * 0.21 + Vector3(0.0, 0.45, 0.0)
		_triangle(surface, root, middle - side * 0.05, middle + side * 0.05, Tint.LEAF)
		_triangle(surface, middle - side * 0.05, tip, middle + side * 0.05, Tint.LEAF)
	surface.generate_normals()
	var mesh := surface.commit()
	mesh.surface_set_material(0, _material(colors))
	return mesh


static func _point(ring: Array, index: int, segment: int) -> Vector3:
	var angle := TAU * float(segment) / float(SEGMENTS)
	# A borda da massa faz ondas.
	var wave := 0.018 * sin(angle * 12.0) if index in [5, 6] else 0.0
	var radius := float(ring[0]) + wave
	return Vector3(cos(angle) * radius, float(ring[1]) + wave * 0.6, sin(angle) * radius)


static func _strip(surface: SurfaceTool, center: Vector3, across: Vector3, along: Vector3) -> void:
	var drop := Vector3(0.0, -0.06, 0.0)
	var corners: Array[Vector3] = [center - across - along + drop, center + across - along + drop, center + across, center - across, center + across + along + drop, center - across + along + drop]
	for face in [[0, 1, 2], [0, 2, 3], [3, 2, 4], [3, 4, 5]]:
		_triangle(surface, corners[face[0]], corners[face[1]], corners[face[2]], Tint.CRUST)


## Um triângulo virado para fora (para cima, ou para longe do meio).
static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: int) -> void:
	var normal := (c - a).cross(b - a)
	var middle := (a + b + c) / 3.0
	if normal.dot(Vector3(middle.x, 0.6, middle.z)) < 0.0:
		var swap := b
		b = c
		c = swap
	surface.set_smooth_group(-1)
	for vertex in [a, b, c]:
		surface.set_uv(Vector2((float(tint) + 0.5) / float(COLORS.size()), 0.5))
		surface.add_vertex(vertex)


static func _material(colors: Array[Color]) -> StandardMaterial3D:
	var image := Image.create(COLORS.size(), 1, false, Image.FORMAT_RGB8)
	for index in range(COLORS.size()):
		image.set_pixel(index, 0, colors[index])
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.8
	return material
