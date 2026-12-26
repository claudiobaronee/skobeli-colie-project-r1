extends SceneTree
## Testes da cerveja no salão: as quatro vagas do balcão e a tecla R, a
## caneca cheia que fica na mão ao lavar louça, o fim do dia com cerveja na
## mão, os segundos a mais de quem ainda espera a cerveja, e o chá de ervas,
## que divide as vagas com ela.
## Rodar: godot --headless --path . -s tests/test_beer.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0
var _game: Node


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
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
	_test_tea()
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
	_game.player.global_position = _game._counter_spot(_game.MUG_RACK_START) * Vector3(1.0, 0.0, 1.0)
	for _index in range(6):
		_game._add_ready_drink(Drink.BEER)
	_check(_game.ready_cups.size() == 4, "o balcão tem quatro vagas")
	_game._perform_interaction()
	_game._perform_interaction()
	_check(_game._drinks_in_hand() == 2 and _game.ready_cups.size() == 2, "E pega uma cerveja por mão")
	# Uma mesa esperando cerveja não impede a devolução.
	var table: Table = _seated_table(true)
	_press_r()
	_check(_game._drinks_in_hand() == 1 and _game.ready_cups.size() == 3, "R devolve a primeira")
	_press_r()
	_check(_game._drinks_in_hand() == 0 and _game.ready_cups.size() == 4, "R devolve a segunda")
	table.reset()
	_game._take_drink()
	_game.player.global_position = _game._role_spot("cozinha") + Vector3(1.7, 0.0, -1.2)
	_game._update_hud()
	var hud: Hud = _game.hud
	_check(hud._prompt.visible and (hud._prompt_key.get_child(0) as Label).text == "R", "perto do balcão o aviso mostra a tecla R")
	_game.player.global_position = _game.WAITER_START
	_press_r()
	_check(_game._drinks_in_hand() == 1, "longe do balcão R não faz nada")


func _test_washing() -> void:
	# Vem do teste anterior com uma cerveja cheia na mão.
	var mug: Node3D = _game.hands[_game._hand_with_drink()]["food"]
	var table: Table = _seated_table(true)
	_serve_food(table)
	var served := BeerMug.create(_game, table.position_3d())
	table.serve_drink(served)
	table.update(Table.EATING_TIME)
	_check(not served.has_node("Foam"), "a caneca de quem terminou fica vazia")
	table.update(Table.LEAVING_TIME)
	_game._interact_with_table(table)
	_check(_game._hands_with_dishes() == 1, "a louça vai para a outra mão")
	_game._start_washing()
	_game._update_task(10.0)
	_check(_game._hands_with_dishes() == 0, "a louça foi lavada")
	_check(_game._drinks_in_hand() == 1 and is_instance_valid(mug) and not mug.is_queued_for_deletion() and mug.has_node("Foam"), "a cerveja cheia continua na mão")


func _test_end_of_day() -> void:
	for mess in _game.messes:
		mess.queue_free()
	_game.messes.clear()
	_check(_game._drinks_in_hand() == 1 and _game._service_done(), "cerveja na mão não impede o fim do dia")
	_game.hands[_game._free_hand()]["dishes"] = true
	_check(not _game._service_done(), "louça na mão ainda impede")
	_game.shift_finished = true
	_press_r()
	_check(not _game.shift_finished and _game._drinks_in_hand() == 0, "no resumo R passa o dia e as mãos ficam vazias")


func _test_waiting() -> void:
	for with_beer in [false, true]:
		var table: Table = _seated_table(with_beer)
		_serve_food(table)
		table.update(Table.EATING_TIME)
		_check((table.state == Table.State.EATING) == with_beer, "só quem espera a cerveja fica depois de comer")
		if with_beer:
			table.update(Table.DRINK_WAIT_TIME - 0.1)
			_check(table.waiting_for_drink(), "ainda dá para servir nos 3 segundos a mais")
			table.update(0.2)
			_check(table.state == Table.State.LEAVING, "depois dos 3 segundos vai embora")
		table.reset()


## Uma mesa com um grupo que já pediu, com ou sem cerveja.
func _seated_table(with_beer: bool, drink := Drink.BEER) -> Table:
	var table: Table = _game.tables[0]
	var profile := GuestGroup.PROFILE_RELAXED
	var group := GuestGroup.new(99, profile, 2, GuestGroup.models_for(profile), _game.customer_animations)
	group.enter_queue(_game)
	group.sit_at(_game, table.position_3d())
	table.seat(group)
	table.take_order(Catalog.recipes()[0], drink if with_beer else Drink.NONE)
	return table


## Entrega a comida pelo caminho normal: pronta, em mãos, servida.
func _serve_food(table: Table) -> void:
	table.order.update(table.order.prep_total)
	table.pick_up_order()
	table.serve(_game._create_table_meal(table.position))


## O chá: a chaleira só com a receita, uma erva por rodada, as vagas divididas
## com a cerveja, e cada mesa só aceita a bebida que pediu.
func _test_tea() -> void:
	GameState.new_game()
	_game.planning = false
	_game.player.global_position = _game._role_spot("chaleira")
	_check(_game._get_available_action().get("kind") != "brew" and _game._teas_to_offer() == 0, "sem a receita a chaleira não faz chá")
	GameState.known_recipes.append(Drink.TEA_RECIPE)
	GameState.pantry["ervas_raras"] = 2
	_check( _game._teas_to_offer() == 2, "com a receita, uma rodada por erva")
	_check(not GameState.toggle_on_board(Drink.TEA_RECIPE), "o chá não ocupa vaga na lousa")
	_check(Drink.choose_for(GuestGroup.PROFILE_RELAXED, true, 0.5) == Drink.TEA and Drink.choose_for(GuestGroup.PROFILE_HURRIED, true, 0.5) == Drink.BEER, "tranquilo pede mais chá; com pressa, mais cerveja")
	_check(Drink.choose_for(GuestGroup.PROFILE_RELAXED, false, 0.0) == Drink.BEER, "sem erva, só cerveja")

	_game.shift_finished = false
	_game.planning = false
	_game.player.global_position = _game._role_spot("chaleira")
	_check(_game._get_available_action().get("kind") == "brew", "na chaleira, E faz chá")
	_game._perform_interaction()
	_check(is_equal_approx(_game.task_time_left, 3.0), "o chá leva 3 segundos")
	_game._update_task(3.1)
	_check(_game.ready_cups.size() == 1 and GameState.stock("ervas_raras") == 1, "a rodada gasta uma erva")
	for _index in range(4):
		_game._add_ready_drink(Drink.BEER)
	_check(_game.ready_cups.size() == 4, "chá e cerveja dividem as quatro vagas")

	var table: Table = _seated_table(true, Drink.TEA)
	_check(_game._teas_to_offer() == 1 and _game._pantry_for_dishes()["ervas_raras"] == 1, "o chá pronto cobre o pedido")
	_game._take_drink()
	_check(_game._hand_with_drink(Drink.TEA) >= 0, "E pega a bebida que a mesa espera")
	_game._take_drink()
	_check(_game._hand_with_drink(Drink.BEER) >= 0, "a outra mão pega cerveja")
	var cash: int = _game.cash
	_game._interact_with_table(table)
	_check(table.drink_served and _game.cash == cash + 12, "o chá paga $6 por pessoa")
	_check(_game._hand_with_drink(Drink.TEA) < 0 and _game._hand_with_drink(Drink.BEER) >= 0, "só o chá sai da mão")
	table.reset()
	table = _seated_table(true, Drink.TEA)
	_game._interact_with_table(table)
	_check(not table.drink_served, "quem pediu chá não aceita cerveja")
	_check(_game._pantry_for_dishes()["ervas_raras"] == 0 and GameState.stock("ervas_raras") == 1, "a erva do chá pedido fica guardada para ele")
	table.reset()
	var pie: Node3D = _game._add_model(_game, "torta_de_ervas")
	_check(pie.find_child("Mesh", true, false) != null and (pie.find_child("Mesh", true, false) as MeshInstance3D).mesh.get_aabb().size.x > 0.8, "a torta tem modelo")
	pie.queue_free()
