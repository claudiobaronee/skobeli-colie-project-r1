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
	await _test_order_uses_pantry()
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


func _test_order_uses_pantry() -> void:
	GameState.new_game()
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	_check(scene.planning, "o turno começa no quadro do dia")
	scene.day_board.close()
	scene._open_restaurant()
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
