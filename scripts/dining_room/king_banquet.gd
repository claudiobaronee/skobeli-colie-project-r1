class_name KingBanquet
extends RefCounted
## O Banquete do Rei, no tamanho dos modelos de comida do KayKit: uma travessa
## dourada com um assado de caça, trufas negras e folhas. É uma malha só, para
## as mordidas (Leftovers) atravessarem o prato inteiro.

## O nome em RecipeData.model.
const MODEL := "king_banquet"
## As cores, uma por coluna da textura.
const COLORS: Array[Color] = [Color("e0aa3e"), Color("a85a28"), Color("d08a48"), Color("33262b"), Color("5f9a45"), Color("f1e4ca")]

enum Tint { PLATE, ROAST, GLAZE, TRUFFLE, LEAF, BONE }

static var _mesh: ArrayMesh


static func create() -> Node3D:
	if _mesh == null:
		_mesh = _build()
	var banquet := MeshInstance3D.new()
	banquet.name = "KingBanquet"
	banquet.mesh = _mesh
	return banquet


static func _build() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A travessa fica abaixo de Leftovers.PLATE_TOP e não é mordida.
	var plate := CylinderMesh.new()
	plate.top_radius = 0.54
	plate.bottom_radius = 0.36
	plate.height = 0.09
	plate.radial_segments = 28
	_add(surface, plate, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.045, 0.0)), Tint.PLATE)
	_lump(surface, Vector3(0.0, 0.27, 0.0), Vector3(0.34, 0.21, 0.25), Tint.ROAST)
	_lump(surface, Vector3(-0.05, 0.37, 0.0), Vector3(0.23, 0.13, 0.17), Tint.GLAZE)
	var bone := CylinderMesh.new()
	bone.top_radius = 0.035
	bone.bottom_radius = 0.045
	bone.height = 0.3
	bone.radial_segments = 8
	_add(surface, bone, Transform3D(Basis(Vector3.BACK, -1.1), Vector3(0.36, 0.36, 0.0)), Tint.BONE)
	_lump(surface, Vector3(0.48, 0.45, 0.04), Vector3.ONE * 0.06, Tint.BONE)
	_lump(surface, Vector3(0.5, 0.4, -0.04), Vector3.ONE * 0.06, Tint.BONE)
	for index in range(7):
		var angle := TAU * float(index) / 7.0 + 0.45
		var spot := Vector3(cos(angle) * 0.4, 0.14, sin(angle) * 0.36)
		if index % 3 == 2:
			_lump(surface, spot, Vector3(0.13, 0.04, 0.08), Tint.LEAF)
		else:
			_lump(surface, spot, Vector3.ONE * (0.095 if index % 2 == 0 else 0.08), Tint.TRUFFLE)
	var mesh := surface.commit()
	mesh.surface_set_material(0, _material())
	return mesh


static func _lump(surface: SurfaceTool, spot: Vector3, size: Vector3, tint: int) -> void:
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 7
	_add(surface, ball, Transform3D(Basis.from_scale(size), spot), tint)


static func _add(surface: SurfaceTool, mesh: PrimitiveMesh, place: Transform3D, tint: int) -> void:
	var arrays := mesh.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var turn := place.basis.inverse().transposed()
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		surface.set_uv(Vector2((float(tint) + 0.5) / float(COLORS.size()), 0.5))
		surface.set_normal((turn * normals[index]).normalized())
		surface.add_vertex(place * points[index])


static func _material() -> StandardMaterial3D:
	var image := Image.create(COLORS.size(), 1, false, Image.FORMAT_RGB8)
	for index in range(COLORS.size()):
		image.set_pixel(index, 0, COLORS[index])
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 0.7
	return material
