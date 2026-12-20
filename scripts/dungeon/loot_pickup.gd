class_name LootPickup
extends Node3D
## Algo caído no chão da masmorra: um ingrediente, uma pedra (ou minério),
## o pergaminho de uma receita ou uma peça de armadura. Pula para fora de quem o deixou, cai, e fica girando com uma
## luzinha até o explorador passar por cima.
##
## O cogumelo das cavernas é um cogumelo 3D de chapéu azul que brilha; os
## outros itens aparecem com o ícone deles, sempre virado para a câmera.

## Ingrediente (id da despensa), "receita:<id da receita>" ou
## "armadura:<id da peça>".
var item := ""
var amount := 1
## Só dá para pegar depois de cair.
var landed := false

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _time := 0.0
var _visual: Node3D

const POP_TIME := 0.45
const POP_HEIGHT := 1.0
const RECIPE_PREFIX := "receita:"
const ARMOR_PREFIX := "armadura:"
## A tocha de reserva que um esqueleto por descida carrega (DungeonRun).
const TORCH_ITEM := "tocha"


static func make(p_item: String, p_amount: int, from: Vector3, to: Vector3) -> LootPickup:
	var loot := LootPickup.new()
	loot.item = p_item
	loot.amount = p_amount
	loot._from = from
	loot._to = to
	loot.position = from
	return loot


func is_recipe() -> bool:
	return item.begins_with(RECIPE_PREFIX)


func recipe_id() -> String:
	return item.trim_prefix(RECIPE_PREFIX)


func is_armor() -> bool:
	return item.begins_with(ARMOR_PREFIX)


func armor_id() -> String:
	return item.trim_prefix(ARMOR_PREFIX)


func is_torch() -> bool:
	return item == TORCH_ITEM


func _ready() -> void:
	name = "Loot_" + item.replace(":", "_")
	_visual = Node3D.new()
	add_child(_visual)
	var glow := Color("8fb6ff")
	if item == "cogumelo_das_cavernas":
		_build_mushroom()
	elif is_armor():
		_build_armor()
		glow = Color("cfe0ff")
	elif Catalog.mineral(item) != null:
		_build_stone(Catalog.mineral(item))
		glow = Color("d8d2c8")
	else:
		var sprite := Sprite3D.new()
		sprite.texture = UiIcons.SCROLL if is_recipe() else (UiIcons.TORCH if is_torch() else UiIcons.ingredient(item))
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.pixel_size = 0.0045 if is_recipe() else 0.0034
		sprite.position.y = 0.35
		sprite.shaded = false
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_visual.add_child(sprite)
		glow = Color("ffd27a") if is_recipe() else (Color("ff9a4a") if is_torch() else Color("ffb46b"))
	var light := OmniLight3D.new()
	light.position.y = 0.5
	light.light_color = glow
	light.light_energy = 1.2 if is_recipe() else 0.7
	light.omni_range = 2.2
	add_child(light)


## Um pedaço de rocha (ou de minério, com as pintas do veio): duas pedras
## de poucas faces, uma em cima da outra.
func _build_stone(mineral: MineralData) -> void:
	var color := MineableRock.COLOR
	for i in range(2):
		var lump := SphereMesh.new()
		lump.radius = 0.16 - i * 0.05
		lump.height = lump.radius * 1.5
		lump.radial_segments = 6
		lump.rings = 3
		var piece := MeshInstance3D.new()
		piece.mesh = lump
		piece.position = Vector3(i * 0.06, 0.1 + i * 0.14, 0.0)
		piece.rotation = Vector3(0.4 * i, 0.9 * i, 0.3)
		var material := StandardMaterial3D.new()
		material.albedo_color = mineral.vein_color if i == 1 and mineral.vein_color.a > 0.0 else color.lightened(0.08 * i)
		material.roughness = 0.95
		piece.material_override = material
		_visual.add_child(piece)


## Um cogumelo de caverna: pé claro e chapéu azul que brilha um pouco.
func _build_mushroom() -> void:
	var stem := MeshInstance3D.new()
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.06
	stem_mesh.bottom_radius = 0.08
	stem_mesh.height = 0.22
	stem.mesh = stem_mesh
	stem.position.y = 0.11
	var stem_material := StandardMaterial3D.new()
	stem_material.albedo_color = Color("efe3c8")
	stem.material_override = stem_material
	_visual.add_child(stem)
	var cap := MeshInstance3D.new()
	var cap_mesh := SphereMesh.new()
	cap_mesh.radius = 0.19
	cap_mesh.height = 0.2
	cap_mesh.is_hemisphere = true
	cap.mesh = cap_mesh
	cap.position.y = 0.2
	var cap_material := StandardMaterial3D.new()
	cap_material.albedo_color = Color("4f73d1")
	cap_material.emission_enabled = true
	cap_material.emission = Color("5f8dff")
	cap_material.emission_energy_multiplier = 0.9
	cap.material_override = cap_material
	_visual.add_child(cap)
	_visual.scale = Vector3.ONE * 0.8


func _process(delta: float) -> void:
	_time += delta
	if _time < POP_TIME:
		var t := _time / POP_TIME
		position = _from.lerp(_to, t) + Vector3(0.0, sin(t * PI) * POP_HEIGHT, 0.0)
	else:
		if not landed:
			position = _to
			landed = true
		_visual.position.y = 0.08 + sin(_time * 3.0) * 0.06
	_visual.rotation.y += delta * 1.6


## A peça de armadura: o escudo de verdade, ou o ícone do espaço dela (maior
## que os ingredientes, para chamar atenção).
func _build_armor() -> void:
	var piece := Catalog.armor(armor_id())
	if piece != null and piece.slot == ArmorData.Slot.SHIELD:
		var shield := ArmorLook.make_shield(piece)
		shield.position.y = 0.4
		shield.scale = Vector3.ONE * 0.9
		_visual.add_child(shield)
		return
	var sprite := Sprite3D.new()
	sprite.texture = UiIcons.armor_slot(piece.slot if piece != null else 0)
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 0.0042
	sprite.position.y = 0.38
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_visual.add_child(sprite)
