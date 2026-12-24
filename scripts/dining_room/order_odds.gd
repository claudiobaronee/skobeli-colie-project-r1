class_name OrderOdds
extends RefCounted
## A chance de cada pedido. Cada prato do cardápio começa com peso 1 e passa
## por todas as regras de rules(): cada uma devolve por quanto multiplica o
## peso dele. A chance do prato é o peso dele dividido pela soma dos pesos.
##
## Para uma novidade mudar o que se pede, basta escrever outra regra (recebe o
## prato e o pedido, devolve o multiplicador; 0 tira o prato da escolha) e pôr
## na lista. Ninguém mais precisa saber dela.

## Por quanto o prato em alta multiplica a chance de ser pedido.
const HOT_BOOST := 4.0

var menu: Menu
## O plano do dia (null: um dia comum, sem prato em alta nem evento).
var plan: DayPlan


func _init(p_menu: Menu, p_plan: DayPlan = null) -> void:
	menu = p_menu
	plan = p_plan


func rules() -> Array[Callable]:
	return [_in_stock, _taste, _hot_dish]


# --- As regras ------------------------------------------------------------------
# `request`: "profile" (GuestGroup.PROFILE_*), "portions" e "pantry".

## Só o que a despensa ainda dá para o grupo todo.
func _in_stock(dish: RecipeData, request: Dictionary) -> float:
	return 1.0 if dish.portions_in(request["pantry"]) >= int(request["portions"]) else 0.0


## Quem está com pressa prefere o que sai rápido; quem está tranquilo, os
## pratos mais demorados, que são os caros.
func _taste(dish: RecipeData, request: Dictionary) -> float:
	var place := menu.dishes.find(dish)
	return float(menu.dishes.size() - place) if request["profile"] == GuestGroup.PROFILE_HURRIED else float(place + 1)


func _hot_dish(dish: RecipeData, _request: Dictionary) -> float:
	return HOT_BOOST if plan != null and dish.id == plan.recipe_id else 1.0


# --- As contas ------------------------------------------------------------------

## A chance (0 a 1) de cada prato do cardápio, na ordem dele. Tudo zero se não
## há nada para pedir.
func chances(profile: String, portions: int, pantry: Dictionary) -> Array[float]:
	var request := {"profile": profile, "portions": portions, "pantry": pantry}
	var weights: Array[float] = []
	var total := 0.0
	for dish in menu.dishes:
		var weight := 1.0
		for rule in rules():
			weight *= float(rule.call(dish, request))
		weights.append(weight)
		total += weight
	for index in range(weights.size()):
		weights[index] = weights[index] / total if total > 0.0 else 0.0
	return weights


## Sorteia o prato de um grupo; null se não há nada para pedir.
func choose(profile: String, portions: int, pantry: Dictionary) -> RecipeData:
	var odds := chances(profile, portions, pantry)
	var roll := randf()
	var last: RecipeData = null
	for index in range(odds.size()):
		if odds[index] <= 0.0:
			continue
		last = menu.dishes[index]
		roll -= odds[index]
		if roll <= 0.0:
			break
	return last


## A chance de um cliente qualquer de hoje pedir o prato, para mostrar na lousa.
func chance_today(recipe_id: String, pantry: Dictionary) -> float:
	var noisy := Traffic.noisy_chance(plan)
	var hurried := chances(GuestGroup.PROFILE_HURRIED, 1, pantry)
	var relaxed := chances(GuestGroup.PROFILE_RELAXED, 1, pantry)
	for index in range(menu.dishes.size()):
		if menu.dishes[index].id == recipe_id:
			return lerpf(relaxed[index], hurried[index], noisy)
	return 0.0


## A chance de um grupo pedir uma rodada de bebida também.
func drink_chance() -> float:
	return float(plan.event().get("beer", Table.DRINK_CHANCE)) if plan != null else Table.DRINK_CHANCE


## Sorteia a bebida do grupo, ou Drink.NONE. No evento que pede cerveja (a
## festa dos bárbaros), ninguém quer chá.
func choose_drink(profile: String, tea_available: bool) -> String:
	if randf() >= drink_chance():
		return Drink.NONE
	var only_beer := plan != null and plan.event().has("beer")
	return Drink.choose_for(profile, tea_available and not only_beer, randf())
