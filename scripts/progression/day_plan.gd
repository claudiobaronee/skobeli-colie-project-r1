class_name DayPlan
extends RefCounted
## O que o dia de hoje traz: o prato em alta (muita gente o pede, e ele vale
## mais o dia todo), o evento especial e a hora do rush. A chance de cada pedido
## fica em OrderOdds e o movimento, em Traffic; os dois consultam este plano.
##
## Só fica em alta uma receita que o jogador já conhece e com ingredientes que
## dá para conseguir: dos vendedores da vila, de um nível da masmorra já liberado, da
## floresta ou do rio (só com os peixes de hoje). O
## plano é sorteado quando o dia começa e fica no save (GameState.day_plan):
## achar uma receita no meio do dia não muda o que está em alta.

## Quantas vezes o preço normal vale o prato em alta: o dobro se é preciso
## buscar na masmorra, menos se a vila vende tudo.
const DUNGEON_PREMIUM := 2.0
const VILLAGE_PREMIUM := 1.5
## Sabendo alguma receita da masmorra, a chance de a que está em alta ser uma delas.
const DUNGEON_DISH_CHANCE := 0.85
const EVENT_CHANCE := 0.6
## O primeiro dia com evento, que sempre tem um.
const FIRST_EVENT_DAY := 3

## Os eventos. O que cada um pode mudar: traffic (multiplica os grupos), noisy
## (chance de um grupo ser barulhento), models (só estes clientes entre os
## barulhentos), sizes (chance de 1 a 4 pessoas), beer (chance de pedir uma rodada, só de cerveja).
const EVENTS := {
	"barbaros": {
		"name": "Festa dos bárbaros",
		"text": "Grupos maiores e barulhentos, e quase todos querem cerveja.",
		"noisy": 0.85, "models": ["Barbarian.glb"], "beer": 0.95,
		"sizes": [0.15, 0.45, 0.2, 0.2],
	},
	"critico": {
		"name": "Crítico gastronômico",
		"text": "Um mago vem sozinho no meio do turno. A nota dele vale por três.",
	},
	"feira": {
		"name": "Dia de feira",
		"text": "A vila está cheia: vem muito mais gente.",
		"traffic": 1.3,
	},
}
## Quantas notas vale a do crítico.
const CRITIC_WEIGHT := 3

## Quanto o movimento cresce na hora do rush (nos primeiros dias, menos).
const RUSH_FIRST_DAY := 1.4
const RUSH_PER_DAY := 0.1
const RUSH_MAX := 1.8

## O prato em alta.
var recipe_id := ""
## A chave de EVENTS, ou "".
var event_id := ""
## Em que parte do turno (0 a 1) o rush começa e quantas vezes o normal ele traz.
var rush_start := 0.4
var rush_strength := RUSH_FIRST_DAY


## Sorteia o dia. `known` são as receitas conhecidas de verdade; `previous`, o
## plano de ontem, para não repetir prato nem evento.
static func make(day: int, seed_value: int, known: Array[String], previous: DayPlan = null) -> DayPlan:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, day, "plano"])
	var plan := DayPlan.new()
	plan.rush_start = rng.randf_range(0.35, 0.5)
	plan.rush_strength = minf(RUSH_FIRST_DAY + RUSH_PER_DAY * float(day - 1), RUSH_MAX)
	var from_dungeon: Array[RecipeData] = []
	var from_village: Array[RecipeData] = []
	for recipe in Catalog.recipes():
		if not can_ask(recipe, known) or not WildsMap.fish_available(recipe, seed_value, day):
			continue
		if needs_dungeon(recipe):
			from_dungeon.append(recipe)
		else:
			from_village.append(recipe)
	var options := from_village
	if not from_dungeon.is_empty() and (from_village.is_empty() or rng.randf() < DUNGEON_DISH_CHANCE):
		options = from_dungeon
	if previous != null and options.size() > 1:
		options = options.filter(func(recipe: RecipeData) -> bool: return recipe.id != previous.recipe_id)
	if not options.is_empty():
		plan.recipe_id = options[rng.randi_range(0, options.size() - 1)].id
	if day == FIRST_EVENT_DAY or (day > FIRST_EVENT_DAY and rng.randf() < EVENT_CHANCE):
		var events: Array = EVENTS.keys()
		if previous != null:
			events.erase(previous.event_id)
		plan.event_id = events[rng.randi_range(0, events.size() - 1)]
	return plan


# --- O que dá para pedir --------------------------------------------------------

## A receita é um prato conhecido e todo ingrediente dela tem de onde vir (as
## bebidas não vão para a lousa, então não ficam em alta).
static func can_ask(recipe: RecipeData, known: Array[String]) -> bool:
	if recipe.drink or not known.has(recipe.id):
		return false
	for ingredient_id in recipe.ingredients:
		if not _is_sold(ingredient_id) and place_of(ingredient_id).is_empty() and source_level(ingredient_id, known) == 0:
			return false
	return true


## Algum ingrediente é preciso buscar: na masmorra, na floresta ou no rio.
static func needs_dungeon(recipe: RecipeData) -> bool:
	for ingredient_id in recipe.ingredients:
		if not _is_sold(ingredient_id):
			return true
	return false


static func _is_sold(ingredient_id: String) -> bool:
	var ingredient := Catalog.ingredient(ingredient_id)
	return ingredient != null and ingredient.common


## "floresta", "rio" ou "" (veja IngredientData.place).
static func place_of(ingredient_id: String) -> String:
	var ingredient := Catalog.ingredient(ingredient_id)
	return ingredient.place if ingredient != null else ""


## O nível liberado da masmorra que dá o ingrediente, ou 0.
static func source_level(ingredient_id: String, known: Array[String]) -> int:
	for level in DungeonLevels.LEVELS:
		var unlock := String(level["unlock_recipe"])
		if not unlock.is_empty() and not known.has(unlock):
			continue
		if (level["rare"] as Array).has(ingredient_id):
			return int(level["id"])
	return 0


# --- O prato em alta ------------------------------------------------------------

func recipe() -> RecipeData:
	return Catalog.recipe(recipe_id) if not recipe_id.is_empty() else null


## Quanto uma porção da receita vale hoje.
func price_of(dish: RecipeData) -> int:
	if dish.id != recipe_id:
		return dish.price
	return roundi(float(dish.price) * (DUNGEON_PREMIUM if needs_dungeon(dish) else VILLAGE_PREMIUM))


## Os ingredientes do prato em alta: "id", "have" (contando a mochila da
## expedição), "level" (o nível da masmorra que o dá, ou 0) e "place" (a
## floresta ou o rio, ou "").
func ingredients(backpack: Dictionary = {}) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var dish := recipe()
	if dish == null:
		return list
	for ingredient_id in dish.ingredients:
		list.append({
			"id": ingredient_id,
			"have": GameState.stock(ingredient_id) + int(backpack.get(ingredient_id, 0)),
			"level": 0 if _is_sold(ingredient_id) else source_level(ingredient_id, GameState.known_recipes),
			"place": place_of(ingredient_id),
		})
	return list


## Os ingredientes do prato em alta que este nível da masmorra dá.
func ingredients_from_level(level_id: int) -> PackedStringArray:
	var names: PackedStringArray = []
	for item in ingredients():
		if int(item["level"]) == level_id:
			names.append(Catalog.item_name(String(item["id"])).to_lower())
	return names


# --- O evento -------------------------------------------------------------------

func event() -> Dictionary:
	return EVENTS.get(event_id, {})


func has_critic() -> bool:
	return event_id == "critico"


# --- Save -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"recipe": recipe_id,
		"event": event_id,
		"rush_start": snappedf(rush_start, 0.001),
		"rush_strength": snappedf(rush_strength, 0.001),
	}


static func from_dict(data: Dictionary) -> DayPlan:
	var plan := DayPlan.new()
	plan.recipe_id = String(data.get("recipe", ""))
	if plan.recipe() == null:
		plan.recipe_id = ""
	plan.event_id = String(data.get("event", ""))
	if not EVENTS.has(plan.event_id):
		plan.event_id = ""
	plan.rush_start = clampf(float(data.get("rush_start", 0.4)), 0.0, 1.0 - Traffic.RUSH_LENGTH)
	plan.rush_strength = clampf(float(data.get("rush_strength", RUSH_FIRST_DAY)), 1.0, RUSH_MAX)
	return plan
