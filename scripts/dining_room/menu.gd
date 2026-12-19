class_name Menu
extends RefCounted
## Os pratos do quadro do turno. Pratos rápidos são baratos; os demorados
## rendem mais, mas gastam a paciência de quem espera. Cada porção gasta
## ingredientes da despensa (GameState), e um prato que esgota sai da escolha.

var dishes: Array[RecipeData] = []


static func from_board(recipes: Array[RecipeData]) -> Menu:
	var menu := Menu.new()
	menu.dishes = recipes.duplicate()
	# Do mais rápido ao mais demorado: choose_for() pesa a escolha por essa ordem.
	menu.dishes.sort_custom(func(a: RecipeData, b: RecipeData) -> bool: return a.prep_time < b.prep_time)
	return menu


## Escolhe o prato de um grupo entre os que ainda dão `portions` porções na
## despensa. Quem está com pressa prefere o que sai rápido; quem está
## tranquilo prefere os pratos mais caros. Devolve null se tudo esgotou.
func choose_for(profile: String, portions: int, pantry: Dictionary) -> RecipeData:
	var weights: Array[float] = []
	var total := 0.0
	for index in range(dishes.size()):
		var weight := float(dishes.size() - index) if profile == GuestGroup.PROFILE_HURRIED else float(index + 1)
		if dishes[index].portions_in(pantry) < portions:
			weight = 0.0
		weights.append(weight)
		total += weight
	if total <= 0.0:
		return null
	var roll := randf() * total
	for index in range(dishes.size()):
		if weights[index] <= 0.0:
			continue
		roll -= weights[index]
		if roll <= 0.0:
			return dishes[index]
	for index in range(dishes.size() - 1, -1, -1):
		if weights[index] > 0.0:
			return dishes[index]
	return null
