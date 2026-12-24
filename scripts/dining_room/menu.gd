class_name Menu
extends RefCounted
## Os pratos do quadro do turno. Pratos rápidos são baratos; os demorados
## rendem mais, mas gastam a paciência de quem espera. Cada porção gasta
## ingredientes da despensa (GameState), e um prato que esgota sai da escolha.

var dishes: Array[RecipeData] = []


static func from_board(recipes: Array[RecipeData]) -> Menu:
	var menu := Menu.new()
	menu.dishes = recipes.duplicate()
	# Do mais rápido ao mais demorado: OrderOdds pesa a escolha por essa ordem.
	menu.dishes.sort_custom(func(a: RecipeData, b: RecipeData) -> bool: return a.prep_time < b.prep_time)
	return menu


## Escolhe o prato de um grupo entre os que ainda dão `portions` porções na
## despensa, com as chances de OrderOdds. Devolve null se tudo esgotou.
func choose_for(profile: String, portions: int, pantry: Dictionary, plan: DayPlan = null) -> RecipeData:
	return OrderOdds.new(self, plan).choose(profile, portions, pantry)
