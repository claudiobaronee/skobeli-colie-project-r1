class_name Table
extends RefCounted
## Uma mesa do salão e a sua máquina de estados:
##
##   FREE -> WAITING_TO_ORDER -> WAITING_FOR_FOOD -> EATING -> LEAVING -> DIRTY -> FREE
##
## Em WAITING_TO_ORDER e WAITING_FOR_FOOD o grupo pode perder a paciência e
## ir embora sem pagar (volta a FREE). Em WAITING_FOR_FOOD o andamento fica
## no Pedido (preparando, pronto, em mãos).

signal group_gave_up(table: Table)
signal order_ready(table: Table)

enum State { FREE, WAITING_TO_ORDER, WAITING_FOR_FOOD, EATING, LEAVING, DIRTY }

const EATING_TIME := 8.0
const LEAVING_TIME := 0.8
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

var _marker: Label3D
var _time_left := 0.0


func _init(p_index: int, p_position: Vector2, p_capacity: int, marker: Label3D) -> void:
	index = p_index
	position = p_position
	capacity = p_capacity
	_marker = marker
	_update_marker()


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


func take_order(dish: Dish) -> Order:
	order = Order.new(number(), dish, group.size)
	group.wait_for_food(dish.prep_time)
	_change_state(State.WAITING_FOR_FOOD)
	return order


func pick_up_order() -> void:
	order.pick_up()
	_update_marker()


## Entrega a comida e devolve a gorjeta, calculada com a paciência que
## sobrou ao grupo.
func serve(meal: Node3D) -> int:
	var tip := group.calculate_tip(order.total_price())
	order.deliver()
	meal_visual = meal
	_time_left = EATING_TIME
	_change_state(State.EATING)
	return tip


func clear() -> void:
	_remove_meal()
	order = null
	_change_state(State.FREE)


func update(delta: float) -> void:
	match state:
		State.WAITING_TO_ORDER:
			if group.consume_patience(delta):
				_give_up()
				return
			_update_marker()
		State.WAITING_FOR_FOOD:
			if order.update(delta):
				order_ready.emit(self)
			if group.consume_patience(delta):
				_give_up()
				return
			_update_marker()
		State.EATING:
			_time_left -= delta
			group.animate_meal(delta)
			if _time_left <= 0.0:
				_time_left = LEAVING_TIME
				_change_state(State.LEAVING)
		State.LEAVING:
			_time_left -= delta
			if _time_left <= 0.0:
				_dismiss_group()
				_change_state(State.DIRTY)


## Volta a mesa para FREE de qualquer estado, ao recomeçar o turno.
func reset() -> void:
	_dismiss_group()
	_remove_meal()
	order = null
	_time_left = 0.0
	state = State.FREE
	_update_marker()


## O grupo cansou de esperar e sai sem pagar. O pedido, se houver, é
## descartado; quem ouve group_gave_up ainda consegue lê-lo em mesa.pedido.
func _give_up() -> void:
	_dismiss_group(true)
	_change_state(State.FREE)
	group_gave_up.emit(self)
	order = null
	_update_marker()


func _change_state(new_state: State) -> void:
	if new_state not in TRANSITIONS[state]:
		push_error("Mesa %d: transição inválida %s -> %s" % [
			number(), State.keys()[state], State.keys()[new_state]
		])
		return
	state = new_state
	_update_marker()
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


func _dismiss_group(with_dust := false) -> void:
	if group != null:
		group.leave(with_dust)
	group = null


func _remove_meal() -> void:
	if meal_visual != null and is_instance_valid(meal_visual):
		meal_visual.queue_free()
	meal_visual = null


func _update_marker() -> void:
	var text := ""
	var color := Color("ffffff")
	match state:
		State.FREE:
			# Mesa livre não mostra nada.
			text = ""
		State.WAITING_TO_ORDER:
			text = "PEDIDO"
			color = Color("ffe08a")
		State.WAITING_FOR_FOOD:
			match order.state:
				Order.State.PREPARING:
					text = "PREPARANDO %ds" % ceili(order.prep_time_left)
					color = Color("c5e6ff")
				Order.State.READY:
					text = "PRONTO"
					color = Color("b5f0b0")
				Order.State.IN_HAND:
					text = "ENTREGAR"
					color = Color("ffe08a")
			text += "\n" + order.dish.name
		State.EATING:
			text = "COMENDO"
			color = Color("b5f0b0")
		State.LEAVING:
			text = "SAINDO"
			color = Color("b5f0b0")
		State.DIRTY:
			text = "LIMPAR"
			color = Color("ffb09c")
	if group != null and state in [State.WAITING_TO_ORDER, State.WAITING_FOR_FOOD]:
		var fraction := group.patience_fraction()
		text += "\npaciência %d%%" % roundi(fraction * 100.0)
		if fraction < 0.35:
			color = color.lerp(Color("ff6a5c"), 1.0 - fraction / 0.35)
	_marker.text = text
	_marker.modulate = color
	_marker.visible = not text.is_empty()
