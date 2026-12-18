class_name Menu
extends RefCounted
## Os pratos que a cozinha sabe fazer. Pratos rápidos são baratos; os
## demorados rendem mais, mas gastam a paciência de quem espera.

var dishes: Array[Dish] = []


static func create_default() -> Menu:
	var menu := Menu.new()
	menu.dishes.append(Dish.new("Hambúrguer", 4.0, 10, "food_burger", 0.22, UiIcons.BURGER))
	menu.dishes.append(Dish.new("Prato executivo", 7.0, 16, "food_dinner", 0.2, UiIcons.PLATE))
	menu.dishes.append(Dish.new("Jantar especial", 11.0, 24, "food_dinner", 0.26, UiIcons.SPECIAL))
	return menu


## Escolhe o prato de um grupo. Quem está com pressa prefere o que sai
## rápido; quem está tranquilo prefere os pratos mais caros.
func choose_for(profile: String) -> Dish:
	var weights: Array[float] = []
	var total := 0.0
	for index in range(dishes.size()):
		var weight := float(dishes.size() - index) if profile == GuestGroup.PROFILE_HURRIED else float(index + 1)
		weights.append(weight)
		total += weight
	var roll := randf() * total
	for index in range(dishes.size()):
		roll -= weights[index]
		if roll <= 0.0:
			return dishes[index]
	return dishes[dishes.size() - 1]
