class_name GameState
extends RefCounted
## O progresso que passa de um dia para o outro: o cofre, a reputação, a
## despensa, as receitas conhecidas, o quadro do cardápio e as melhorias. Tudo é estático
## (GameState.coins, GameState.buy_pack(...)), então qualquer cena lê e muda
## o mesmo estado sem precisar de autoload, e nenhuma cena guarda progresso
## sozinha. O save é lido no primeiro uso da classe.
##
## Fica salvo em user://save_1.json. SAVE_VERSION sobe quando o formato muda,
## e _migrate() leva saves antigos para o formato novo.

const SAVE_PATH := "user://save_1.json"
const SAVE_VERSION := 1
## Quantos pratos cabem no quadro do cardápio de um turno.
const BOARD_SLOTS := 3
## O fornecedor vende em pacotes.
const SUPPLIER_PACK := 5

const START_COINS := 40
const START_PANTRY := {
	"pao": 8,
	"carne": 12,
	"legumes": 8,
	"especiarias": 3,
}
const START_RECIPES: Array[String] = ["hamburguer", "prato_executivo", "jantar_especial"]

static var day := 1
static var coins := START_COINS
## Soma das estrelas de todos os turnos.
static var reputation := 0
## id do ingrediente -> unidades na despensa.
static var pantry: Dictionary = {}
static var known_recipes: Array[String] = []
## As receitas escolhidas para o próximo turno, na ordem do quadro.
static var menu_board: Array[String] = []
## As melhorias compradas, na ordem da compra.
static var upgrades: Array[String] = []


static func _static_init() -> void:
	if not load_game():
		new_game()


static func new_game() -> void:
	day = 1
	coins = START_COINS
	reputation = 0
	pantry = START_PANTRY.duplicate()
	known_recipes = START_RECIPES.duplicate()
	menu_board = START_RECIPES.duplicate()
	menu_board.resize(mini(menu_board.size(), BOARD_SLOTS))
	upgrades.clear()
	save_game()


# --- Despensa e cardápio ------------------------------------------------------

static func stock(ingredient_id: String) -> int:
	return int(pantry.get(ingredient_id, 0))


static func knows(recipe_id: String) -> bool:
	return known_recipes.has(recipe_id)


## As receitas do quadro, prontas para o Menu.
static func board_recipes() -> Array[RecipeData]:
	var list: Array[RecipeData] = []
	for recipe_id in menu_board:
		var recipe := Catalog.recipe(recipe_id)
		if recipe != null:
			list.append(recipe)
	return list


static func is_on_board(recipe_id: String) -> bool:
	return menu_board.has(recipe_id)


## Põe ou tira uma receita do quadro. Devolve false se o quadro está cheio
## ou se a receita ainda não é conhecida.
static func toggle_on_board(recipe_id: String) -> bool:
	if menu_board.has(recipe_id):
		menu_board.erase(recipe_id)
	elif not knows(recipe_id) or menu_board.size() >= BOARD_SLOTS:
		return false
	else:
		menu_board.append(recipe_id)
	save_game()
	return true


static func portions_available(recipe: RecipeData) -> int:
	return recipe.portions_in(pantry)


## Gasta da despensa os ingredientes de `portions` porções. Devolve false
## (sem gastar nada) se não há o bastante.
static func consume(recipe: RecipeData, portions: int) -> bool:
	if portions_available(recipe) < portions:
		return false
	for ingredient_id in recipe.ingredients:
		pantry[ingredient_id] = stock(ingredient_id) - recipe.ingredients[ingredient_id] * portions
	return true


static func pack_price(ingredient: IngredientData) -> int:
	return ingredient.supplier_price * SUPPLIER_PACK


## Compra um pacote do fornecedor com as moedas do cofre.
static func buy_pack(ingredient: IngredientData) -> bool:
	if not ingredient.sold_by_supplier() or coins < pack_price(ingredient):
		return false
	coins -= pack_price(ingredient)
	pantry[ingredient.id] = stock(ingredient.id) + SUPPLIER_PACK
	save_game()
	return true


# --- Melhorias ----------------------------------------------------------------

static func owns(upgrade_id: String) -> bool:
	return upgrades.has(upgrade_id)


static func can_buy(upgrade: UpgradeData) -> bool:
	return not owns(upgrade.id) and reputation >= upgrade.min_reputation and coins >= upgrade.cost


static func buy_upgrade(upgrade: UpgradeData) -> bool:
	if not can_buy(upgrade):
		return false
	coins -= upgrade.cost
	upgrades.append(upgrade.id)
	save_game()
	return true


## As melhorias compradas de um tipo, na ordem da compra.
static func owned(kind: UpgradeData.Kind) -> Array[UpgradeData]:
	var list: Array[UpgradeData] = []
	for upgrade_id in upgrades:
		var upgrade := Catalog.upgrade(upgrade_id)
		if upgrade != null and upgrade.kind == kind:
			list.append(upgrade)
	return list


## Quanto do tempo normal a cozinha leva para preparar um prato.
static func prep_multiplier() -> float:
	var multiplier := 1.0
	for upgrade in owned(UpgradeData.Kind.KITCHEN):
		multiplier *= upgrade.prep_multiplier
	return multiplier


## Fecha o dia: o que o turno rendeu vai para o cofre, as estrelas viram
## reputação e o jogo salva.
static func finish_day(earned: int, stars: int) -> void:
	coins += earned
	reputation += stars
	day += 1
	save_game()


# --- Save ---------------------------------------------------------------------

static func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"day": day,
		"coins": coins,
		"reputation": reputation,
		"pantry": pantry,
		"known_recipes": known_recipes,
		"menu_board": menu_board,
		"upgrades": upgrades,
	}


static func from_dict(data: Dictionary) -> void:
	data = _migrate(data)
	day = int(data.get("day", 1))
	coins = int(data.get("coins", START_COINS))
	reputation = int(data.get("reputation", 0))
	pantry = {}
	var saved_pantry: Dictionary = data.get("pantry", {})
	for ingredient_id in saved_pantry:
		pantry[String(ingredient_id)] = int(saved_pantry[ingredient_id])
	known_recipes.clear()
	for recipe_id in data.get("known_recipes", START_RECIPES):
		if Catalog.recipe(String(recipe_id)) != null:
			known_recipes.append(String(recipe_id))
	upgrades.clear()
	for upgrade_id in data.get("upgrades", []):
		if Catalog.upgrade(String(upgrade_id)) != null and not upgrades.has(String(upgrade_id)):
			upgrades.append(String(upgrade_id))
	menu_board.clear()
	for recipe_id in data.get("menu_board", []):
		if knows(String(recipe_id)) and menu_board.size() < BOARD_SLOTS:
			menu_board.append(String(recipe_id))


## Grava num arquivo temporário e só então troca pelo save de verdade, para
## que um jogo fechado no meio da gravação não estrague o save.
static func save_game() -> bool:
	var temp_path := SAVE_PATH + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("Não deu para salvar o jogo: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	var error := DirAccess.rename_absolute(temp_path, SAVE_PATH)
	if error != OK:
		push_error("Não deu para salvar o jogo: %s" % error_string(error))
		return false
	return true


static func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		push_warning("Save ilegível em %s; começando um jogo novo." % SAVE_PATH)
		return false
	from_dict(data)
	return true


## Leva um save de uma versão antiga para a atual. Ainda só existe a 1.
static func _migrate(data: Dictionary) -> Dictionary:
	var version := int(data.get("version", 1))
	if version > SAVE_VERSION:
		push_warning("Save de uma versão mais nova do jogo (%d)." % version)
	return data
