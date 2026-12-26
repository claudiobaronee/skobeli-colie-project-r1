class_name ToolData
extends Resource
## Uma coisa que se tem na mão: armas (espada, bastão, arco, cajado) e
## ferramentas (picareta, machado, vara, tocha). Vão na barra de 1 a 9, que é
## a mesma na taverna, na floresta e na masmorra; o que não cabe nela fica na
## mochila (InventoryPanel). As flechas não vão na mão: o arco usa a escolhida
## (GameState.arrow). As que têm receita (`recipe`) se fabricam na bancada de
## trabalho, do lado de fora da taverna (WorkbenchPanel), com os materiais do
## baú de casa. Cada .tres fica em data/tools/ e é listado no Catalog.

enum Kind { SWORD, PICKAXE, TORCH, AXE, BOW, ROD, CLUB, STAFF, ARROW }
## A família do desenho; o modelo na mão é o de assets/modelos/ferramentas com o
## `id` da ferramenta (Crafted.tool).
enum Look { OLD, STONE, IRON, BRONZE, SILVER }

@export var id: String
@export var name: String
@export var icon: Texture2D
@export var kind := Kind.SWORD
@export var look := Look.OLD
## Quanto um golpe tira dos esqueletos (a armadura soma o dela). Na flecha, o
## que ela soma ao arco; no cajado, o que a magia tira.
@export var damage := 1
## Quanto o golpe empurra (1 é o da espada).
@export var knockback := 1.0
## A magia do cajado (Magic.SPELLS).
@export var spell := ""
## A flecha que põe fogo no alvo, e a que atravessa e segue.
@export var burns := false
@export var pierces := false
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
## O que vem junto ao fabricar: id de outra ferramenta -> unidades.
@export var gives: Dictionary = {}
## A era dela (Era.LIST), que a separa na bancada.
@export var era := 0
## A cor da lâmina, da cabeça da picareta (o boneco na mão).
@export var color := Color("cfd6db")
## Ordem na bancada de trabalho.
@export var order := 0


func stacks() -> bool:
	return kind == Kind.TORCH or kind == Kind.ARROW


## Se vai na barra de 1 a 9 (e na mão).
func on_bar() -> bool:
	return kind != Kind.ARROW


## Se atira de longe, com o clique (Ranged), em vez de golpear.
func is_ranged() -> bool:
	return kind == Kind.BOW or kind == Kind.STAFF


## Quando o golpe chega depois do clique, e quanto falta para o próximo.
func hit_delay() -> float:
	return {Kind.AXE: 0.34, Kind.CLUB: 0.26}.get(kind, 0.2)


func swing_time() -> float:
	return {Kind.AXE: 0.85, Kind.CLUB: 0.66}.get(kind, 0.45)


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
			return "Derruba uma árvore em %d golpes · tira %d por golpe" % [ceili(float(WildsMap.TREE_LIFE) / float(maxi(chop_power, 1))), damage]
		Kind.BOW:
			return "Tira %d com a corda toda puxada, mais o da flecha. Segure o clique e solte" % damage
		Kind.ROD:
			return "Para pescar no rio, do outro lado da floresta"
		Kind.CLUB:
			return "Tira %d de tudo à frente e dos lados, joga longe · mais lento que a espada" % damage
		Kind.STAFF:
			return "%s · tira %d · gasta %d de mana" % [Magic.SPELLS[spell]["about"], damage, int(Magic.SPELLS[spell]["mana"])]
		Kind.ARROW:
			return ("Soma %d ao dano do arco" % damage if damage > 0 else "Para qualquer arco") \
					+ (" · põe fogo no alvo" if burns else "") + (" · atravessa os inimigos" if pierces else "")
	return "Tira %d dos esqueletos · minera %d por golpe" % [damage, mining_power]
