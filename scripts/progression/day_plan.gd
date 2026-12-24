class_name DayPlan
extends RefCounted
## O que o dia de hoje traz: a demanda (o prato que os clientes querem e pagam
## o dobro), o evento especial e o ritmo do movimento.
##
## A demanda só pede receita que o jogador já conhece e com ingredientes que
## dá para conseguir: do fornecedor ou de um nível da masmorra já liberado. O
## plano é sorteado quando o dia começa e fica no save (GameState.day_plan):
## achar uma receita no meio do dia não muda o que pediram.

## Quantas vezes o preço normal pagam as porções da demanda.
const PREMIUM := 2
## Chance de um grupo pedir o prato da demanda enquanto falta porção dela.
const WANT_CHANCE := 0.6
## Sabendo alguma receita da masmorra, a chance de a demanda ser de uma delas.
const DUNGEON_DISH_CHANCE := 0.85
const EVENT_CHANCE := 0.6

## Os eventos. O que cada um pode mudar: traffic (multiplica os grupos), noisy
## (chance de um grupo ser barulhento), models (só estes clientes entre os
## barulhentos), sizes (chance de 1 a 4 pessoas), beer (chance de pedir cerveja).
const EVENTS := {
	"barbaros": {
		"name": "Festa dos bárbaros",
		"text": "Grupos maiores e barulhentos, e quase todos querem cerveja.",
		"noisy": 0.85, "models": ["Barbarian.glb"], "beer": 0.95,
		"sizes": [0.15, 0.45, 0.2, 0.2],
	},
	"critico": {
		"name": "Crítico gastronômico",
		"text": "Um mago vem sozinho na hora do rush. A nota dele vale por três.",
	},
	"feira": {
		"name": "Dia de feira",
		"text": "A vila está cheia: vem muito mais gente.",
		"traffic": 1.3,
	},
}
## Quantas notas vale a do crítico.
const CRITIC_WEIGHT := 3

## Grupos num turno de uma taverna nova, com avaliação neutra.
const BASE_GROUPS := 10.0
## Quanto o movimento muda por estrela de avaliação acima ou abaixo da neutra.
const GROUPS_PER_RATING := 0.15
## A cada tantas estrelas somadas vem mais um grupo por turno.
const STARS_PER_GROUP := 12.0
const MIN_GROUPS := 6
## Não vem mais gente do que isto por mesa: para crescer, é preciso ter mesas.
const GROUPS_PER_TABLE := 2.0
## A hora do rush: a parte do turno que ela dura e quanto o movimento cresce
## nela (nos primeiros dias, menos).
const RUSH_LENGTH := 0.3
const RUSH_FIRST_DAY := 1.4
const RUSH_PER_DAY := 0.1
const RUSH_MAX := 1.8

## O prato da demanda ("" sem demanda) e quantas porções querem dele.
var recipe_id := ""
var portions := 0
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
	var from_supplier: Array[RecipeData] = []
	for recipe in Catalog.recipes():
		if not can_ask(recipe, known):
			continue
		if needs_dungeon(recipe):
			from_dungeon.append(recipe)
		else:
			from_supplier.append(recipe)
	var options := from_supplier
	if not from_dungeon.is_empty() and (from_supplier.is_empty() or rng.randf() < DUNGEON_DISH_CHANCE):
		options = from_dungeon
	if previous != null and options.size() > 1:
		options = options.filter(func(recipe: RecipeData) -> bool: return recipe.id != previous.recipe_id)
	if not options.is_empty():
		var recipe := options[rng.randi_range(0, options.size() - 1)]
		plan.recipe_id = recipe.id
		# O que se busca na masmorra vem em menor quantidade.
		plan.portions = mini(4 + day / 4, 10) if needs_dungeon(recipe) else mini(6 + day / 3, 14)
	# O segundo dia sempre tem evento, para o jogador conhecê-los cedo.
	if day == 2 or (day > 2 and rng.randf() < EVENT_CHANCE):
		var events: Array = EVENTS.keys()
		if previous != null:
			events.erase(previous.event_id)
		plan.event_id = events[rng.randi_range(0, events.size() - 1)]
	return plan


# --- O que dá para pedir --------------------------------------------------------

## A receita é conhecida e todo ingrediente dela tem de onde vir.
static func can_ask(recipe: RecipeData, known: Array[String]) -> bool:
	if not known.has(recipe.id):
		return false
	for ingredient_id in recipe.ingredients:
		if not _is_sold(ingredient_id) and source_level(ingredient_id, known) == 0:
			return false
	return true


static func needs_dungeon(recipe: RecipeData) -> bool:
	for ingredient_id in recipe.ingredients:
		if not _is_sold(ingredient_id):
			return true
	return false


static func _is_sold(ingredient_id: String) -> bool:
	var ingredient := Catalog.ingredient(ingredient_id)
	return ingredient != null and ingredient.sold_by_supplier()


## O nível liberado da masmorra que dá o ingrediente, ou 0.
static func source_level(ingredient_id: String, known: Array[String]) -> int:
	for level in DungeonLevels.LEVELS:
		var unlock := String(level["unlock_recipe"])
		if not unlock.is_empty() and not known.has(unlock):
			continue
		if (level["rare"] as Array).has(ingredient_id):
			return int(level["id"])
	return 0


# --- A demanda ------------------------------------------------------------------

func recipe() -> RecipeData:
	return Catalog.recipe(recipe_id) if not recipe_id.is_empty() else null


## O que falta para cozinhar a demanda inteira: um item por ingrediente, com
## "id", "need", "have" e "level" (o da masmorra, 0 se o fornecedor vende). A
## mochila da expedição conta como o que já se tem.
func shopping_list(backpack: Dictionary = {}) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var dish := recipe()
	if dish == null:
		return list
	for ingredient_id in dish.ingredients:
		list.append({
			"id": ingredient_id,
			"need": dish.ingredients[ingredient_id] * portions,
			"have": GameState.stock(ingredient_id) + int(backpack.get(ingredient_id, 0)),
			"level": 0 if _is_sold(ingredient_id) else source_level(ingredient_id, GameState.known_recipes),
		})
	return list


## Os ingredientes da demanda que ainda faltam e que este nível dá.
func missing_from_level(level_id: int) -> PackedStringArray:
	var names: PackedStringArray = []
	for item in shopping_list():
		if int(item["level"]) == level_id and int(item["have"]) < int(item["need"]):
			names.append(Catalog.item_name(String(item["id"])).to_lower())
	return names


# --- O evento -------------------------------------------------------------------

func event() -> Dictionary:
	return EVENTS.get(event_id, {})


func has_critic() -> bool:
	return event_id == "critico"


# --- O movimento ----------------------------------------------------------------

## Quantos grupos vêm no turno.
func groups(rating: float, reputation: int, table_count: int) -> int:
	var wanted := wanted_groups(rating, reputation)
	var room := GROUPS_PER_TABLE * float(table_count)
	return maxi(roundi(minf(wanted, room) * float(event().get("traffic", 1.0))), MIN_GROUPS)


## Quantos viriam se houvesse mesa para todos (sem contar o evento).
static func wanted_groups(rating: float, reputation: int) -> float:
	return BASE_GROUPS * (1.0 + GROUPS_PER_RATING * (rating - Reputation.NEUTRAL_RATING)) + float(reputation) / STARS_PER_GROUP


## Os segundos do turno em que cada grupo chega: espaçados na calmaria e
## apertados no rush.
func arrival_times(count: int, duration: float) -> Array[float]:
	var times: Array[float] = []
	var in_rush := RUSH_LENGTH * rush_strength
	var calm_rate := (1.0 - in_rush) / (1.0 - RUSH_LENGTH)
	var before := rush_start * calm_rate
	for index in range(count):
		var share := float(index) / float(maxi(count, 1))
		var spot := 0.0
		if share < before:
			spot = share / calm_rate
		elif share < before + in_rush:
			spot = rush_start + (share - before) / rush_strength
		else:
			spot = rush_start + RUSH_LENGTH + (share - before - in_rush) / calm_rate
		times.append(2.0 + spot * (duration - 2.0))
	return times


## Se esta parte do turno (0 a 1) é a hora do rush.
func is_rush(fraction: float) -> bool:
	return fraction >= rush_start and fraction < rush_start + RUSH_LENGTH


# --- Save -----------------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"recipe": recipe_id,
		"portions": portions,
		"event": event_id,
		"rush_start": snappedf(rush_start, 0.001),
		"rush_strength": snappedf(rush_strength, 0.001),
	}


static func from_dict(data: Dictionary) -> DayPlan:
	var plan := DayPlan.new()
	plan.recipe_id = String(data.get("recipe", ""))
	plan.portions = int(data.get("portions", 0))
	if plan.recipe() == null:
		plan.recipe_id = ""
		plan.portions = 0
	plan.event_id = String(data.get("event", ""))
	if not EVENTS.has(plan.event_id):
		plan.event_id = ""
	plan.rush_start = clampf(float(data.get("rush_start", 0.4)), 0.0, 1.0 - RUSH_LENGTH)
	plan.rush_strength = clampf(float(data.get("rush_strength", RUSH_FIRST_DAY)), 1.0, RUSH_MAX)
	return plan
