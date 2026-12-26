class_name ArmorData
extends Resource
## Uma peça de armadura que se acha na masmorra ou se fabrica na bancada de
## trabalho (`recipe`), nunca se compra, e se veste no manequim da taverna. Cada peça ocupa um espaço do corpo e pertence a um
## set; vestir as quatro peças do mesmo set dá o bônus do set (veja
## Catalog.ARMOR_SETS). A peça aparece no boneco: troca partes do corpo do
## garçom pelas dos personagens KayKit Adventurers ou, no caso do escudo,
## monta um escudo de formas simples.

enum Slot { HEAD, CHEST, SHIELD, FEET }

const SLOT_KEYS: Array[String] = ["head", "chest", "shield", "feet"]
const SLOT_NAMES: Array[String] = ["Elmo", "Peitoral", "Escudo", "Botas"]

@export var id: String
@export var name: String
@export var set_id: String
@export var slot := Slot.HEAD
## id do mineral -> unidades para fabricar na bancada. Vazio: só se acha.
@export var recipe: Dictionary = {}
## A era dela (Era.LIST), para a bancada.
@export var era := 0
@export_group("Bônus")
## Corações a mais na masmorra.
@export var hearts := 0
## Fração do dano que deixa de entrar (0,2 = 20% menos).
@export var reduction := 0.0
## Escudo: fração do dano de um golpe de frente que segurar o bloqueio segura.
@export var block := 0.0
## Botas: segundos a menos na recarga do dash.
@export var dash_cooldown := 0.0
@export_group("Visual")
## Malhas dos personagens KayKit que a peça mostra, como "Knight/Knight_Helmet".
@export var parts: Array[String] = []
## Partes do corpo de base que a peça cobre e esconde: head, body, arms, legs.
@export var hides: Array[String] = []
## A cor que tinge as malhas (branco: a cor delas).
@export var tint := Color.WHITE
## Põe a coroa na cabeça (KingDressing.crown).
@export var crown := false
## Escudo: cores e forma (redondo ou de cavaleiro).
@export var shield_color := Color("8a5a32")
@export var shield_trim := Color("c9a050")
@export var shield_round := true


func is_craftable() -> bool:
	return not recipe.is_empty()


func slot_key() -> String:
	return SLOT_KEYS[slot]


func slot_name() -> String:
	return SLOT_NAMES[slot]


static func slot_from_key(key: String) -> int:
	return SLOT_KEYS.find(key)


## O que a peça dá, numa linha: "+1 coração · 20% menos dano".
func describe() -> String:
	var parts_text: Array[String] = []
	if hearts > 0:
		parts_text.append("+%d %s" % [hearts, "coração" if hearts == 1 else "corações"])
	if reduction > 0.0:
		parts_text.append("%d%% menos dano" % roundi(reduction * 100.0))
	if block > 0.0:
		parts_text.append("bloqueia %d%% de frente" % roundi(block * 100.0))
	if dash_cooldown > 0.0:
		parts_text.append("dash recarrega %s s antes" % ("%.2f" % dash_cooldown).replace(".", ","))
	return " · ".join(parts_text)
