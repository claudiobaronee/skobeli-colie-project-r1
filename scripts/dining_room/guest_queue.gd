class_name GuestQueue
extends RefCounted
## Fila de espera do lado de fora da porta lateral. Os grupos ficam um atrás do outro, perdem
## paciência enquanto esperam e vão embora quando ela acaba. O jogador pode
## escolher qual grupo da fila será acomodado.

## Distância entre um grupo e o seguinte, da porta em direção ao fundo do
## salão (para cima na tela). Cabe a coluna de um grupo de quatro pessoas.
const GROUP_SPACING := 2.4
const DIRECTION := Vector3(0.0, 0.0, 1.0)

var capacity: int
## Ponto da entrada onde fica o primeiro grupo da fila.
var origin: Vector3

## Grupo que o jogador escolheu acomodar, ou null se ele ainda não escolheu.
var selected: GuestGroup

var _groups: Array[GuestGroup] = []


func _init(p_capacity: int, p_origin: Vector3) -> void:
	capacity = p_capacity
	origin = p_origin


func size() -> int:
	return _groups.size()


func is_empty() -> bool:
	return _groups.is_empty()


func is_full() -> bool:
	return _groups.size() >= capacity


func groups() -> Array[GuestGroup]:
	return _groups.duplicate()


## Posição do grupo na fila, contando a partir de 1, ou 0 se ele não está nela.
func position_of(group: GuestGroup) -> int:
	return _groups.find(group) + 1


## Escolhe o grupo na posição indicada (a partir de 1). Devolve false se não
## houver grupo nessa posição.
func select_position(position: int) -> bool:
	if position < 1 or position > _groups.size():
		return false
	selected = _groups[position - 1]
	return true


## Passa a escolha para o grupo seguinte, voltando ao primeiro depois do
## último. Começa por atual quando o jogador ainda não escolheu nenhum.
func select_next(current: GuestGroup) -> void:
	if _groups.is_empty():
		selected = null
		return
	var index := _groups.find(current)
	selected = _groups[(index + 1) % _groups.size()]


func join(group: GuestGroup) -> void:
	_groups.append(group)
	_reposition()


## O primeiro grupo da fila para o qual fits_in devolve true. Grupos
## pequenos podem passar à frente de um grupo grande que não cabe em
## nenhuma mesa livre.
func first_that(fits_in: Callable) -> GuestGroup:
	for group in _groups:
		if fits_in.call(group):
			return group
	return null


## Tira um grupo específico da fila para acomodá-lo numa mesa.
func admit(group: GuestGroup) -> void:
	_groups.erase(group)
	if selected == group:
		selected = null
	_reposition()


## Gasta a paciência de quem espera. Devolve quantos grupos desistiram.
func update(delta: float) -> int:
	var gave_up_count := 0
	for index in range(_groups.size() - 1, -1, -1):
		var group := _groups[index]
		if group.consume_patience(delta):
			group.leave(true)
			_groups.remove_at(index)
			if selected == group:
				selected = null
			gave_up_count += 1
	if gave_up_count > 0:
		_reposition()
	return gave_up_count


func clear() -> void:
	for group in _groups:
		group.leave()
	_groups.clear()
	selected = null


## Atualiza o número, a paciência e o destaque que aparecem sobre cada grupo.
func update_markers(highlighted: GuestGroup) -> void:
	for index in range(_groups.size()):
		var group := _groups[index]
		group.show_waiting(index + 1, group == highlighted)


func _reposition() -> void:
	for index in range(_groups.size()):
		_groups[index].place_at(origin + DIRECTION * float(index) * GROUP_SPACING)
