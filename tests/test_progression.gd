extends SceneTree
## Testes da progressão: despensa, quadro do cardápio, fornecedor, save e um
## pedido de verdade no salão gastando a despensa.
## Rodar: godot --headless --path . -s tests/test_progression.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0


func _initialize() -> void:
	await process_frame
	_test_recipe_portions()
	_test_menu_choice()
	_test_game_state()
	_test_upgrades()
	await _test_order_uses_pantry()
	await _test_tables_in_room()
	print("progressão: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _test_recipe_portions() -> void:
	var burger := Catalog.recipe("hamburguer")
	_check(burger != null, "o hambúrguer existe no catálogo")
	_check(burger.portions_in({"pao": 3, "carne": 5}) == 3, "porções limitadas pelo ingrediente que falta")
	_check(burger.portions_in({}) == 0, "despensa vazia não dá porção")
	_check(Catalog.recipes().size() == Catalog.RECIPE_PATHS.size(), "todas as receitas carregam")
	_check(Catalog.ingredients().size() == Catalog.INGREDIENT_PATHS.size(), "todos os ingredientes carregam")


func _test_menu_choice() -> void:
	var menu := Menu.from_board([Catalog.recipe("jantar_especial"), Catalog.recipe("hamburguer")])
	_check(menu.dishes[0].id == "hamburguer", "o cardápio fica do mais rápido ao mais demorado")
	var only_burger := {"pao": 4, "carne": 4}
	for i in range(20):
		var dish := menu.choose_for(GuestGroup.PROFILE_RELAXED, 2, only_burger)
		_check(dish != null and dish.id == "hamburguer", "prato esgotado não é escolhido")
	_check(menu.choose_for(GuestGroup.PROFILE_HURRIED, 5, only_burger) == null, "sem porções para o grupo todo, nada é escolhido")


func _test_game_state() -> void:
	GameState.new_game()
	var start_coins: int = GameState.coins
	var bread := Catalog.ingredient("pao")
	_check(GameState.buy_pack(bread), "compra no fornecedor")
	_check(GameState.coins == start_coins - GameState.pack_price(bread), "a compra sai do cofre")
	_check(GameState.stock("pao") == GameState.START_PANTRY["pao"] + GameState.SUPPLIER_PACK, "a compra entra na despensa")
	_check(not GameState.buy_pack(Catalog.ingredient("cogumelo_das_cavernas")), "ingrediente da masmorra não se compra")
	_check(not GameState.toggle_on_board("ensopado_de_cogumelo"), "receita desconhecida não entra no quadro")
	_check(GameState.toggle_on_board("hamburguer") and not GameState.is_on_board("hamburguer"), "tira um prato do quadro")
	_check(GameState.toggle_on_board("hamburguer") and GameState.is_on_board("hamburguer"), "põe o prato de volta")
	GameState.finish_day(55, 2)
	_check(GameState.day == 2 and GameState.reputation == 2, "o dia avança e as estrelas viram reputação")
	var saved := JSON.stringify(GameState.to_dict())
	# Muda só na memória, sem salvar, e carrega o que está no arquivo.
	GameState.coins = 0
	GameState.pantry = {}
	GameState.menu_board.clear()
	_check(GameState.load_game(), "o save carrega")
	_check(JSON.stringify(GameState.to_dict()) == saved, "o save devolve o mesmo estado")


func _test_upgrades() -> void:
	GameState.new_game()
	var small := Catalog.upgrade("mesa_2_lugares")
	var big := Catalog.upgrade("mesa_4_lugares")
	var stove := Catalog.upgrade("fogao_a_lenha")
	_check(Catalog.upgrades().size() == Catalog.UPGRADE_PATHS.size(), "todas as melhorias carregam")
	_check(GameState.table_layout.size() == GameState.START_TABLES.size(), "o salão começa com as mesas iniciais")
	GameState.coins = small.cost - 1
	_check(not GameState.buy_table(small, Vector2(14.5, 3.5)), "sem moedas não compra")
	GameState.coins = 1000
	_check(GameState.buy_table(small, Vector2(14.5, 3.5)), "compra a mesa")
	_check(GameState.buy_table(small, Vector2(14.5, 10.0)), "mesas se compram mais de uma vez")
	_check(GameState.coins == 1000 - 2 * small.cost, "as mesas saem do cofre")
	_check(not GameState.buy_table(big, Vector2(1.0, 1.0)), "sem reputação não compra")
	_check(not GameState.buy_upgrade(small), "mesa não se compra sem lugar")
	GameState.reputation = stove.min_reputation
	_check(GameState.buy_upgrade(stove), "compra o fogão com reputação")
	_check(not GameState.buy_upgrade(stove), "o fogão só se compra uma vez")
	_check(is_equal_approx(GameState.prep_multiplier(), stove.prep_multiplier), "o fogão acelera o preparo")
	var order := Order.new(1, Catalog.recipe("hamburguer"), 2)
	_check(is_equal_approx(order.prep_total, 4.0 * stove.prep_multiplier), "o pedido usa o tempo com o fogão")
	GameState.move_table(0, Vector2(5.0, 4.0))
	var saved := JSON.stringify(GameState.to_dict())
	GameState.upgrades.clear()
	GameState.table_layout.clear()
	GameState.load_game()
	_check(JSON.stringify(GameState.to_dict()) == saved, "melhorias e mesas ficam no save")
	_check(is_equal_approx(GameState.table_layout[0]["x"], 5.0), "a mesa movida fica no lugar novo")
	while GameState.table_layout.size() < GameState.MAX_TABLES:
		GameState.table_layout.append({"x": 0.0, "z": 0.0, "capacity": 2})
	_check(GameState.why_not_buy(small) != "", "com o salão cheio não compra mais mesa")
	# Um save da versão 1, com as mesas de lugar fixo.
	GameState.from_dict({"version": 1, "upgrades": ["mesa_parede_direita", "fogao_a_lenha"]})
	_check(GameState.table_layout.size() == GameState.START_TABLES.size() + 1 and GameState.owns("fogao_a_lenha"), "save antigo vira o formato novo")


func _test_tables_in_room() -> void:
	GameState.new_game()
	GameState.coins = 1000
	GameState.reputation = 10
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	_check(scene.planning and not scene.menu_panel.is_open(), "o dia começa sem painel aberto")
	_check(scene.tables.size() == 6, "o salão começa com 6 mesas")
	# Comprar uma mesa: ela segue o garçom e só é paga quando ele a deixa.
	scene.player.global_position = Vector3(8.0, 0.0, 6.0)
	scene.player.rotation.y = PI * 0.5
	var coins_before: int = GameState.coins
	scene._start_buying_table(Catalog.upgrade("mesa_2_lugares"))
	_check(not scene.placing["valid"], "não cabe em cima das outras mesas")
	scene.player.global_position = Vector3(12.3, 0.0, 3.5)
	scene._update_placement()
	_check(scene.placing["valid"], "cabe na ponta direita do salão: %s" % [scene.placing["spot"]])
	scene._confirm_placement()
	_check(scene.tables.size() == 7 and scene.placing.is_empty(), "a mesa comprada fica no salão")
	_check(GameState.coins == coins_before - 60, "a mesa é paga ao ser deixada")
	# Mover uma mesa que já existe e desistir devolve ao lugar.
	var first: Table = scene.tables[0]
	var origin: Vector2 = first.position
	scene._start_moving_table(first)
	scene._cancel_placement()
	_check(first.position == origin and scene.table_rigs[0].position == Vector3(origin.x, 0.0, origin.y), "cancelar devolve a mesa")
	scene.queue_free()
	await process_frame
	var again: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(again)
	await process_frame
	_check(again.tables.size() == 7, "a mesa comprada continua no dia seguinte")
	again.queue_free()
	await process_frame


func _test_order_uses_pantry() -> void:
	GameState.new_game()
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	_check(scene.planning, "o turno começa antes de abrir o salão")
	scene._try_open_restaurant()
	_check(not scene.planning and scene.menu.dishes.size() == 3, "abrir o salão monta o cardápio do quadro")
	scene._spawn_waiting_group()
	var group: GuestGroup = scene.guest_queue.groups()[0]
	scene._seat_group(group)
	var table: Table = null
	for candidate in scene.tables:
		if candidate.group == group:
			table = candidate
	_check(table != null, "o grupo senta")
	if table == null:
		return
	var before: Dictionary = GameState.pantry.duplicate()
	scene._interact_with_table(table)
	_check(table.order != null, "o pedido é anotado")
	if table.order != null:
		var used: int = 0
		for ingredient_id in before:
			used += int(before[ingredient_id]) - GameState.stock(ingredient_id)
		var expected: int = 0
		for amount in table.order.dish.ingredients.values():
			expected += int(amount) * group.size
		_check(used == expected, "o pedido gasta da despensa uma porção por pessoa")
	scene.queue_free()
	await process_frame
