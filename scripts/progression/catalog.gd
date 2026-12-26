class_name Catalog
extends RefCounted
## Todos os ingredientes, receitas, melhorias e peças de armadura do jogo, lidos de data/. Para criar um
## novo, faça o .tres no inspetor (ou copie um que já existe) e acrescente o
## caminho aqui.

const INGREDIENT_PATHS: Array[String] = [
	"res://data/ingredients/arroz.tres",
	"res://data/ingredients/feijoada.tres",
	"res://data/ingredients/carne.tres",
	"res://data/ingredients/legumes.tres",
	"res://data/ingredients/especiarias.tres",
	"res://data/ingredients/cogumelo_das_cavernas.tres",
	"res://data/ingredients/peixe_cego.tres",
	"res://data/ingredients/musgo_luminoso.tres",
	"res://data/ingredients/carne_de_caca.tres",
	"res://data/ingredients/ovo_de_aranha.tres",
	"res://data/ingredients/ervas_raras.tres",
	"res://data/ingredients/trufa_negra.tres",
	"res://data/ingredients/amora.tres",
	"res://data/ingredients/mel.tres",
	"res://data/ingredients/ervas_do_mato.tres",
	"res://data/ingredients/coelho.tres",
	"res://data/ingredients/lambari.tres",
	"res://data/ingredients/truta.tres",
	"res://data/ingredients/bagre.tres",
	"res://data/ingredients/tucunare.tres",
	"res://data/ingredients/dourado.tres",
]

const RECIPE_PATHS: Array[String] = [
	"res://data/recipes/prato_executivo.tres",
	"res://data/recipes/ensopado_de_cogumelo.tres",
	"res://data/recipes/peixe_cego_na_brasa.tres",
	"res://data/recipes/assado_de_caca.tres",
	"res://data/recipes/omelete_do_ninho.tres",
	"res://data/recipes/torta_de_ervas.tres",
	"res://data/recipes/banquete_do_rei.tres",
	"res://data/recipes/lambari_frito.tres",
	"res://data/recipes/truta_com_ervas.tres",
	"res://data/recipes/ensopado_de_coelho.tres",
	"res://data/recipes/torta_de_amora.tres",
	"res://data/recipes/moqueca_do_rio.tres",
	"res://data/recipes/dourado_na_brasa.tres",
	"res://data/recipes/cha_de_ervas.tres",
]

const UPGRADE_PATHS: Array[String] = [
	"res://data/upgrades/mesa_2_lugares.tres",
	"res://data/upgrades/mesa_4_lugares.tres",
	"res://data/upgrades/fogao_a_lenha.tres",
	"res://data/upgrades/ampliacao_1.tres",
	"res://data/upgrades/ampliacao_2.tres",
]

## As peças do modo de construir (PieceData), na ordem do catálogo.
const PIECE_PATHS: Array[String] = [
	"res://data/pieces/parede_trelica.tres",
	"res://data/pieces/parede_reboco.tres",
	"res://data/pieces/parede_rustica.tres",
	"res://data/pieces/janela_venezianas.tres",
	"res://data/pieces/janela_arco.tres",
	"res://data/pieces/porta_madeira.tres",
	"res://data/pieces/porta_arco.tres",
	"res://data/pieces/parede_pedra.tres",
	"res://data/pieces/passagem_pedra.tres",
	"res://data/pieces/meia_parede.tres",
	"res://data/pieces/piso_tabuas.tres",
	"res://data/pieces/piso_pedra.tres",
	"res://data/pieces/balcao.tres",
	"res://data/pieces/prateleira.tres",
	"res://data/pieces/caixotes.tres",
	"res://data/pieces/barril.tres",
	"res://data/pieces/bau.tres",
	"res://data/pieces/candelabro.tres",
	"res://data/pieces/vaso_de_flores.tres",
	"res://data/pieces/tapete_vermelho.tres",
	"res://data/pieces/tapete_azul.tres",
	"res://data/pieces/estandarte_vermelho.tres",
	"res://data/pieces/estandarte_xadrez.tres",
	"res://data/pieces/tocha_de_parede.tres",
	"res://data/pieces/velas_de_parede.tres",
	"res://data/pieces/armas_cruzadas.tres",
]

## As propriedades da cidade (PropertyData), na ordem em que costumam ser compradas.
const PROPERTY_PATHS: Array[String] = [
	"res://data/properties/barraca.tres",
	"res://data/properties/horta.tres",
	"res://data/properties/taverna.tres",
	"res://data/properties/terreno.tres",
	"res://data/properties/casa_da_ponte.tres",
	"res://data/properties/casa_do_beco.tres",
	"res://data/properties/hospedaria.tres",
	"res://data/properties/celeiro.tres",
	"res://data/properties/ferraria.tres",
	"res://data/properties/armazem.tres",
	"res://data/properties/mansao.tres",
]

## As peças de armadura, set por set, na ordem dos espaços (elmo, peitoral,
## escudo, botas). Vêm da masmorra ou da bancada (ArmorData.recipe).
const ARMOR_PATHS: Array[String] = [
	"res://data/armor/couro_elmo.tres",
	"res://data/armor/couro_peitoral.tres",
	"res://data/armor/couro_escudo.tres",
	"res://data/armor/couro_botas.tres",
	"res://data/armor/ferro_elmo.tres",
	"res://data/armor/ferro_peitoral.tres",
	"res://data/armor/ferro_escudo.tres",
	"res://data/armor/ferro_botas.tres",
	"res://data/armor/barbaro_elmo.tres",
	"res://data/armor/barbaro_peitoral.tres",
	"res://data/armor/barbaro_escudo.tres",
	"res://data/armor/barbaro_botas.tres",
	"res://data/armor/rei_elmo.tres",
	"res://data/armor/rei_peitoral.tres",
	"res://data/armor/rei_escudo.tres",
	"res://data/armor/rei_botas.tres",
	"res://data/armor/bronze_elmo.tres",
	"res://data/armor/bronze_peitoral.tres",
	"res://data/armor/bronze_escudo.tres",
	"res://data/armor/bronze_botas.tres",
	"res://data/armor/prata_elmo.tres",
	"res://data/armor/prata_peitoral.tres",
	"res://data/armor/prata_escudo.tres",
	"res://data/armor/prata_botas.tres",
]

## O que sai das paredes mineradas da masmorra (MineralData). Minério novo:
## o .tres em data/minerals/ e o caminho aqui.
const MINERAL_PATHS: Array[String] = [
	"res://data/minerals/madeira.tres",
	"res://data/minerals/pedra.tres",
	"res://data/minerals/carvao.tres",
	"res://data/minerals/cobre.tres",
	"res://data/minerals/estanho.tres",
	"res://data/minerals/ferro.tres",
	"res://data/minerals/prata.tres",
	"res://data/minerals/granito.tres",
	"res://data/minerals/basalto.tres",
	"res://data/minerals/obsidiana.tres",
]

## As armas, ferramentas e flechas (ToolData). Ferramenta nova: o .tres em
## data/tools/ e o caminho aqui.
const TOOL_PATHS: Array[String] = [
	"res://data/tools/espada_velha.tres",
	"res://data/tools/picareta_de_pedra.tres",
	"res://data/tools/espada_de_pedra.tres",
	"res://data/tools/tocha_de_carvao.tres",
	"res://data/tools/picareta_de_bronze.tres",
	"res://data/tools/espada_de_bronze.tres",
	"res://data/tools/picareta_de_ferro.tres",
	"res://data/tools/espada_de_ferro.tres",
	"res://data/tools/picareta_de_prata.tres",
	"res://data/tools/espada_de_prata.tres",
	"res://data/tools/machado_de_pedra.tres",
	"res://data/tools/machado_de_bronze.tres",
	"res://data/tools/machado_de_ferro.tres",
	"res://data/tools/bastao_de_madeira.tres",
	"res://data/tools/bastao_de_ferro.tres",
	"res://data/tools/arco_de_caca.tres",
	"res://data/tools/arco_de_bronze.tres",
	"res://data/tools/arco_de_ferro.tres",
	"res://data/tools/arco_de_prata.tres",
	"res://data/tools/vara_de_pesca.tres",
	"res://data/tools/cajado_de_fogo.tres",
	"res://data/tools/cajado_de_gelo.tres",
	"res://data/tools/cajado_do_trovao.tres",
	"res://data/tools/cajado_da_lua.tres",
	"res://data/tools/flecha_de_pedra.tres",
	"res://data/tools/flecha_de_fogo.tres",
	"res://data/tools/flecha_de_bronze.tres",
	"res://data/tools/flecha_de_ferro.tres",
	"res://data/tools/flecha_de_prata.tres",
]
## A espada com que todo explorador começa (não se fabrica nem se perde).
const STARTER_TOOL := "espada_velha"


## Os sets: nome, o bônus de vestir as quatro peças (em texto, para o painel)
## e o que ele muda: corações a mais, segundos a mais de tocha, dano a mais
## do golpe de espada, força a mais para cavar ("mining"). As peças de um set
## "boss" só caem do Rei Esqueleto, e as de um "crafted" só se fabricam.
const ARMOR_SETS := {
	"couro_do_batedor": {"name": "Couro do Batedor", "bonus": "A tocha dura 30 s a mais", "torch": 30.0},
	"ferro_da_guarda": {"name": "Ferro da Guarda", "bonus": "+2 corações", "hearts": 2},
	"pele_do_barbaro": {"name": "Pele do Bárbaro", "bonus": "O golpe de espada tira o dobro", "damage": 1},
	"reliquias_do_rei": {"name": "Relíquias do Rei", "bonus": "+1 coração e +1 de dano", "hearts": 1, "damage": 1, "boss": true},
	"bronze_do_mineiro": {"name": "Bronze do Mineiro", "bonus": "Cada golpe cava mais", "mining": 3, "crafted": true},
	"prata_da_lua": {"name": "Prata da Lua", "bonus": "+1 coração e a tocha dura 60 s a mais", "hearts": 1, "torch": 60.0, "crafted": true},
}

static var _ingredients: Dictionary = {}
static var _minerals: Dictionary = {}
static var _tools: Dictionary = {}
static var _upgrades: Dictionary = {}
static var _recipes: Dictionary = {}
static var _armor: Dictionary = {}
static var _properties: Dictionary = {}
static var _pieces: Dictionary = {}


static func ingredients() -> Array[IngredientData]:
	_load()
	var list: Array[IngredientData] = []
	for path in INGREDIENT_PATHS:
		var item: IngredientData = _ingredients.get(path)
		if item != null:
			list.append(item)
	return list


static func recipes() -> Array[RecipeData]:
	_load()
	var list: Array[RecipeData] = []
	for path in RECIPE_PATHS:
		var item: RecipeData = _recipes.get(path)
		if item != null:
			list.append(item)
	return list


static func upgrades() -> Array[UpgradeData]:
	_load()
	var list: Array[UpgradeData] = []
	for path in UPGRADE_PATHS:
		var item: UpgradeData = _upgrades.get(path)
		if item != null:
			list.append(item)
	return list


static func upgrade(id: String) -> UpgradeData:
	for item in upgrades():
		if item.id == id:
			return item
	return null


static func properties() -> Array[PropertyData]:
	_load()
	var list: Array[PropertyData] = []
	for path in PROPERTY_PATHS:
		var item: PropertyData = _properties.get(path)
		if item != null:
			list.append(item)
	return list


static func property(id: String) -> PropertyData:
	for item in properties():
		if item.id == id:
			return item
	return null


static func pieces() -> Array[PieceData]:
	_load()
	var list: Array[PieceData] = []
	for path in PIECE_PATHS:
		var item: PieceData = _pieces.get(path)
		if item != null:
			list.append(item)
	return list


static func piece(id: String) -> PieceData:
	_load()
	return _pieces.get("res://data/pieces/%s.tres" % id)


static func armors() -> Array[ArmorData]:
	_load()
	var list: Array[ArmorData] = []
	for path in ARMOR_PATHS:
		var item: ArmorData = _armor.get(path)
		if item != null:
			list.append(item)
	return list


static func armor(id: String) -> ArmorData:
	for item in armors():
		if item.id == id:
			return item
	return null


## As peças de um set, na ordem dos espaços.
static func armor_set_pieces(set_id: String) -> Array[ArmorData]:
	var list: Array[ArmorData] = []
	for item in armors():
		if item.set_id == set_id:
			list.append(item)
	return list


static func armor_set_name(set_id: String) -> String:
	return String(ARMOR_SETS.get(set_id, {}).get("name", set_id))


static func ingredient(id: String) -> IngredientData:
	for item in ingredients():
		if item.id == id:
			return item
	return null


static func minerals() -> Array[MineralData]:
	_load()
	var list: Array[MineralData] = []
	for path in MINERAL_PATHS:
		var item: MineralData = _minerals.get(path)
		if item != null:
			list.append(item)
	return list


static func tools() -> Array[ToolData]:
	_load()
	var list: Array[ToolData] = []
	for path in TOOL_PATHS:
		var item: ToolData = _tools.get(path)
		if item != null:
			list.append(item)
	return list


static func tool(id: String) -> ToolData:
	for item in tools():
		if item.id == id:
			return item
	return null


## A picareta mais simples que quebra um mineral de `min_tier`, ou null.
static func pickaxe_for(min_tier: int) -> ToolData:
	var best: ToolData = null
	for item in tools():
		if item.kind == ToolData.Kind.PICKAXE and item.mining_tier >= min_tier and (best == null or item.mining_tier < best.mining_tier):
			best = item
	return best


## Uma receita da bancada como texto: "5 pedra, 2 ferro".
static func recipe_text(materials: Dictionary) -> String:
	var parts: PackedStringArray = []
	for mineral_id in materials:
		parts.append("%d %s" % [int(materials[mineral_id]), short_mineral(String(mineral_id)).to_lower()])
	return ", ".join(parts)


## O nome curto de um mineral: "Ferro" em vez de "Minério de ferro".
static func short_mineral(id: String) -> String:
	return item_name(id).trim_prefix("Minério de ").capitalize()


static func mineral(id: String) -> MineralData:
	for item in minerals():
		if item.id == id:
			return item
	return null


## O nome de qualquer coisa que cabe na mochila (ingrediente ou mineral).
static func item_name(id: String) -> String:
	var ingredient_item := ingredient(id)
	if ingredient_item != null:
		return ingredient_item.name
	var mineral_item := mineral(id)
	if mineral_item != null:
		return mineral_item.name
	var tool_item := tool(id)
	return tool_item.name if tool_item != null else id


static func recipe(id: String) -> RecipeData:
	for item in recipes():
		if item.id == id:
			return item
	return null


static func _load() -> void:
	if not _ingredients.is_empty():
		return
	for path in INGREDIENT_PATHS:
		var item := load(path) as IngredientData
		if item == null:
			push_error("Ingrediente não encontrado: " + path)
			continue
		_ingredients[path] = item
	for path in MINERAL_PATHS:
		var item := load(path) as MineralData
		if item == null:
			push_error("Mineral não encontrado: " + path)
			continue
		_minerals[path] = item
	for path in TOOL_PATHS:
		var item := load(path) as ToolData
		if item == null:
			push_error("Ferramenta não encontrada: " + path)
			continue
		_tools[path] = item
	for path in RECIPE_PATHS:
		var item := load(path) as RecipeData
		if item == null:
			push_error("Receita não encontrada: " + path)
			continue
		_recipes[path] = item
	for path in UPGRADE_PATHS:
		var item := load(path) as UpgradeData
		if item == null:
			push_error("Melhoria não encontrada: " + path)
			continue
		_upgrades[path] = item
	for path in PROPERTY_PATHS:
		var item := load(path) as PropertyData
		if item == null:
			push_error("Propriedade não encontrada: " + path)
			continue
		_properties[path] = item
	for path in PIECE_PATHS:
		var item := load(path) as PieceData
		if item == null:
			push_error("Peça não encontrada: " + path)
			continue
		_pieces[path] = item
	for path in ARMOR_PATHS:
		var item := load(path) as ArmorData
		if item == null:
			push_error("Armadura não encontrada: " + path)
			continue
		_armor[path] = item
