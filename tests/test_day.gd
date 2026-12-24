extends SceneTree
## Testes do plano do dia: a demanda que só pede o que dá para fazer, os
## eventos, o movimento que cresce com a avaliação e as mesas, e o turno que
## paga a demanda em dobro.
## Rodar: godot --headless --path . -s tests/test_day.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0
var _game: Node


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	GameState.new_game()
	await process_frame
	_test_demand()
	_test_events()
	_test_traffic()
	_test_save()
	GameState.new_game()
	GameState.pantry["cogumelo_das_cavernas"] = 40
	GameState.pantry["legumes"] = 40
	GameState.known_recipes.append("ensopado_de_cogumelo")
	GameState.menu_board = ["prato_executivo", "ensopado_de_cogumelo"]
	GameState.day_plan = _plan("ensopado_de_cogumelo", 5, "critico")
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	for _index in range(3):
		await physics_frame
	_game.set_process(false)
	_game.set_physics_process(false)
	_test_note()
	_test_paying()
	_test_critic()
	_test_full_queue()
	_test_next_day()
	print("dia: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + what)


func _plan(recipe_id: String, portions: int, event_id := "") -> DayPlan:
	return DayPlan.from_dict({"recipe": recipe_id, "portions": portions, "event": event_id, "rush_start": 0.4, "rush_strength": 1.8})


func _test_demand() -> void:
	var start: Array[String] = ["prato_executivo"]
	var some: Array[String] = ["prato_executivo", "ensopado_de_cogumelo", "peixe_cego_na_brasa"]
	var seen: Dictionary = {}
	var previous: DayPlan = null
	for day in range(1, 200):
		_check(DayPlan.make(day, 7, start).recipe_id == "prato_executivo", "sem receitas da masmorra, pedem o executivo")
		var plan := DayPlan.make(day, 7, some, previous)
		seen[plan.recipe_id] = true
		_check(some.has(plan.recipe_id) and plan.portions >= 4 and plan.portions <= 14, "dia %d: pede receita conhecida" % day)
		for item in plan.shopping_list():
			_check(int(item["need"]) > 0, "dia %d: a lista tem o que comprar" % day)
		if previous != null and DayPlan.needs_dungeon(plan.recipe()) and DayPlan.needs_dungeon(previous.recipe()):
			_check(plan.recipe_id != previous.recipe_id, "dia %d: não repete o prato de ontem" % day)
		previous = plan
	_check(seen.size() == 3, "todas as conhecidas aparecem um dia")
	_check(DayPlan.make(9, 7, some).to_dict() == DayPlan.make(9, 7, some).to_dict(), "o mesmo dia dá o mesmo plano")
	_check(DayPlan.source_level("ovo_de_aranha", some) == 0, "nível fechado não conta")
	_check(DayPlan.source_level("cogumelo_das_cavernas", start) == 1, "o cogumelo vem da Cripta")
	# Conhece a receita, mas o nível do ingrediente ainda está fechado.
	var odd: Array[String] = ["prato_executivo", "omelete_do_ninho"]
	for day in range(1, 60):
		_check(DayPlan.make(day, 3, odd).recipe_id == "prato_executivo", "não pede o que não dá para buscar")


func _test_events() -> void:
	var known: Array[String] = ["prato_executivo"]
	var seen: Dictionary = {}
	var previous: DayPlan = null
	for day in range(1, 200):
		var plan := DayPlan.make(day, 11, known, previous)
		if day == 1:
			_check(plan.event_id.is_empty(), "o primeiro dia não tem evento")
		if day == 2:
			_check(not plan.event_id.is_empty(), "o segundo dia sempre tem")
		if previous != null and not plan.event_id.is_empty():
			_check(plan.event_id != previous.event_id, "evento não se repete em seguida")
		seen[plan.event_id] = true
		previous = plan
	_check(seen.size() == DayPlan.EVENTS.size() + 1, "todos os eventos aparecem, e há dias sem nenhum")


func _test_traffic() -> void:
	var plan := _plan("prato_executivo", 6)
	_check(plan.groups(3.0, 0, 6) == 10, "a taverna nova tem 10 grupos")
	_check(plan.groups(5.0, 0, 10) > plan.groups(3.0, 0, 10), "a avaliação traz gente")
	_check(plan.groups(5.0, 100, 14) > plan.groups(5.0, 0, 14), "as estrelas somadas também")
	_check(plan.groups(5.0, 100, 10) > plan.groups(5.0, 100, 6), "mais mesas, mais gente")
	_check(plan.groups(0.0, 0, 6) == DayPlan.MIN_GROUPS, "mesmo mal avaliada, vem alguém")
	_check(_plan("", 0, "feira").groups(3.0, 0, 6) == 13, "a feira traz mais gente")
	for strength in [1.4, 1.8]:
		plan.rush_strength = strength
		var times := plan.arrival_times(20, 120.0)
		var rush := times.filter(func(time: float) -> bool: return plan.is_rush((time - 2.0) / 118.0)).size()
		_check(times.size() == 20 and is_equal_approx(times[0], 2.0) and times[19] < 120.0, "todos chegam dentro do turno")
		for index in range(1, times.size()):
			_check(times[index] > times[index - 1], "um depois do outro")
		_check(absi(rush - roundi(20.0 * 0.3 * strength)) <= 1, "o rush aperta (%d de 20)" % rush)


func _test_save() -> void:
	GameState.day_plan = _plan("prato_executivo", 8, "feira")
	var saved := JSON.stringify(GameState.to_dict())
	GameState.from_dict(JSON.parse_string(saved))
	_check(JSON.stringify(GameState.to_dict()) == saved and GameState.day_plan.portions == 8, "o plano fica no save")
	var old: Dictionary = JSON.parse_string(saved)
	old.erase("day_plan")
	GameState.from_dict(old)
	_check(GameState.day_plan.recipe_id == "prato_executivo", "um save antigo ganha um plano")


func _test_note() -> void:
	_game._update_hud()
	var hud: Hud = _game.hud
	_check(hud._day_note.visible, "antes de abrir, o bilhete do dia aparece")
	var list := (_game.plan as DayPlan).shopping_list({"cogumelo_das_cavernas": 2})
	_check(int(list[0]["need"]) == 10 and int(list[0]["have"]) == 42 and int(list[0]["level"]) == 1, "o bilhete conta a despensa, a mochila e o nível")
	_game._open_restaurant()
	_game._update_hud()
	_check(not hud._day_note.visible, "aberto o salão, o bilhete some")
	_check(_game.arrivals.size() == 10 and _game.critic_in > 0, "os grupos do dia estão marcados, com o crítico no meio")


func _test_paying() -> void:
	var stew := Catalog.recipe("ensopado_de_cogumelo")
	var order := Order.new(1, stew, 4)
	_check(order.total_price() == stew.price * 4, "sem demanda, o preço normal")
	order.premium_portions = 3
	_check(order.total_price() == stew.price * 7, "três porções em dobro")
	# Serve grupos de 2 até passar da demanda de 5 porções.
	var premiums := 0
	for _index in range(60):
		var table: Table = _game.tables[0]
		_seat(table, 2)
		_game._interact_with_table(table)
		if table.order.dish == stew:
			premiums += table.order.premium_portions
			_check(_game._demand_open() == maxi(5 - premiums, 0), "o que já foi pedido sai da conta")
		else:
			_check(table.order.premium_portions == 0, "só o prato da demanda paga em dobro")
		table.order.update(table.order.prep_total)
		_game._pick_up_order(table)
		_game._interact_with_table(table)
		table.reset()
		GameState.pantry = {"cogumelo_das_cavernas": 40, "legumes": 40, "arroz": 40, "feijoada": 40, "carne": 40}
	_check(premiums == 5 and _game.demand_served == 5, "a demanda acaba nas 5 porções (%d)" % premiums)
	# Quem desiste devolve as porções reservadas.
	_game.demand_served = 0
	var table: Table = _game.tables[0]
	_seat(table, 2)
	table.take_order(stew)
	table.order.premium_portions = 2
	_check(_game._demand_open() == 3, "o pedido reserva as porções")
	table.update(10000.0)
	_check(_game._demand_open() == 5, "se o grupo desiste, elas voltam")


func _seat(table: Table, size: int) -> GuestGroup:
	var profile := GuestGroup.PROFILE_RELAXED
	var group := GuestGroup.new(99, profile, size, GuestGroup.models_for(profile), _game.customer_animations)
	group.enter_queue(_game)
	group.sit_at(_game, table.position_3d())
	table.seat(group)
	return group


func _test_critic() -> void:
	_game.guest_queue.clear()
	_game.shift_scores.clear()
	_game.critic_in = 0
	_game._spawn_waiting_group()
	var critic: GuestGroup = _game.critic
	_check(critic != null and critic.critic and critic.size == 1, "o crítico chega sozinho")
	_game._update_hud()
	_game._count_lost(_game.guest_queue.update(10000.0))
	_check(_game.shift_scores == [1, 1, 1] and _game.critic == null, "o crítico que desiste vale por três")
	_game.shift_scores.clear()
	var table: Table = _game.tables[0]
	_game.critic = _seat(table, 1)
	table.take_order(Catalog.recipe("prato_executivo"))
	table.order.update(100.0)
	table.pick_up_order()
	table.serve(_game._create_table_meal(table.position))
	table.update(Table.EATING_TIME)
	table.update(Table.LEAVING_TIME)
	_check(_game.shift_scores.size() == 3 and _game.shift_scores[0] >= 4, "a nota boa dele também")
	table.reset()


func _test_full_queue() -> void:
	_game.guest_queue.clear()
	_game.shift_scores.clear()
	for _index in range(3):
		_game._spawn_waiting_group()
	var lost: int = _game.lost_groups
	_game.arrivals = [10.0] as Array[float]
	_game.shift_time_left = 120.0 - 12.0
	_game._update_arrivals()
	_check(_game.arrivals.size() == 1 and _game.lost_groups == lost, "com a fila cheia, o próximo espera uma vaga")
	_game.shift_time_left = 120.0 - 17.0
	_game._update_arrivals()
	_check(_game.arrivals.is_empty() and _game.lost_groups == lost + 1, "e desiste se ela não aparece")


func _test_next_day() -> void:
	var today: DayPlan = _game.plan
	GameState.finish_day(10, 5)
	_check(_game.plan == today and GameState.day_plan != today, "o resumo ainda mostra o dia que acabou")
	_game.shift_finished = true
	_game._update_hud()
	_game._restart_shift()
	_check(_game.plan == GameState.day_plan and _game.demand_served == 0 and not _game.plan.event_id.is_empty(), "o dia seguinte traz o plano novo")
