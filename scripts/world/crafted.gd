class_name Crafted
extends RefCounted
## Os modelos feitos no Blender para este jogo (assets/modelos/), pelo nome do
## arquivo: as ferramentas usam o id da ToolData, os pratos o RecipeData.model
## e os itens o id do ingrediente, do minério ou da peça de armadura.
## Eles saem de tools/blender/modelos.py: para mudar um, mude o script e rode-o
## de novo.
##
## A cor vem nos vértices, com a sombra dos cantos já gravada, e o nome do
## material do arquivo diz o acabamento: fosco, metal ou brilho.

const DIR := "res://assets/modelos/"
const TOOLS := "ferramentas/"
const DISHES := "pratos/"
const ITEMS := "itens/"

static var _meshes: Dictionary = {}
static var _glow: StandardMaterial3D


static func tool(id: String) -> Node3D:
	return make(TOOLS + id)


static func dish(id: String) -> Node3D:
	return make(DISHES + id)


static func item(id: String) -> Node3D:
	return make(ITEMS + id)


static func has_item(id: String) -> bool:
	return ResourceLoader.exists(DIR + ITEMS + id + ".glb")


## Um nó com a malha dentro, para dar tamanho e giro sem mexer nela.
static func make(path: String) -> Node3D:
	var root := Node3D.new()
	root.name = path.get_file().to_pascal_case()
	var piece := MeshInstance3D.new()
	piece.name = "Mesh"
	piece.mesh = mesh(path)
	root.add_child(piece)
	return root


static func mesh(path: String) -> Mesh:
	if not _meshes.has(path):
		_meshes[path] = _load(path)
	return _meshes[path]


static func _load(path: String) -> Mesh:
	var scene := load(DIR + path + ".glb") as PackedScene
	if scene == null:
		push_error("Modelo não encontrado: " + path)
		return null
	var model := scene.instantiate()
	var found: Mesh = null
	for node in [model] + model.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D:
			found = (node as MeshInstance3D).mesh
	model.free()
	for surface in range(found.get_surface_count()):
		found.surface_set_material(surface, _finish(found.surface_get_material(surface).resource_name))
	return found


static func _finish(kind: String) -> StandardMaterial3D:
	if kind != "brilho":
		return LowPoly.material(kind == "metal")
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.vertex_color_use_as_albedo = true
		_glow.vertex_color_is_srgb = true
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.albedo_color = Color(1.15, 1.15, 1.15)
	return _glow
