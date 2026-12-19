class_name Catalog
extends RefCounted
## Todos os ingredientes, receitas e melhorias do jogo, lidos de data/. Para criar um
## novo, faça o .tres no inspetor (ou copie um que já existe) e acrescente o
## caminho aqui.

const INGREDIENT_PATHS: Array[String] = [
	"res://data/ingredients/pao.tres",
	"res://data/ingredients/carne.tres",
	"res://data/ingredients/legumes.tres",
	"res://data/ingredients/especiarias.tres",
	"res://data/ingredients/cogumelo_das_cavernas.tres",
]

const RECIPE_PATHS: Array[String] = [
	"res://data/recipes/hamburguer.tres",
	"res://data/recipes/prato_executivo.tres",
	"res://data/recipes/jantar_especial.tres",
	"res://data/recipes/ensopado_de_cogumelo.tres",
]

const UPGRADE_PATHS: Array[String] = [
	"res://data/upgrades/mesa_2_lugares.tres",
	"res://data/upgrades/mesa_4_lugares.tres",
	"res://data/upgrades/fogao_a_lenha.tres",
	"res://data/upgrades/ampliacao_1.tres",
	"res://data/upgrades/ampliacao_2.tres",
]

static var _ingredients: Dictionary = {}
static var _upgrades: Dictionary = {}
static var _recipes: Dictionary = {}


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


static func ingredient(id: String) -> IngredientData:
	for item in ingredients():
		if item.id == id:
			return item
	return null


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
