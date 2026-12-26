class_name ArmorLook
extends RefCounted
## Veste o boneco do garçom (o Knight do KayKit Adventurers) com a armadura
## escolhida. Os personagens KayKit dividem o mesmo esqueleto, então uma parte
## do corpo de um (o elmo do Knight, o gorro do Bárbaro, o capuz do Ladino)
## serve no outro: a malha é copiada para dentro do Skeleton3D do garçom.
##
## Sem armadura o garçom fica de roupa simples: a cabeça dele com a camisa, os
## braços e as botas do Ranger. Cada peça vestida cobre uma dessas partes
## (head, body, arms, legs) ou soma uma malha por cima (elmo, capa). O escudo
## é montado com formas simples, nas costas na taverna e no braço esquerdo
## na masmorra.

const CHARACTER_DIR := "res://assets/kaykit_customers/characters/"
## A roupa de baixo, por parte do corpo.
const BASE_PARTS := {
	"head": ["Knight/Knight_Head"],
	"body": ["Ranger/Ranger_Body"],
	"arms": ["Ranger/Ranger_ArmLeft", "Ranger/Ranger_ArmRight"],
	"legs": ["Ranger/Ranger_LegLeft", "Ranger/Ranger_LegRight"],
}
const PART_META := "armor_part"
## Onde a coroa fica na cabeça do garçom, a partir do osso dela.
const CROWN_SPOT := Vector3(0.0, 0.85, -0.02)
const CROWN_SCALE := 1.05

## "Personagem/Malha" -> {mesh, skin, materials}, lido uma vez de cada personagem.
static var _meshes: Dictionary = {}


## Troca a roupa do modelo pelas peças. `shield_in_hand` põe o escudo no braço
## esquerdo; senão ele vai nas costas. As malhas novas herdam as camadas de
## render e a sombra das que o modelo já tinha (a primeira pessoa esconde o corpo).
static func apply(model: Node3D, pieces: Array[ArmorData], shield_in_hand := false) -> void:
	var skeleton := _skeleton(model)
	if skeleton == null:
		return
	var layers := 1
	var shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for child in skeleton.get_children():
		if child.has_meta(PART_META):
			skeleton.remove_child(child)
			child.queue_free()
		elif child is MeshInstance3D:
			layers = (child as MeshInstance3D).layers
			shadow = (child as MeshInstance3D).cast_shadow
			(child as MeshInstance3D).visible = false
	var covered: Array[String] = []
	var extra: Array[String] = []
	var shield: ArmorData = null
	var tints := {}
	var crowned := false
	for piece in pieces:
		if piece == null:
			continue
		if piece.slot == ArmorData.Slot.SHIELD:
			shield = piece
			continue
		crowned = crowned or piece.crown
		for path in piece.parts:
			tints[path] = piece.tint
		covered.append_array(piece.hides)
		extra.append_array(piece.parts)
	var wanted: Array[String] = []
	for part in BASE_PARTS:
		if not covered.has(part):
			for path in BASE_PARTS[part]:
				wanted.append(path)
	wanted.append_array(extra)
	for path in wanted:
		var mesh := copy_mesh(path)
		if mesh == null:
			continue
		if tints.get(path, Color.WHITE) != Color.WHITE:
			_tint(mesh, tints[path])
		mesh.layers = layers
		mesh.cast_shadow = shadow
		mesh.set_meta(PART_META, true)
		skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")
	if crowned:
		var head := BoneAttachment3D.new()
		head.name = "CrownHolder"
		head.bone_name = "head"
		head.set_meta(PART_META, true)
		skeleton.add_child(head)
		var crown := KingDressing.crown()
		crown.position = CROWN_SPOT
		crown.scale = Vector3.ONE * CROWN_SCALE
		head.add_child(crown)
		for node in crown.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).layers = layers
			(node as MeshInstance3D).cast_shadow = shadow
	if shield != null:
		var holder := BoneAttachment3D.new()
		holder.name = "ShieldHolder"
		holder.bone_name = "handslot.l" if shield_in_hand else "chest"
		holder.set_meta(PART_META, true)
		skeleton.add_child(holder)
		var shield_model := make_shield(shield)
		shield_model.scale = Vector3.ONE / maxf(model.scale.x, 0.01)
		if shield_in_hand:
			# Na mão esquerda, de frente para onde ele olha quando ergue o braço.
			shield_model.position = Vector3(-0.03, 0.0, 0.02) / maxf(model.scale.x, 0.01)
		else:
			# Pendurado nas costas, um pouco inclinado.
			shield_model.position = Vector3(0.0, 0.1, -0.2) / maxf(model.scale.x, 0.01)
			shield_model.rotation_degrees = Vector3(0.0, 180.0, 8.0)
		holder.add_child(shield_model)
		for node in shield_model.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).layers = layers
			(node as MeshInstance3D).cast_shadow = shadow


## Um escudo de formas simples, de frente para +z: redondo de tábuas com
## aro e umbo, ou o de cavaleiro (mais alto, com a faixa vermelha).
static func make_shield(piece: ArmorData) -> Node3D:
	var shield := Node3D.new()
	shield.name = "Shield"
	# O avesso, que o jogador vê ao segurar: tábuas de madeira.
	var wood := _material(Color("7a5030"), 0.9)
	var gap := _material(Color("4a2f1c"), 0.9)
	var face := _material(piece.shield_color, 0.85)
	var trim := _material(piece.shield_trim, 0.5)
	if piece.shield_round:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.26
		disc.bottom_radius = 0.26
		disc.height = 0.04
		disc.radial_segments = 20
		_part(shield, disc, face, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
		var rim := TorusMesh.new()
		rim.inner_radius = 0.245
		rim.outer_radius = 0.285
		rim.rings = 20
		_part(shield, rim, trim, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
		var boss := SphereMesh.new()
		boss.radius = 0.07
		boss.height = 0.08
		_part(shield, boss, trim, Vector3(0.0, 0.0, 0.025), Vector3.ZERO)
		var back := CylinderMesh.new()
		back.top_radius = 0.245
		back.bottom_radius = 0.245
		back.height = 0.01
		back.radial_segments = 20
		_part(shield, back, wood, Vector3(0.0, 0.0, -0.022), Vector3(90.0, 0.0, 0.0))
		for offset in [-0.12, 0.0, 0.12]:
			var seam := BoxMesh.new()
			seam.size = Vector3(0.008, 0.42, 0.004)
			_part(shield, seam, gap, Vector3(offset, 0.0, -0.028), Vector3.ZERO)
		for offset in [-0.12, 0.0, 0.12]:
			var plank := BoxMesh.new()
			plank.size = Vector3(0.012, 0.46, 0.012)
			_part(shield, plank, _material(piece.shield_color.darkened(0.3), 0.9), Vector3(offset + 0.06, 0.0, 0.022), Vector3.ZERO)
	else:
		var top := BoxMesh.new()
		top.size = Vector3(0.44, 0.34, 0.05)
		_part(shield, top, face, Vector3(0.0, 0.08, 0.0), Vector3.ZERO)
		var point := PrismMesh.new()
		point.size = Vector3(0.44, 0.26, 0.05)
		_part(shield, point, face, Vector3(0.0, -0.22, 0.0), Vector3(0.0, 0.0, 180.0))
		var back := BoxMesh.new()
		back.size = Vector3(0.4, 0.31, 0.01)
		_part(shield, back, wood, Vector3(0.0, 0.075, -0.028), Vector3.ZERO)
		var back_point := PrismMesh.new()
		back_point.size = Vector3(0.4, 0.23, 0.01)
		_part(shield, back_point, wood, Vector3(0.0, -0.195, -0.028), Vector3(0.0, 0.0, 180.0))
		for offset in [-0.1, 0.0, 0.1]:
			var seam := BoxMesh.new()
			seam.size = Vector3(0.008, 0.31 if offset != 0.0 else 0.5, 0.004)
			_part(shield, seam, gap, Vector3(offset, 0.075 if offset != 0.0 else -0.02, -0.034), Vector3.ZERO)
		var band := BoxMesh.new()
		band.size = Vector3(0.1, 0.5, 0.012)
		_part(shield, band, trim, Vector3(0.0, -0.02, 0.03), Vector3.ZERO)
		var bar := BoxMesh.new()
		bar.size = Vector3(0.44, 0.08, 0.012)
		_part(shield, bar, trim, Vector3(0.0, 0.1, 0.03), Vector3.ZERO)
	return shield


static func _part(parent: Node3D, mesh: Mesh, material: Material, position: Vector3, rotation_degrees: Vector3) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation_degrees = rotation_degrees
	parent.add_child(instance)


## Tinge uma malha copiada (a textura dela vezes `color`).
static func _tint(mesh: MeshInstance3D, color: Color) -> void:
	for index in range(mesh.mesh.get_surface_count()):
		var source := mesh.get_active_material(index) as StandardMaterial3D
		if source == null:
			continue
		var material := source.duplicate() as StandardMaterial3D
		material.albedo_color = source.albedo_color * color
		mesh.set_surface_override_material(index, material)


static func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material


static func _skeleton(model: Node) -> Skeleton3D:
	var found := model.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


## Uma cópia da malha "Personagem/Malha", com a pele (skin) dela, pronta para
## entrar em outro Skeleton3D do mesmo rig.
static func copy_mesh(path: String) -> MeshInstance3D:
	var split := path.split("/")
	if split.size() != 2:
		return null
	if not _meshes.has(path):
		_read_character(split[0])
	var entry: Dictionary = _meshes.get(path, {})
	if entry.is_empty():
		push_error("Malha não encontrada: " + path)
		return null
	var copy := MeshInstance3D.new()
	# Outro nome que o da malha original (que fica escondida no mesmo esqueleto).
	copy.name = "Vestido_" + split[1]
	copy.mesh = entry.mesh
	copy.skin = entry.skin
	var materials: Array = entry.materials
	for index in range(materials.size()):
		copy.set_surface_override_material(index, materials[index])
	copy.material_override = entry.override
	return copy


## Guarda as malhas de um personagem e solta a cena (nada fica instanciado).
static func _read_character(character: String) -> void:
	var scene := load(CHARACTER_DIR + character + ".glb") as PackedScene
	if scene == null:
		push_error("Personagem não encontrado: " + character)
		return
	var source := scene.instantiate()
	for node in source.find_children("*", "MeshInstance3D", true, false):
		var original := node as MeshInstance3D
		var materials: Array = []
		for index in range(original.get_surface_override_material_count()):
			materials.append(original.get_surface_override_material(index))
		_meshes[character + "/" + String(original.name)] = {
			"mesh": original.mesh, "skin": original.skin, "materials": materials, "override": original.material_override,
		}
	source.free()
