class_name ToolData
extends Resource
## Uma coisa que vai na barra de 1 a 9 da masmorra: espada, picareta ou
## tocha. As que têm receita (`recipe`) se fabricam na bancada de trabalho,
## do lado de fora da taverna (WorkbenchPanel), com os minerais do baú de
## casa. Cada .tres fica em data/tools/ e é listado no Catalog.

## O machado, o arco e a vara são de fora (a floresta e o rio, veja Wilds): não
## vão para a barra da masmorra.
enum Kind { SWORD, PICKAXE, TORCH, AXE, BOW, ROD }
## O desenho do modelo na mão (ToolModels).
enum Look { OLD, STONE, IRON, BRONZE, SILVER }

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
## Quanto uma machadada tira de uma árvore (WildsMap.TREE_LIFE).
@export var chop_power := 0
## id do mineral -> unidades gastas para fabricar. Vazio: não se fabrica.
@export var recipe: Dictionary = {}
## Quantas unidades saem de uma fabricação (as tochas saem várias).
@export var makes := 1
## A era dela (Era.LIST), que a separa na bancada.
@export var era := 0
## A cor da lâmina, da cabeça da picareta (o boneco na mão).
@export var color := Color("cfd6db")
## Ordem na bancada de trabalho.
@export var order := 0


func stacks() -> bool:
	return kind == Kind.TORCH


## Se vai na barra de 1 a 9 da masmorra.
func for_dungeon() -> bool:
	return kind in [Kind.SWORD, Kind.PICKAXE, Kind.TORCH]


func is_craftable() -> bool:
	return not recipe.is_empty()


## A receita como texto: "5 pedra, 2 minério de ferro".
func recipe_text() -> String:
	return Catalog.recipe_text(recipe)


## Uma linha do que ela faz, para as dicas.
func describe() -> String:
	match kind:
		Kind.TORCH:
			return "Clique para fincar no chão e iluminar o túnel"
		Kind.PICKAXE:
			return "Minera %d por golpe · tira %d dos esqueletos" % [mining_power, damage]
		Kind.AXE:
			return "Derruba uma árvore da floresta em %d golpes" % ceili(float(WildsMap.TREE_LIFE) / float(maxi(chop_power, 1)))
		Kind.BOW:
			return "Para caçar na floresta: segure o clique para puxar e solte"
		Kind.ROD:
			return "Para pescar no rio, do outro lado da floresta"
	return "Tira %d dos esqueletos · minera %d por golpe" % [damage, mining_power]
