class_name VillageKit
extends RefCounted
## As peças com textura do vilarejo: os modelos modulares das casas
## (Quaternius Medieval Village MegaKit), as árvores, arbustos, grama e
## pedras (Quaternius Stylized Nature MegaKit) e as texturas de chão e de
## rocha (Poly Haven), todos CC0. Monta casas de enxaimel peça por peça,
## espalha plantas em MultiMesh (em blocos, para cada bloco sumir quando sai
## da tela) e dá os materiais texturizados do chão, da rocha, da madeira e da
## pedra das peças feitas no código.

const VILLAGE_DIR := "res://assets/quaternius_village/"
const NATURE_DIR := "res://assets/quaternius_nature/"
const TEXTURE_DIR := "res://assets/polyhaven/"
const TERRAIN_SHADER := preload("res://scripts/world/terrain.gdshader")
const ROCK_SHADER := preload("res://scripts/world/triplanar_rock.gdshader")
const FOLIAGE_SHADER := preload("res://scripts/world/foliage.gdshader")
const BARK_SHADER := preload("res://shaders/stylized/bark.gdshader")
const PAINTED_SHADER := preload("res://shaders/stylized/painted_surface.gdshader")
## As cores, o vento e a grama do mundo pintado.
const STYLE: WorldStyle = preload("res://data/world_style.tres")

## O relevo das texturas de madeira, pedra e reboco (1 = o do arquivo): baixo,
## para as casas combinarem com os bonecos lisos.
const SURFACE_RELIEF := 0.4
## Quão fosco: vale no lugar do mapa de aspereza do kit, que deixava o reboco e a
## madeira com brilho de plástico.
const SURFACE_ROUGHNESS := 0.96

## Cada módulo de parede tem 2 m de largura e 3,12 m de altura.
const MODULE := 2.0
const STOREY := 3.12
## Tamanho dos blocos das MultiMesh espalhadas.
const CHUNK := 16.0

## Os telhados por largura (em metros): a altura da cumeeira e onde fica o
## beiral (x e y), para a chaminé sair do telhado na altura certa.
const CROWN := "Crown"
const ROOF_SHAPE := {4: [3.73, 2.76, -0.52], 6: [4.89, 4.12, -0.78], 8: [6.0, 4.98, -0.78]}

static var _scenes := {}
static var _parts := {}
static var _materials := {}


## Um modelo do kit do vilarejo, pelo nome do arquivo (sem extensão).
static func village(piece: String) -> Node3D:
	return _instance(VILLAGE_DIR + piece + ".gltf")


## Um modelo do kit da natureza.
static func nature(piece: String) -> Node3D:
	var model := _instance(NATURE_DIR + piece + ".gltf")
	if piece.begins_with("CommonTree") and STYLE.crown_distance > 0.0:
		_add_crown(model, piece)
	return model


## A segunda camada da copa: as mesmas folhas, giradas em volta do tronco, para a
## copa ficar cheia. Só de perto, e sem sombra própria.
static func _add_crown(model: Node3D, piece: String) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var leaves := (node as MeshInstance3D).mesh
		if leaves == null:
			continue
		for surface in range(leaves.get_surface_count()):
			var material := leaves.surface_get_material(surface)
			if material == null or not material.resource_name.begins_with("Leaves"):
				continue
			var key := "crown_%s" % piece
			if not _parts.has(key):
				var arrays := leaves.surface_get_arrays(surface)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var middle := _surface_bounds(leaves, surface).get_center()
				var turn := Basis(Vector3.UP, 1.9)
				for index in range(points.size()):
					points[index] = middle + turn * (points[index] - middle) * 0.96
					normals[index] = turn * normals[index]
				arrays[Mesh.ARRAY_VERTEX] = points
				arrays[Mesh.ARRAY_NORMAL] = normals
				arrays[Mesh.ARRAY_TANGENT] = null
				var mesh := ArrayMesh.new()
				mesh.resource_name = CROWN
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				mesh.surface_set_material(0, material)
				_parts[key] = mesh
			var crown := MeshInstance3D.new()
			crown.name = CROWN
			crown.mesh = _parts[key]
			_limit_crown(crown)
			node.add_child(crown)
			return


static func _limit_crown(crown: GeometryInstance3D) -> void:
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.visibility_range_end = STYLE.crown_distance
	crown.visibility_range_end_margin = 4.0
	crown.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


static func _surface_bounds(mesh: Mesh, surface: int) -> AABB:
	var points: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	return bounds


static func _instance(path: String) -> Node3D:
	if not _scenes.has(path):
		_scenes[path] = load(path)
		_stylize(_scenes[path] as PackedScene)
	var scene := _scenes[path] as PackedScene
	if scene == null:
		push_error("Could not load village asset: " + path)
		return Node3D.new()
	return scene.instantiate() as Node3D


## Ajusta, uma vez, os materiais das malhas de um modelo: folhas, grama e flores
## ganham o foliage.gdshader (pintadas, e a cor varia de uma planta para a outra), a
## casca o bark.gdshader, as peças das casas o painted_kit.gdshader e o resto fica fosco e com menos relevo.
## As malhas são divididas por todas as cópias.
static func _stylize(scene: PackedScene) -> void:
	if scene == null:
		return
	var model := scene.instantiate()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for surface in range(mesh.get_surface_count()):
			var material := mesh.surface_get_material(surface) as StandardMaterial3D
			if material == null:
				continue
			var kind := material.resource_name
			if kind.begins_with("Leaves") or kind.begins_with("Grass") or kind.begins_with("Flowers"):
				mesh.surface_set_material(surface, _foliage_material(material, _surface_bounds(mesh, surface)))
			elif kind.begins_with("Bark"):
				mesh.surface_set_material(surface, _bark_material(material))
			elif PaintedMaterials.house_part(material) != null:
				mesh.surface_set_material(surface, PaintedMaterials.house_part(material))
			elif not kind.begins_with("MI_Metal") and not kind.begins_with("MI_WindowGlass"):
				material.normal_scale = SURFACE_RELIEF
				material.roughness_texture = null
				material.roughness = SURFACE_ROUGHNESS
				material.metallic = 0.0
				material.metallic_specular = 0.2
	model.free()


## `bounds` é onde estas folhas ficam no modelo: o gradiente vai do pé ao alto dele.
static func _foliage_material(source: StandardMaterial3D, bounds: AABB) -> ShaderMaterial:
	var key := "foliage_%s_%s" % [source.resource_name, bounds]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.resource_name = source.resource_name
		material.shader = FOLIAGE_SHADER
		material.set_shader_parameter("albedo_texture", source.albedo_texture)
		material.set_shader_parameter("albedo_color", source.albedo_color)
		material.set_shader_parameter("use_vertex_color", source.vertex_color_use_as_albedo)
		material.set_shader_parameter("scissor", source.alpha_scissor_threshold if source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.0)
		_paint_foliage(material, source.resource_name, bounds)
		_materials[key] = material
	return _materials[key]


## As cores pintadas e o vento de cada tipo de folha, pelo nome do material do kit.
static func _paint_foliage(material: ShaderMaterial, kind: String, bounds: AABB) -> void:
	STYLE.apply(material)
	var tree := bounds.position.y > 1.0 and not kind.begins_with("Flowers")
	var colors := [STYLE.meadow_deep, STYLE.meadow_fresh]
	if kind.begins_with("Leaves_Pine"):
		colors = [STYLE.pine_shade, STYLE.pine_light]
	elif kind.begins_with("Leaves_Twisted"):
		colors = [STYLE.blossom_shade, STYLE.blossom_light]
	elif kind.begins_with("Leaves"):
		colors = [STYLE.tree_shade, STYLE.tree_light]
	var paint := STYLE.leaf_paint
	if kind.begins_with("Flowers"):
		paint = 0.0
	elif kind.begins_with("Grass"):
		paint *= 0.75
	var puffy := kind.begins_with("Leaves_") and not kind.begins_with("Leaves_Pine")
	for entry: Array in [
		["shade_color", colors[0]], ["light_color", colors[1]], ["paint", paint],
		["accent_color", STYLE.accent_light], ["accent_chance", STYLE.accent_chance if tree and kind.begins_with("Leaves_NormalTree") else 0.0],
		["span", Vector2(bounds.position.y, bounds.end.y)], ["middle", bounds.get_center() - Vector3(0.0, bounds.size.y * 0.2, 0.0)],
		["puff", STYLE.leaf_puff if puffy else (STYLE.leaf_puff * 0.4 if tree else 0.0)], ["is_tree", tree],
		["flutter", 0.02 if tree else 0.01],
	]:
		material.set_shader_parameter(entry[0], entry[1])


static func _bark_material(source: StandardMaterial3D) -> ShaderMaterial:
	var key := "bark_%s" % source.resource_name
	if not _materials.has(key):
		var material := STYLE.apply(ShaderMaterial.new())
		material.resource_name = source.resource_name
		material.shader = BARK_SHADER
		material.set_shader_parameter("albedo_texture", source.albedo_texture)
		material.set_shader_parameter("normal_texture", source.normal_texture)
		material.set_shader_parameter("detail", 0.2 + STYLE.photo_detail * 0.8)
		_materials[key] = material
	return _materials[key]


## Troca o material de todas as malhas do modelo.
static func override(model: Node, material: Material) -> Node:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = material
	return model


static func place(parent: Node3D, model: Node3D, spot: Vector3, yaw := 0.0, size: Variant = 1.0) -> Node3D:
	model.position = spot
	model.rotation.y = yaw
	model.scale = size if size is Vector3 else Vector3.ONE * float(size)
	parent.add_child(model)
	return model


# --- Casas ------------------------------------------------------------------------

## Uma casa de enxaimel montada com os módulos do kit: `modules` é a largura
## (x) e o fundo (z) em módulos de 2 m, a frente (+z) tem a empena com a porta,
## `storeys` andares (1 ou 2) e `brick` troca o térreo de reboco por tijolo.
## Devolve a casa; o ponto da porta (por fora, no chão) fica em
## `house.get_meta("door")`, no espaço da casa.
static func house(parent: Node3D, center: Vector3, yaw: float, modules: Vector2i, storeys: int, brick: bool, seed_value: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var root := Node3D.new()
	root.name = "House"
	# As janelas largas (VillageDressing põe floreiras em algumas).
	root.set_meta("windows", [])
	root.position = center
	root.rotation.y = yaw
	parent.add_child(root)
	var half := Vector2(modules) * MODULE * 0.5
	var door_index := modules.x / 2 if modules.x % 2 == 1 else 0
	var door_x := -half.x + MODULE * (door_index + 0.5)
	for storey in range(storeys):
		var y := STOREY * storey
		var ground_floor := storey == 0
		# [centro da parede, giro, quantos módulos, é a frente]
		var sides := [
			[Vector3(0.0, y, half.y), 0.0, modules.x, true],
			[Vector3(0.0, y, -half.y), PI, modules.x, false],
			[Vector3(half.x, y, 0.0), PI * 0.5, modules.y, false],
			[Vector3(-half.x, y, 0.0), -PI * 0.5, modules.y, false],
		]
		for side in sides:
			var basis := Basis(Vector3.UP, side[1])
			var count: int = side[2]
			for i in range(count):
				var offset := (float(i) - float(count - 1) * 0.5) * MODULE
				var spot: Vector3 = side[0] + basis * Vector3(offset, 0.0, 0.0)
				var is_door: bool = side[3] and ground_floor and i == (door_index if side[1] == 0.0 else -1)
				_wall_module(root, spot, side[1], ground_floor, brick, is_door, rng)
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var post := "Corner_Exterior_Brick" if ground_floor and brick else "Corner_Exterior_Wood"
			place(root, village(post), Vector3(corner.x * half.x, y, corner.y * half.y), atan2(corner.x, corner.y) - PI * 0.25)
	var top := STOREY * storeys
	var span := modules.x * 2
	var roof_name := "Roof_RoundTiles_%dx%d" % [span, modules.y * 2]
	place(root, village(roof_name), Vector3(0.0, top, 0.0))
	place(root, village("Roof_Front_Brick%d" % span), Vector3(0.0, top, half.y))
	place(root, village("Roof_Front_Brick%d" % span), Vector3(0.0, top, -half.y), PI)
	# A chaminé sai do telhado num dos lados, perto do fundo.
	var shape: Array = ROOF_SHAPE[span]
	var chimney_x := half.x * 0.45 * (1.0 if seed_value % 2 == 0 else -1.0)
	var roof_y := top + lerpf(shape[0], shape[2], absf(chimney_x) / shape[1])
	place(root, village("Prop_Chimney" if seed_value % 3 != 0 else "Prop_Chimney2"), Vector3(chimney_x, roof_y - 1.1, -half.y * 0.45))
	glow_windows(root)
	PaintedMaterials.paint_house(root, seed_value / 7)
	VillageDressing.warm_inside(root, Vector3(half.x * 2.0 - 0.7, top - 0.1, half.y * 2.0 - 0.7))
	VillageDressing.smoke(root, Vector3(chimney_x, roof_y + 2.0, -half.y * 0.45))
	root.set_meta("door", Vector3(door_x, 0.0, half.y))
	_collider(root, Vector3(half.x * 2.0 + 0.3, top + 1.0, half.y * 2.0 + 0.3), Vector3(0.0, (top + 1.0) * 0.5, 0.0))
	return root


## Um módulo de parede: com a porta, com janela (e às vezes venezianas
## abertas) ou liso, de reboco, de reboco com vigas em grade ou de tijolo.
static func _wall_module(root: Node3D, spot: Vector3, yaw: float, ground_floor: bool, brick: bool, is_door: bool, rng: RandomNumberGenerator) -> void:
	var material := "UnevenBrick" if ground_floor and brick else "Plaster"
	if is_door:
		place(root, village("Wall_%s_Door_Round" % material), spot, yaw)
		var basis := Basis(Vector3.UP, yaw)
		place(root, village("Door_4_Round"), spot + basis * Vector3(-0.53, 0.0, 0.0), yaw)
		return
	var roll := rng.randf()
	if roll < 0.5:
		var round := rng.randf() < 0.5 or material == "UnevenBrick"
		var thin := not ground_floor and rng.randf() < 0.5
		var kind := "Thin_Round" if thin else ("Wide_Round" if round else "Wide_Flat")
		place(root, village("Wall_%s_Window_%s" % [material, kind]), spot, yaw)
		place(root, village("Window_%s1" % kind), spot, yaw)
		if not thin:
			(root.get_meta("windows") as Array).append(Transform3D(Basis(Vector3.UP, yaw), spot))
		if rng.randf() < 0.45:
			place(root, village("WindowShutters_%s_Open" % kind), spot, yaw)
		return
	var plain := "Wall_UnevenBrick_Straight"
	if material == "Plaster":
		plain = "Wall_Plaster_Straight_Base" if ground_floor else ("Wall_Plaster_WoodGrid" if roll < 0.8 else "Wall_Plaster_Straight")
	place(root, village(plain), spot, yaw)


## Acende o vidro das janelas (o material MI_WindowGlass dos modelos).
static func glow_windows(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		if instance.mesh == null:
			continue
		for surface in range(instance.mesh.get_surface_count()):
			var material := instance.mesh.surface_get_material(surface)
			if material != null and material.resource_name.begins_with("MI_WindowGlass"):
				instance.set_surface_override_material(surface, window_material())


static func window_material() -> Material:
	return PaintedMaterials.window()


static func _collider(parent: Node3D, size: Vector3, spot: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.collision_mask = 0
	body.position = spot
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)


# --- Plantas e pedras espalhadas ---------------------------------------------------

## As malhas de um modelo da natureza: [malha, transformação dentro do modelo].
static func parts(piece: String) -> Array:
	if _parts.has(piece):
		return _parts[piece]
	var model := nature(piece)
	var found: Array = []
	_collect_parts(model, Transform3D.IDENTITY, found)
	model.free()
	_parts[piece] = found
	return found


static func _collect_parts(node: Node, transform: Transform3D, found: Array) -> void:
	var here := transform
	if node is Node3D:
		here = transform * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		found.append([(node as MeshInstance3D).mesh, here])
	for child in node.get_children():
		_collect_parts(child, here, found)


## Espalha `transforms` do modelo `piece` em MultiMesh, uma por bloco de
## CHUNK metros, para o que está fora da tela não ser desenhado.
## `fade_end` (> 0) some com a distância, para a grama não pesar; `material`
## troca o material do modelo (as pedras usam a rocha com textura). Cada planta
## ganha uma cor própria (instance_color) e, no mato que some, uma altura própria.
static func scatter(parent: Node3D, piece: String, transforms: Array[Transform3D], shadows: bool, fade_end := 0.0, material: Material = null) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(piece)
	var chunks := {}
	for transform in transforms:
		var key := Vector2i(floori(transform.origin.x / CHUNK), floori(transform.origin.z / CHUNK))
		if not chunks.has(key):
			chunks[key] = []
		(chunks[key] as Array).append(transform)
	for key in chunks:
		var list: Array = chunks[key]
		var colors: Array[Color] = []
		for i in range(list.size()):
			colors.append(_plant_color(rng))
			if fade_end > 0.0:
				list[i] = (list[i] as Transform3D).scaled_local(Vector3(1.0, rng.randf_range(0.8, 1.25), 1.0))
		for part in parts(piece):
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.use_colors = true
			multi.mesh = part[0]
			multi.instance_count = list.size()
			for i in range(list.size()):
				multi.set_instance_transform(i, (list[i] as Transform3D) * (part[1] as Transform3D))
				multi.set_instance_color(i, colors[i])
			var instance := MultiMeshInstance3D.new()
			instance.name = piece
			instance.multimesh = multi
			instance.material_override = material
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if (part[0] as Mesh).resource_name == CROWN:
				_limit_crown(instance)
			elif fade_end > 0.0:
				instance.visibility_range_end = fade_end
				instance.visibility_range_end_margin = 4.0
				instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			parent.add_child(instance)


## A cor de uma planta (multiplica a do modelo): mais clara ou mais escura, um
## pouco mais amarela ou mais azulada, e de vez em quando seca.
static func _plant_color(rng: RandomNumberGenerator) -> Color:
	var light := rng.randf_range(0.82, 1.15)
	var warm := rng.randf_range(-0.1, 0.1)
	if rng.randf() < 0.08:
		warm = 0.28
	return Color(light * (1.0 + warm), light, light * (1.0 - warm))


# --- Materiais ----------------------------------------------------------------------

static func texture(name: String) -> Texture2D:
	return load(TEXTURE_DIR + name + ".jpg") as Texture2D


## O chão do vilarejo (ver terrain.gdshader). `mask` pinta caminhos, praça e
## horta no retângulo `mask_rect`; fora de `village_rect` vira chão de floresta.
static func terrain_material(mask: Texture2D, mask_rect: Rect2, village_rect: Rect2) -> ShaderMaterial:
	var material := STYLE.apply(ShaderMaterial.new())
	material.shader = TERRAIN_SHADER
	material.set_shader_parameter("photo_detail", STYLE.photo_detail)
	material.set_shader_parameter("grass_albedo", texture("leafy_grass_diff"))
	material.set_shader_parameter("grass_normal", texture("leafy_grass_nor_gl"))
	material.set_shader_parameter("soil_albedo", texture("forest_floor_diff"))
	material.set_shader_parameter("soil_normal", texture("forest_floor_nor_gl"))
	material.set_shader_parameter("dirt_albedo", texture("dirt_floor_diff"))
	material.set_shader_parameter("dirt_normal", texture("dirt_floor_nor_gl"))
	material.set_shader_parameter("cobble_albedo", texture("cobblestone_floor_001_diff"))
	material.set_shader_parameter("cobble_normal", texture("cobblestone_floor_001_nor_gl"))
	material.set_shader_parameter("blend_noise", noise_texture())
	material.set_shader_parameter("paint_mask", mask)
	material.set_shader_parameter("mask_rect", Vector4(mask_rect.position.x, mask_rect.position.y, mask_rect.size.x, mask_rect.size.y))
	material.set_shader_parameter("village_rect", Vector4(village_rect.position.x, village_rect.position.y, village_rect.size.x, village_rect.size.y))
	return material


## Rocha texturizada (ver triplanar_rock.gdshader), com grama por cima quando
## `grass` > 0. `tint` escurece ou esquenta a pedra; `painted` a deixa pintada à mão,
## como o vilarejo (a masmorra fica com a rocha da foto).
static func rock_material(grass := 0.0, tint := Color.WHITE, cull := BaseMaterial3D.CULL_BACK, painted := true) -> ShaderMaterial:
	var key := "rock_%s_%s_%d_%s" % [grass, tint.to_html(), cull, painted]
	if _materials.has(key):
		return _materials[key]
	var material := ShaderMaterial.new()
	material.shader = ROCK_SHADER
	if cull == BaseMaterial3D.CULL_DISABLED:
		material.shader = _double_sided_rock()
	material.set_shader_parameter("rock_albedo", texture("rock_face_03_diff"))
	material.set_shader_parameter("rock_normal", texture("rock_face_03_nor_gl"))
	material.set_shader_parameter("grass_albedo", texture("leafy_grass_diff"))
	material.set_shader_parameter("grass_amount", grass)
	material.set_shader_parameter("rock_tint", Vector3(tint.r, tint.g, tint.b))
	if painted:
		STYLE.apply(material)
		material.set_shader_parameter("painted", 1.0 - STYLE.photo_detail * 0.7)
	_materials[key] = material
	return material


static func _double_sided_rock() -> Shader:
	if not _materials.has("rock_shader_2"):
		var shader := Shader.new()
		shader.code = ROCK_SHADER.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;")
		_materials["rock_shader_2"] = shader
	return _materials["rock_shader_2"]


## Madeira ou pedra para as peças feitas no código (caixas e cilindros sem
## UV boa), pintada (painted_surface.gdshader): a textura é projetada pelos três
## eixos, no espaço do mundo.
static func surface_material(kind: String, tint := Color.WHITE) -> ShaderMaterial:
	var key := "surface_%s_%s" % [kind, tint.to_html()]
	if _materials.has(key):
		return _materials[key]
	var material := STYLE.apply(ShaderMaterial.new())
	material.shader = PAINTED_SHADER
	var maps := {
		"wood": [VILLAGE_DIR + "T_WoodTrim_BaseColor.png", VILLAGE_DIR + "T_WoodTrim_Normal.png", 0.5],
		"stone": [TEXTURE_DIR + "cobblestone_floor_001_diff.jpg", TEXTURE_DIR + "cobblestone_floor_001_nor_gl.jpg", 0.6],
		"brick": [VILLAGE_DIR + "T_UnevenBrick_BaseColor.png", VILLAGE_DIR + "T_UnevenBrick_Normal.png", 0.45],
		"plaster": [VILLAGE_DIR + "T_Plaster_BaseColor.png", VILLAGE_DIR + "T_Plaster_Normal.png", 0.35],
		"roof": [VILLAGE_DIR + "T_RoundTiles_BaseColor.png", VILLAGE_DIR + "T_RoundTiles_Normal.png", 0.5],
	}
	var map: Array = maps[kind]
	material.set_shader_parameter("albedo_texture", load(map[0]))
	material.set_shader_parameter("normal_texture", load(map[1]))
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("gain", 1.7 if kind == "wood" else 1.15)
	material.set_shader_parameter("wash", 0.35 if kind == "wood" else 0.1)
	material.set_shader_parameter("tile", float(map[2]))
	material.set_shader_parameter("relief", SURFACE_RELIEF)
	# As texturas do kit já são pintadas: perdem menos que as fotos.
	material.set_shader_parameter("detail", 0.45 + STYLE.photo_detail * 0.55)
	_materials[key] = material
	return material


static func noise_texture() -> Texture2D:
	return WorldStyle.noise()
