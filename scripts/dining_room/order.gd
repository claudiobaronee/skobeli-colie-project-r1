class_name Order
extends RefCounted
## Pedido de uma mesa: nasce quando o atendente anota, a cozinha prepara
## sozinha no tempo do prato, o atendente retira no balcão e entrega na mesa.

enum State { PREPARING, READY, IN_HAND, DELIVERED }

const TRANSITIONS := {
	State.PREPARING: [State.READY],
	State.READY: [State.IN_HAND],
	State.IN_HAND: [State.DELIVERED],
	State.DELIVERED: [],
}

var table_number: int
var dish: RecipeData
## Quantas pessoas comem o prato; a conta é o preço vezes isso.
var portions: int
## O preço de cada porção; o prato em alta vale mais (DayPlan.price_of).
var unit_price: int
var state: State = State.PREPARING
var prep_time_left: float
## Quanto o preparo leva ao todo: o tempo do prato com as melhorias da cozinha.
var prep_total: float


func _init(p_table_number: int, p_dish: RecipeData, p_portions: int) -> void:
	table_number = p_table_number
	dish = p_dish
	portions = p_portions
	unit_price = dish.price
	prep_total = dish.prep_time * GameState.prep_multiplier()
	prep_time_left = prep_total


func total_price() -> int:
	return unit_price * portions


## Avança o preparo na cozinha. Devolve true no quadro em que o pedido fica pronto.
func update(delta: float) -> bool:
	if state != State.PREPARING:
		return false
	prep_time_left -= delta
	if prep_time_left <= 0.0:
		_change_state(State.READY)
		return true
	return false


func is_ready() -> bool:
	return state == State.READY


func pick_up() -> void:
	_change_state(State.IN_HAND)


## Troca com outro pedido do mesmo prato o ponto em que cada um está: a comida que ia
## para uma mesa passa a ser da outra.
func swap_progress(other: Order) -> void:
	var mine := [state, prep_time_left, prep_total]
	state = other.state
	prep_time_left = other.prep_time_left
	prep_total = other.prep_total
	other.state = mine[0]
	other.prep_time_left = mine[1]
	other.prep_total = mine[2]


func deliver() -> void:
	_change_state(State.DELIVERED)


func _change_state(new_state: State) -> void:
	if new_state not in TRANSITIONS[state]:
		push_error("Pedido da mesa %d: transição inválida %s -> %s" % [
			table_number, State.keys()[state], State.keys()[new_state]
		])
		return
	state = new_state
