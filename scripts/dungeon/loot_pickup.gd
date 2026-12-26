class_name LootPickup
extends Node3D
## Algo caído no chão da masmorra: um ingrediente, uma pedra (ou minério),
## o pergaminho de uma receita ou uma peça de armadura. Pula para fora de quem o deixou, cai, e fica girando com uma
## luzinha até o explorador passar por cima.
##
## Cada coisa tem o modelo dela, feito no Blender (Crafted.item); o que não tiver
## um aparece com o ícone, sempre virado para a câmera.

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
	var glow := Color("ffb46b")
	if is_recipe():
		glow = Color("ffd27a")
	elif is_torch():
		glow = Color("ff9a4a")
	elif is_armor():
		glow = Color("cfe0ff")
	elif Catalog.mineral(item) != null:
		glow = Color("d8d2c8")
	elif item == "cogumelo_das_cavernas" or item == "musgo_luminoso":
		glow = Color("8fb6ff")
	_build()
	var light := OmniLight3D.new()
	light.position.y = 0.9
	light.light_color = glow
	light.light_energy = 1.2 if is_recipe() else 0.7
	light.omni_range = 2.2
	add_child(light)


func _build() -> void:
	var armor := Catalog.armor(armor_id()) if is_armor() else null
	if armor != null and armor.slot == ArmorData.Slot.SHIELD:
		var shield := ArmorLook.make_shield(armor)
		shield.position.y = 0.4
		shield.scale = Vector3.ONE * 0.9
		_visual.add_child(shield)
		return
	if is_torch():
		# Deitada de lado, para caber no giro.
		var torch := Crafted.tool("tocha_de_carvao")
		torch.position = Vector3(0.16, 0.06, 0.0)
		torch.rotation_degrees.z = 35.0
		_visual.add_child(torch)
		return
	var model_id := "receita" if is_recipe() else (armor_id() if is_armor() else item)
	if Crafted.has_item(model_id):
		_visual.add_child(Crafted.item(model_id))
		return
	var sprite := Sprite3D.new()
	sprite.texture = UiIcons.armor_slot(armor.slot) if armor != null else UiIcons.ingredient(item)
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size = 0.0034
	sprite.position.y = 0.35
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_visual.add_child(sprite)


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
