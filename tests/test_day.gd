extends SceneTree
## Testes do plano do dia: o prato em alta, que é sempre um que dá para fazer, os
## eventos, o movimento que cresce com a avaliação e as mesas, e o turno que
## paga mais pelo prato em alta.
## Rodar: godot --headless --path . -s tests/test_day.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0
var _game: Node


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
	GameState.new_game()
	await process_frame
	_test_hot_dish()
	_test_events()
	_test_traffic()
	_test_odds()
	_test_save()
	GameState.new_game()
	GameState.pantry["cogumelo_das_cavernas"] = 40
	GameState.pantry["legumes"] = 40
	GameState.known_recipes.append("ensopado_de_cogumelo")
	GameState.menu_board = ["prato_executivo", "ensopado_de_cogumelo"]
	GameState.day_plan = _plan("ensopado_de_cogumelo", "critico")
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


func _plan(recipe_id: String, event_id := "") -> DayPlan:
	return DayPlan.from_dict({"recipe": recipe_id, "event": event_id, "rush_start": 0.4, "rush_strength": 1.8})


func _test_hot_dish() -> void:
	var start: Array[String] = ["prato_executivo"]
	var some: Array[String] = ["prato_executivo", "ensopado_de_cogumelo", "peixe_cego_na_brasa"]
	var seen: Dictionary = {}
	var previous: DayPlan = null
	for day in range(1, 200):
		_check(DayPlan.make(day, 7, start).recipe_id == "prato_executivo", "sem receitas da masmorra, pedem o executivo")
		var plan := DayPlan.make(day, 7, some, previous)
		seen[plan.recipe_id] = true
		_check(some.has(plan.recipe_id), "dia %d: pede receita conhecida" % day)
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
		if day < DayPlan.FIRST_EVENT_DAY:
			_check(plan.event_id.is_empty(), "os primeiros dias não têm evento")
		if day == DayPlan.FIRST_EVENT_DAY:
			_check(not plan.event_id.is_empty(), "o terceiro dia sempre tem")
		if previous != null and not plan.event_id.is_empty():
			_check(plan.event_id != previous.event_id, "evento não se repete em seguida")
		seen[plan.event_id] = true
		previous = plan
	_check(seen.size() == DayPlan.EVENTS.size() + 1, "todos os eventos aparecem, e há dias sem nenhum")


func _test_traffic() -> void:
	var plan := _plan("prato_executivo")
	_check(_groups(plan, 3.0, 0, 6) == 10, "a taverna nova tem 10 grupos")
	_check(_groups(plan, 5.0, 0, 10) > _groups(plan, 3.0, 0, 10), "a avaliação traz gente")
	_check(_groups(plan, 5.0, 100, 14) > _groups(plan, 5.0, 0, 14), "a reputação também")
	_check(_groups(plan, 5.0, 100, 10) > _groups(plan, 5.0, 100, 6), "mais mesas, mais gente")
	_check(Traffic.new(plan, 5.0, 100, 6).needs_tables() and not Traffic.new(plan, 3.0, 0, 6).needs_tables(), "avisa quando faltam mesas")
	_check(_groups(plan, 0.0, 0, 1) == Traffic.MIN_GROUPS, "mesmo mal avaliada, vem alguém")
	_check(_groups(_plan("", "feira"), 3.0, 0, 6) == 13, "a feira traz mais gente")
	for strength in [1.4, 1.8]:
		plan.rush_strength = strength
		var times := Traffic.arrival_times(plan, 20, 120.0)
		var rush := times.filter(func(time: float) -> bool: return Traffic.is_rush(plan, (time - 2.0) / 118.0)).size()
		_check(times.size() == 20 and is_equal_approx(times[0], 2.0) and times[19] < 120.0, "todos chegam dentro do turno")
		for index in range(1, times.size()):
			_check(times[index] > times[index - 1], "um depois do outro")
		_check(absi(rush - roundi(20.0 * 0.3 * strength)) <= 1, "o rush aperta (%d de 20)" % rush)


func _groups(plan: DayPlan, rating: float, reputation: int, tables: int) -> int:
	return Traffic.new(plan, rating, reputation, tables).groups_today()


func _test_odds() -> void:
	var board: Array[RecipeData] = [Catalog.recipe("prato_executivo"), Catalog.recipe("ensopado_de_cogumelo"), Catalog.recipe("peixe_cego_na_brasa")]
	var menu := Menu.from_board(board)
	var pantry := {}
	for dish in board:
		for ingredient_id in dish.ingredients:
			pantry[ingredient_id] = 50
	var normal := OrderOdds.new(menu)
	for dish in board:
		var hot := OrderOdds.new(menu, _plan(dish.id))
		var place := menu.dishes.find(dish)
		for profile in [GuestGroup.PROFILE_HURRIED, GuestGroup.PROFILE_RELAXED]:
			var before := normal.chances(profile, 2, pantry)
			var after := hot.chances(profile, 2, pantry)
			_check(after[place] > before[place] and after[place] < 1.0, "%s em alta é mais pedido, mas não só ele" % dish.id)
			_check(is_equal_approx(after[0] + after[1] + after[2], 1.0), "as chances somam 100%")
		_check(hot.chance_today(dish.id, pantry) > normal.chance_today(dish.id, pantry), "a lousa mostra a chance maior")
	pantry["peixe_cego"] = 2
	var short := OrderOdds.new(menu, _plan("peixe_cego_na_brasa")).chances(GuestGroup.PROFILE_RELAXED, 2, pantry)
	_check(short[menu.dishes.find(board[2])] == 0.0, "sem ingrediente, nem em alta é pedido")
	var party := OrderOdds.new(menu, _plan("", "barbaros"))
	_check(party.drink_chance() > normal.drink_chance(), "os bárbaros pedem mais bebida")
	var drinks := {}
	var party_drinks := {}
	for _index in range(200):
		drinks[normal.choose_drink(GuestGroup.PROFILE_RELAXED, true)] = true
		party_drinks[party.choose_drink(GuestGroup.PROFILE_RELAXED, true)] = true
	_check(drinks.has(Drink.TEA) and drinks.has(Drink.BEER) and drinks.has(Drink.NONE), "num dia comum saem chá, cerveja e nada")
	_check(party_drinks.has(Drink.BEER) and not party_drinks.has(Drink.TEA), "na festa dos bárbaros, só cerveja")
	var all: Array[String] = []
	for dish in Catalog.recipes():
		all.append(dish.id)
	_check(not DayPlan.can_ask(Drink.tea(), all), "o chá não vai para a lousa, então nunca fica em alta")
	_check(DayPlan.can_ask(Catalog.recipe("torta_de_ervas"), all) and DayPlan.can_ask(Catalog.recipe("banquete_do_rei"), all), "os pratos dos níveis 5 e 6 podem ficar em alta")
	# O sorteio segue as chances.
	seed(5)
	var picked := 0
	for _index in range(2000):
		if menu.choose_for(GuestGroup.PROFILE_HURRIED, 1, pantry, _plan("prato_executivo")).id == "prato_executivo":
			picked += 1
	var expected := OrderOdds.new(menu, _plan("prato_executivo")).chances(GuestGroup.PROFILE_HURRIED, 1, pantry)[menu.dishes.find(board[0])]
	_check(absf(float(picked) / 2000.0 - expected) < 0.05, "o sorteio segue a chance")


func _test_save() -> void:
	GameState.day_plan = _plan("prato_executivo", "feira")
	var saved := JSON.stringify(GameState.to_dict())
	GameState.from_dict(JSON.parse_string(saved))
	_check(JSON.stringify(GameState.to_dict()) == saved and GameState.day_plan.event_id == "feira", "o plano fica no save")
	var old: Dictionary = JSON.parse_string(saved)
	old.erase("day_plan")
	GameState.from_dict(old)
	_check(GameState.day_plan.recipe_id == "prato_executivo", "um save antigo ganha um plano")


func _test_note() -> void:
	_game._update_hud()
	var hud: Hud = _game.hud
	_check(hud._day_note.visible, "antes de abrir, o bilhete do dia aparece")
	var plan: DayPlan = _game.plan
	var list := plan.ingredients({"cogumelo_das_cavernas": 2})
	_check(int(list[0]["have"]) == 42 and int(list[0]["level"]) == 1, "o bilhete conta a despensa, a mochila e o nível")
	_check(plan.ingredients_from_level(1) == PackedStringArray(["cogumelo das cavernas"]) and plan.ingredients_from_level(2).is_empty(), "o nível certo é marcado")
	_game._open_restaurant()
	_game._update_hud()
	_check(not hud._day_note.visible, "aberto o salão, o bilhete some")
	_check(_game.arrivals.size() == 6 and _game.critic_in > 0, "os grupos do dia estão marcados, com o crítico no meio")


func _test_paying() -> void:
	var stew := Catalog.recipe("ensopado_de_cogumelo")
	var basic := Catalog.recipe("prato_executivo")
	var plan: DayPlan = _game.plan
	_check(plan.price_of(stew) == stew.price * 2 and plan.price_of(basic) == basic.price, "o prato da masmorra em alta vale o dobro")
	_check(_plan("prato_executivo").price_of(basic) == 24, "o que a vila vende, metade a mais")
	var portions := 0
	for _index in range(60):
		var table: Table = _game.tables[0]
		_seat(table, 2)
		_game._interact_with_table(table)
		var dish := table.order.dish
		_check(table.order.total_price() == plan.price_of(dish) * 2, "a conta usa o preço de hoje")
		if dish == stew:
			portions += 2
		table.order.update(table.order.prep_total)
		_game._pick_up_order(table)
		_game._interact_with_table(table)
		table.reset()
		GameState.pantry = {"cogumelo_das_cavernas": 40, "legumes": 40, "arroz": 40, "feijoada": 40, "carne": 40}
	_check(portions > 60 and _game.hot_served == portions, "a maioria pede o prato em alta, sem limite (%d de 120)" % portions)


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
	_check(_game.plan == GameState.day_plan and _game.hot_served == 0, "o dia seguinte traz o plano novo")
