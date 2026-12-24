class_name ToolData
extends Resource
## Uma coisa que vai na barra de 1 a 9 da masmorra: espada, picareta ou
## tocha. As que têm receita (`recipe`) se fabricam na bancada de trabalho,
## do lado de fora da taverna (WorkbenchPanel), com os minerais do baú de
## casa. Cada .tres fica em data/tools/ e é listado no Catalog.

enum Kind { SWORD, PICKAXE, TORCH }
## O desenho do modelo na mão (ToolModels).
enum Look { OLD, STONE, IRON }

@export var id: String
@export var name: String
@export var icon: Texture2D
@export var kind := Kind.SWORD
@export var look := Look.OLD
## Quanto um golpe tira dos esqueletos (a armadura soma o dela).
@export var damage := 1
## Quanto um golpe tira da dureza da rocha (MineralData.hardness).
@export var mining_power := 1
## Que veios ela quebra (MineralData.min_tier).
@export var mining_tier := 0
## id do mineral -> unidades gastas para fabricar. Vazio: não se fabrica.
@export var recipe: Dictionary = {}
## Quantas unidades saem de uma fabricação (as tochas saem várias).
@export var makes := 1
## A cor da lâmina, da cabeça da picareta (o boneco na mão).
@export var color := Color("cfd6db")
## Ordem na bancada de trabalho.
@export var order := 0


func stacks() -> bool:
	return kind == Kind.TORCH


func is_craftable() -> bool:
	return not recipe.is_empty()


## A receita como texto: "5 pedra, 2 minério de ferro".
func recipe_text() -> String:
	var parts: PackedStringArray = []
	for mineral_id in recipe:
		parts.append("%d %s" % [int(recipe[mineral_id]), Catalog.item_name(String(mineral_id)).to_lower()])
	return ", ".join(parts)


## Uma linha do que ela faz, para as dicas.
func describe() -> String:
	match kind:
		Kind.TORCH:
			return "Clique para fincar no chão e iluminar o túnel"
		Kind.PICKAXE:
			return "Minera %d por golpe · tira %d dos esqueletos" % [mining_power, damage]
	return "Tira %d dos esqueletos · minera %d por golpe" % [damage, mining_power]
