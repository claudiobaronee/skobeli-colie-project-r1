extends SceneTree
## Testes da cerveja no salão: as quatro vagas do balcão e a tecla R, a
## caneca cheia que fica na mão ao lavar louça, o fim do dia com cerveja na
## mão e os segundos a mais de quem ainda espera a cerveja.
## Rodar: godot --headless --path . -s tests/test_beer.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0
var _game: Node


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	await process_frame
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	for _index in range(3):
		await physics_frame
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.planning = false
	_test_counter()
	_test_washing()
	_test_end_of_day()
	_test_waiting()
	print("cerveja: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + what)


func _press_r() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_R
	event.pressed = true
	_game._unhandled_input(event)


func _test_counter() -> void:
	_game.player.global_position = _game.MUG_RACK_SPOT
	for _index in range(6):
		_game._add_ready_mug()
	_check(_game.ready_mugs.size() == 4, "o balcão tem quatro vagas")
	_game._perform_interaction()
	_game._perform_interaction()
	_check(_game._beers_in_hand() == 2 and _game.ready_mugs.size() == 2, "E pega uma cerveja por mão")
	# Uma mesa esperando cerveja não impede a devolução.
	var table: Table = _seated_table(true)
	_press_r()
	_check(_game._beers_in_hand() == 1 and _game.ready_mugs.size() == 3, "R devolve a primeira")
	_press_r()
	_check(_game._beers_in_hand() == 0 and _game.ready_mugs.size() == 4, "R devolve a segunda")
	table.reset()
	_game._take_beer()
	_game.player.global_position = Vector3(_game.COUNTER_RIGHT_X, 0.0, _game.MUG_RACK_SPOT.z)
	_game._update_hud()
	var hud: Hud = _game.hud
	_check(hud._prompt.visible and (hud._prompt_key.get_child(0) as Label).text == "R", "perto do balcão o aviso mostra a tecla R")
	_game.player.global_position = _game.WAITER_START
	_press_r()
	_check(_game._beers_in_hand() == 1, "longe do balcão R não faz nada")


func _test_washing() -> void:
	# Vem do teste anterior com uma cerveja cheia na mão.
	var mug: Node3D = _game.hands[_game._hand_with_beer()]["food"]
	var table: Table = _seated_table(true)
	_serve_food(table)
	var served := BeerMug.create(_game, table.position_3d())
	table.serve_beer(served)
	table.update(Table.EATING_TIME)
	_check(not served.has_node("Foam"), "a caneca de quem terminou fica vazia")
	table.update(Table.LEAVING_TIME)
	_game._interact_with_table(table)
	_check(_game._hands_with_dishes() == 1, "a louça vai para a outra mão")
	_game._start_washing()
	_game._update_task(10.0)
	_check(_game._hands_with_dishes() == 0, "a louça foi lavada")
	_check(_game._beers_in_hand() == 1 and is_instance_valid(mug) and not mug.is_queued_for_deletion() and mug.has_node("Foam"), "a cerveja cheia continua na mão")


func _test_end_of_day() -> void:
	for mess in _game.messes:
		mess.queue_free()
	_game.messes.clear()
	_check(_game._beers_in_hand() == 1 and _game._service_done(), "cerveja na mão não impede o fim do dia")
	_game.hands[_game._free_hand()]["dishes"] = true
	_check(not _game._service_done(), "louça na mão ainda impede")
	_game.shift_finished = true
	_press_r()
	_check(not _game.shift_finished and _game._beers_in_hand() == 0, "no resumo R passa o dia e as mãos ficam vazias")


func _test_waiting() -> void:
	for with_beer in [false, true]:
		var table: Table = _seated_table(with_beer)
		_serve_food(table)
		table.update(Table.EATING_TIME)
		_check((table.state == Table.State.EATING) == with_beer, "só quem espera a cerveja fica depois de comer")
		if with_beer:
			table.update(Table.BEER_WAIT_TIME - 0.1)
			_check(table.waiting_for_beer(), "ainda dá para servir nos 3 segundos a mais")
			table.update(0.2)
			_check(table.state == Table.State.LEAVING, "depois dos 3 segundos vai embora")
		table.reset()


## Uma mesa com um grupo que já pediu, com ou sem cerveja.
func _seated_table(with_beer: bool) -> Table:
	var table: Table = _game.tables[0]
	var profile := GuestGroup.PROFILE_RELAXED
	var group := GuestGroup.new(99, profile, 2, GuestGroup.models_for(profile), _game.customer_animations)
	group.enter_queue(_game)
	group.sit_at(_game, table.position_3d())
	table.seat(group)
	table.take_order(Catalog.recipes()[0], with_beer)
	return table


## Entrega a comida pelo caminho normal: pronta, em mãos, servida.
func _serve_food(table: Table) -> void:
	table.order.update(table.order.prep_total)
	table.pick_up_order()
	table.serve(_game._create_table_meal(table.position))
