class_name Table
extends RefCounted
## Uma mesa do salão e a sua máquina de estados:
##
##   FREE -> WAITING_TO_ORDER -> WAITING_FOR_FOOD -> EATING -> LEAVING -> DIRTY -> FREE
##
## Em WAITING_TO_ORDER e WAITING_FOR_FOOD o grupo pode perder a paciência e
## ir embora sem pagar (volta a FREE). Em WAITING_FOR_FOOD o andamento fica
## no Pedido (preparando, pronto, em mãos).
##
## Junto com o prato, o grupo pode pedir uma rodada de cerveja, que o
## atendente leva à parte, antes ou depois da comida, até o grupo se levantar.

signal group_gave_up(table: Table)
signal order_ready(table: Table)
## O grupo se levantou e saiu, deixando a mesa suja. `group` é quem saiu
## (a mesa já não o guarda), para a nota do atendimento.
signal group_left(table: Table, group: GuestGroup)

enum State { FREE, WAITING_TO_ORDER, WAITING_FOR_FOOD, EATING, LEAVING, DIRTY }

## Altura do tampo das mesas, onde ficam o prato e a comida.
const TOP := 0.75
const EATING_TIME := 8.0
const LEAVING_TIME := 0.8
## Quanto o grupo fica depois de comer se a cerveja pedida ainda não chegou.
const BEER_WAIT_TIME := 3.0
## Chance de o grupo pedir uma rodada de cerveja junto com o prato.
const BEER_CHANCE := 0.55
## Preço da cerveja por pessoa.
const BEER_PRICE := 3
## Quanto da paciência cheia a cerveja devolve a quem espera.
const BEER_PATIENCE := 0.4
const TRANSITIONS := {
	State.FREE: [State.WAITING_TO_ORDER],
	State.WAITING_TO_ORDER: [State.WAITING_FOR_FOOD, State.FREE],
	State.WAITING_FOR_FOOD: [State.EATING, State.FREE],
	State.EATING: [State.LEAVING],
	State.LEAVING: [State.DIRTY],
	State.DIRTY: [State.FREE],
}

var index: int
var position: Vector2
## Quantos lugares a mesa tem; só cabe grupo até esse tamanho.
var capacity: int
var state: State = State.FREE
var group: GuestGroup
var order: Order
var meal_visual: Node3D
## A rodada de cerveja: pedida ao anotar o pedido e servida à parte.
var wants_beer := false
var beer_served := false
var beer_visual: Node3D
## Quanto mais rápido que o normal o grupo perde a paciência (sujeira por perto).
var patience_rate := 1.0

var _time_left := 0.0
## Já terminou de comer e está nos segundos a mais, esperando a cerveja.
var _staying_for_beer := false


func _init(p_index: int, p_position: Vector2, p_capacity: int) -> void:
	index = p_index
	position = p_position
	capacity = p_capacity


func number() -> int:
	return index + 1


func position_3d() -> Vector3:
	return Vector3(position.x, 0.0, position.y)


func is_free() -> bool:
	return state == State.FREE


func fits(candidate: GuestGroup) -> bool:
	return is_free() and candidate.size <= capacity


func has_ready_order() -> bool:
	return state == State.WAITING_FOR_FOOD and order != null and order.is_ready()


## O grupo já deve estar sentado (GuestGroup.sentar) nesta mesa.
func seat(new_group: GuestGroup) -> void:
	group = new_group
	_change_state(State.WAITING_TO_ORDER)


func take_order(dish: RecipeData, with_beer := false) -> Order:
	order = Order.new(number(), dish, group.size)
	wants_beer = with_beer
	beer_served = false
	group.wait_for_food(order.prep_total)
	_change_state(State.WAITING_FOR_FOOD)
	return order


func pick_up_order() -> void:
	order.pick_up()


## Se a mesa ainda espera a cerveja (o grupo está sentado e não foi servido).
func waiting_for_beer() -> bool:
	return wants_beer and not beer_served and state in [State.WAITING_FOR_FOOD, State.EATING]


func beer_bill() -> int:
	return BEER_PRICE * group.size


## Serve a rodada: devolve um pouco de paciência a quem ainda espera a comida.
func serve_beer(mug: Node3D) -> void:
	beer_served = true
	beer_visual = mug
	if state == State.WAITING_FOR_FOOD:
		group.restore_patience(BEER_PATIENCE)


## Entrega a comida e devolve a gorjeta, calculada com a paciência que
## sobrou ao grupo; tip_factor corta a gorjeta (salão sujo).
func serve(meal: Node3D, tip_factor := 1.0) -> int:
	var tip := roundi(group.calculate_tip(order.total_price()) * maxf(tip_factor, 0.0))
	group.finish_stage()
	order.deliver()
	meal_visual = meal
	_time_left = EATING_TIME
	_staying_for_beer = false
	_change_state(State.EATING)
	return tip


func clear() -> void:
	_remove_meal()
	order = null
	_reset_beer()
	_change_state(State.FREE)


func update(delta: float) -> void:
	match state:
		State.WAITING_TO_ORDER:
			if group.consume_patience(delta * patience_rate):
				_give_up()
				return
		State.WAITING_FOR_FOOD:
			if order.update(delta):
				order_ready.emit(self)
			if group.consume_patience(delta * patience_rate):
				_give_up()
				return
		State.EATING:
			_time_left -= delta
			if not _staying_for_beer:
				group.animate_meal(delta)
				Leftovers.eat(meal_visual, _time_left / EATING_TIME)
			if _time_left <= 0.0:
				if waiting_for_beer() and not _staying_for_beer:
					_staying_for_beer = true
					_time_left = BEER_WAIT_TIME
					return
				_time_left = LEAVING_TIME
				_change_state(State.LEAVING)
		State.LEAVING:
			_time_left -= delta
			if _time_left <= 0.0:
				var leaving := group
				_dismiss_group()
				_change_state(State.DIRTY)
				group_left.emit(self, leaving)


## Volta a mesa para FREE de qualquer estado, ao recomeçar o turno.
func reset() -> void:
	_dismiss_group()
	_remove_meal()
	order = null
	_reset_beer()
	_time_left = 0.0
	state = State.FREE


## O grupo cansou de esperar e sai sem pagar. O pedido, se houver, é
## descartado; quem ouve group_gave_up ainda consegue lê-lo em table.order.
func _give_up(with_dust := true) -> void:
	_dismiss_group(with_dust)
	_change_state(State.FREE)
	group_gave_up.emit(self)
	order = null
	_reset_beer()


func _change_state(new_state: State) -> void:
	if new_state not in TRANSITIONS[state]:
		push_error("Mesa %d: transição inválida %s -> %s" % [
			number(), State.keys()[state], State.keys()[new_state]
		])
		return
	state = new_state
	_on_enter_state(new_state)


func _on_enter_state(new_state: State) -> void:
	if group == null:
		return
	match new_state:
		State.WAITING_TO_ORDER:
			group.play_animation("Sit_Chair_Down")
		State.EATING:
			group.play_animation("Sit_Chair_Idle")
		State.LEAVING:
			group.play_animation("Sit_Chair_StandUp")
			# Terminaram de comer: no prato fica só a sujeira.
			Leftovers.dirty(meal_visual)
			BeerMug.empty(beer_visual)


func _dismiss_group(with_dust := false) -> void:
	if group != null:
		group.leave(with_dust)
	group = null


func _remove_meal() -> void:
	if meal_visual != null and is_instance_valid(meal_visual):
		meal_visual.queue_free()
	meal_visual = null


func _reset_beer() -> void:
	if beer_visual != null and is_instance_valid(beer_visual):
		beer_visual.queue_free()
	beer_visual = null
	wants_beer = false
	beer_served = false


## Nada no cardápio dá para o grupo inteiro: ele vai embora sem pedir e conta
## como perdido, mas sem a poeira, que é de quem perde a paciência.
func turn_away() -> void:
	if state == State.WAITING_TO_ORDER:
		_give_up(false)
