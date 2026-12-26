class_name Traffic
extends RefCounted
## O movimento da taverna: quantos grupos vêm no turno, em que hora chega cada
## um e que tipo de cliente é.
##
## A quantidade começa em BASE_GROUPS e passa, em ordem, por todas as regras de
## rules(): cada uma recebe os grupos até ali e devolve quantos ficam. Para algo
## novo trazer ou espantar gente, basta escrever outra regra e pôr na lista.

## Grupos num turno de uma taverna nova, com avaliação neutra.
const BASE_GROUPS := 10.0
const MIN_GROUPS := 6
## Quanto o movimento muda por estrela de avaliação acima ou abaixo da neutra.
const PER_RATING_STAR := 0.15
## A cada tantas estrelas de reputação vem mais um grupo por turno.
const STARS_PER_GROUP := 12.0
## Não vem mais gente do que isto por mesa: para crescer, é preciso ter mesas.
const PER_TABLE := 2.0
## Chance de um grupo ser barulhento e com pressa, num dia comum.
const NOISY_CHANCE := 0.5
## A parte do turno que a hora do rush dura.
const RUSH_LENGTH := 0.3

var plan: DayPlan
var rating: float
var reputation: int
var tables: int
## Grupos a mais que vêm das propriedades (a hospedaria).
var lodgers: int


func _init(p_plan: DayPlan, p_rating: float, p_reputation: int, p_tables: int, p_lodgers := 0) -> void:
	plan = p_plan
	rating = p_rating
	reputation = p_reputation
	tables = p_tables
	lodgers = p_lodgers


func rules() -> Array[Callable]:
	return [_by_rating, _by_reputation, _by_lodgers, _by_tables, _by_event]


# --- As regras ------------------------------------------------------------------

func _by_rating(groups: float) -> float:
	return groups * (1.0 + PER_RATING_STAR * (rating - Reputation.NEUTRAL_RATING))


func _by_reputation(groups: float) -> float:
	return groups + float(reputation) / STARS_PER_GROUP


func _by_lodgers(groups: float) -> float:
	return groups + float(lodgers)


func _by_tables(groups: float) -> float:
	return minf(groups, PER_TABLE * float(tables))


func _by_event(groups: float) -> float:
	return groups * float(plan.event().get("traffic", 1.0))


# --- As contas ------------------------------------------------------------------

## Quantos grupos vêm no turno.
func groups_today() -> int:
	var groups := BASE_GROUPS
	for rule in rules():
		groups = float(rule.call(groups))
	return maxi(roundi(groups), MIN_GROUPS)


## Viria mais gente se houvesse mais mesas.
func needs_tables() -> bool:
	return _by_lodgers(_by_reputation(_by_rating(BASE_GROUPS))) > PER_TABLE * float(tables)


static func noisy_chance(day: DayPlan) -> float:
	return float(day.event().get("noisy", NOISY_CHANCE)) if day != null else NOISY_CHANCE


## Os segundos do turno em que cada grupo chega: espaçados na calmaria e
## apertados no rush.
static func arrival_times(day: DayPlan, count: int, duration: float) -> Array[float]:
	var times: Array[float] = []
	var in_rush := RUSH_LENGTH * day.rush_strength
	var calm_rate := (1.0 - in_rush) / (1.0 - RUSH_LENGTH)
	var before := day.rush_start * calm_rate
	for index in range(count):
		var share := float(index) / float(maxi(count, 1))
		var spot := 0.0
		if share < before:
			spot = share / calm_rate
		elif share < before + in_rush:
			spot = day.rush_start + (share - before) / day.rush_strength
		else:
			spot = day.rush_start + RUSH_LENGTH + (share - before - in_rush) / calm_rate
		times.append(2.0 + spot * (duration - 2.0))
	return times


## Se esta parte do turno (0 a 1) é a hora do rush.
static func is_rush(day: DayPlan, fraction: float) -> bool:
	return fraction >= day.rush_start and fraction < day.rush_start + RUSH_LENGTH
