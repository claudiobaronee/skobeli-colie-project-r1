extends SceneTree
## Testes da progressão: despensa, quadro do cardápio, fornecedor, save e um
## pedido de verdade no salão gastando a despensa.
## Rodar: godot --headless --path . -s tests/test_progression.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	await process_frame
	_test_recipe_portions()
	_test_menu_choice()
	_test_game_state()
	_test_old_menu_save()
	_test_upgrades()
	_test_reputation()
	await _test_order_uses_pantry()
	await _test_tables_in_room()
	print("progressão: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _test_reputation() -> void:
	_check(Reputation.group_score(1.0, false, 0) == 5, "atendimento sem espera dá nota 5")
	_check(Reputation.group_score(0.0, false, 0) == 1, "atendimento no limite dá nota 1")
	_check(Reputation.group_score(0.5, true, 0) == 4, "a cerveja servida soma um ponto")
	_check(Reputation.group_score(0.5, false, 2) == 2, "sujeira perto da mesa tira um ponto")
	_check(Reputation.group_score(1.0, true, 0) == 5, "a nota não passa de 5")
	var scores: Array[int] = [5, 4, Reputation.GAVE_UP_SCORE]
	_check(Reputation.day_stars(scores) == 3, "as estrelas do dia são a média das notas")
	_check(Reputation.day_stars([] as Array[int]) == 0, "sem grupos, nenhuma estrela")
	_check(is_equal_approx(Reputation.rating([] as Array[int]), Reputation.NEUTRAL_RATING), "taverna nova tem avaliação neutra")
	var history: Array[int] = [0, 1, 5]
	_check(is_equal_approx(Reputation.rating(history), (5.0 * 3.0 + 1.0 * 2.0) / 6.0), "o dia mais recente pesa mais")
	_check(is_equal_approx(Reputation.tip_multiplier(5.0), 1.2) and is_equal_approx(Reputation.tip_multiplier(1.0), 0.8), "cada estrela de avaliação mexe 10% na gorjeta")
	_check(is_equal_approx(Reputation.tip_multiplier(Reputation.NEUTRAL_RATING), 1.0), "avaliação neutra não mexe na gorjeta")
	# Perfil fixo por modelo: o grupo todo vem dos modelos do seu perfil.
	for profile in [GuestGroup.PROFILE_HURRIED, GuestGroup.PROFILE_RELAXED]:
		var models := GuestGroup.models_for(profile)
		var guests := GuestGroup.new(2, profile, 4, models, {})
		var same_profile := guests.member_paths.size() == 4
		for path in guests.member_paths:
			same_profile = same_profile and models.has(path)
		_check(same_profile, "o grupo %s vem só dos modelos do perfil" % profile)
	_check(GuestGroup.models_for(GuestGroup.PROFILE_HURRIED).has(GuestGroup.CHARACTER_DIR + "Barbarian.glb"), "o bárbaro é barulhento")
	_check(GuestGroup.models_for(GuestGroup.PROFILE_RELAXED).has(GuestGroup.CHARACTER_DIR + "Mage.glb"), "o mago é silencioso")
	# O grupo guarda a paciência que sobrou em cada etapa.
	var group := GuestGroup.new(1, GuestGroup.PROFILE_RELAXED, 2, [] as Array[String], {})
	group.patience = group.max_patience * 0.5
	group.finish_stage()
	group.finish_stage()
	_check(is_equal_approx(group.average_patience(), 0.5), "média da paciência das etapas")


func _test_recipe_portions() -> void:
	var executive := Catalog.recipe("prato_executivo")
	_check(executive != null, "o executivo existe no catálogo")
	_check(executive.portions_in({"arroz": 3, "feijoada": 4, "carne": 5}) == 3, "porções limitadas pelo ingrediente que falta")
	_check(executive.portions_in({}) == 0, "despensa vazia não dá porção")
	_check(Catalog.recipes().size() == Catalog.RECIPE_PATHS.size(), "todas as receitas carregam")
	_check(Catalog.ingredients().size() == Catalog.INGREDIENT_PATHS.size(), "todos os ingredientes carregam")


func _test_menu_choice() -> void:
	var menu := Menu.from_board([Catalog.recipe("ensopado_de_cogumelo"), Catalog.recipe("prato_executivo")])
	_check(menu.dishes[0].id == "prato_executivo", "o cardápio fica do mais rápido ao mais demorado")
	var only_executive := {"arroz": 4, "feijoada": 4, "carne": 4}
	for i in range(20):
		var dish := menu.choose_for(GuestGroup.PROFILE_RELAXED, 2, only_executive)
		_check(dish != null and dish.id == "prato_executivo", "prato esgotado não é escolhido")
	_check(menu.choose_for(GuestGroup.PROFILE_HURRIED, 5, only_executive) == null, "sem porções para o grupo todo, nada é escolhido")


func _test_game_state() -> void:
	GameState.new_game()
	var start_coins: int = GameState.coins
	var rice := Catalog.ingredient("arroz")
	_check(GameState.buy_pack(rice), "compra no fornecedor")
	_check(GameState.coins == start_coins - GameState.pack_price(rice), "a compra sai do cofre")
	_check(GameState.stock("arroz") == GameState.START_PANTRY["arroz"] + GameState.SUPPLIER_PACK, "a compra entra na despensa")
	_check(not GameState.buy_pack(Catalog.ingredient("cogumelo_das_cavernas")), "ingrediente da masmorra não se compra")
	_check(not GameState.toggle_on_board("ensopado_de_cogumelo"), "receita desconhecida não entra no quadro")
	_check(GameState.toggle_on_board("prato_executivo") and not GameState.is_on_board("prato_executivo"), "tira um prato do quadro")
	_check(GameState.toggle_on_board("prato_executivo") and GameState.is_on_board("prato_executivo"), "põe o prato de volta")
	GameState.finish_day(55, 2)
	_check(GameState.day == 2 and GameState.reputation == 2, "o dia avança e as estrelas viram reputação")
	_check(GameState.star_history == [2] and is_equal_approx(GameState.rating(), 2.0), "as estrelas do dia entram na avaliação")
	var saved := JSON.stringify(GameState.to_dict())
	# Muda só na memória, sem salvar, e carrega o que está no arquivo.
	GameState.coins = 0
	GameState.pantry = {}
	GameState.menu_board.clear()
	_check(GameState.load_game(), "o save carrega")
	_check(JSON.stringify(GameState.to_dict()) == saved, "o save devolve o mesmo estado")


## Um save da versão 3, com o cardápio e a despensa antigos.
func _test_old_menu_save() -> void:
	GameState.from_dict({
		"version": 3,
		"pantry": {"pao": 7, "carne": 2, "legumes": 4},
		"known_recipes": ["hamburguer", "prato_executivo", "jantar_especial", "ensopado_de_cogumelo"],
		"menu_board": ["hamburguer", "jantar_especial", "ensopado_de_cogumelo"],
	})
	_check(GameState.stock("arroz") == 7 and not GameState.pantry.has("pao"), "o pão do save antigo vira arroz")
	_check(GameState.stock("feijoada") == GameState.START_PANTRY["feijoada"], "o save antigo ganha feijoada")
	_check(GameState.stock("carne") == 2 and GameState.stock("legumes") == 4, "o resto da despensa não muda")
	_check(GameState.known_recipes == (["prato_executivo", "ensopado_de_cogumelo"] as Array[String]), "os pratos removidos somem das receitas")
	_check(GameState.menu_board == (["prato_executivo", "ensopado_de_cogumelo"] as Array[String]), "o executivo entra na lousa do save antigo")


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
	var order := Order.new(1, Catalog.recipe("prato_executivo"), 2)
	_check(is_equal_approx(order.prep_total, order.dish.prep_time * stove.prep_multiplier), "o pedido usa o tempo com o fogão")
	GameState.move_table(0, Vector2(5.0, 4.0))
	var saved := JSON.stringify(GameState.to_dict())
	GameState.upgrades.clear()
	GameState.table_layout.clear()
	GameState.load_game()
	_check(JSON.stringify(GameState.to_dict()) == saved, "melhorias e mesas ficam no save")
	_check(is_equal_approx(GameState.table_layout[0]["x"], 5.0), "a mesa movida fica no lugar novo")
	while GameState.table_layout.size() < GameState.max_tables():
		GameState.table_layout.append({"x": 0.0, "z": 0.0, "capacity": 2})
	_check(GameState.why_not_buy(small) != "", "com o salão cheio não compra mais mesa")
	# Modo debug: compra sem gastar e sem reputação.
	GameState.coins = 0
	GameState.reputation = 0
	GameState.table_layout = GameState.START_TABLES.duplicate(true)
	GameState.toggle_debug()
	_check(GameState.buy_table(big, Vector2(1.0, 1.0)) and GameState.coins == 0, "no modo debug compra sem gastar")
	GameState.toggle_debug()
	_check(not GameState.buy_table(big, Vector2(1.0, 1.0)), "sem o modo debug volta a pedir moedas")
	_test_debug_mode()
	# Um save da versão 2: as estrelas eram de 0 a 3 e passam a valer de 0 a 5.
	GameState.from_dict({"version": 2, "reputation": 6})
	_check(GameState.reputation == 10 and GameState.star_history.is_empty(), "reputação antiga vai para a escala de 5 estrelas")
	# Um save da versão 1, com as mesas de lugar fixo.
	GameState.from_dict({"version": 1, "upgrades": ["mesa_parede_direita", "fogao_a_lenha"]})
	_check(GameState.table_layout.size() == GameState.START_TABLES.size() + 1 and GameState.owns("fogao_a_lenha"), "save antigo vira o formato novo")
	# Ampliações: uma depois da outra, alargam o salão e deixam mais mesas.
	GameState.new_game()
	GameState.coins = 1000
	GameState.reputation = 20
	var wing := Catalog.upgrade("ampliacao_1")
	var hall := Catalog.upgrade("ampliacao_2")
	_check(is_equal_approx(GameState.room_width(), GameState.ROOM_DEPTH), "o salão começa sem ampliação")
	_check(not GameState.buy_upgrade(hall), "a segunda ampliação pede a primeira")
	GameState.minerals["madeira"] = 200
	_check(GameState.buy_upgrade(wing) and is_equal_approx(GameState.room_width(), GameState.ROOM_DEPTH + wing.room_extra), "a ampliação alarga o salão")
	_check(GameState.max_tables() == GameState.MAX_TABLES + wing.extra_tables, "a ampliação deixa mais mesas")
	_check(GameState.buy_upgrade(hall) and not GameState.buy_upgrade(wing), "cada ampliação se compra uma vez")


func _test_tables_in_room() -> void:
	GameState.new_game()
	GameState.coins = 1000
	GameState.reputation = 10
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	_check(scene.planning and not scene.menu_panel.is_open(), "o dia começa sem painel aberto")
	_check(scene.tables.size() == 6, "o salão começa com 6 mesas")
	# Comprar uma mesa: ela segue o garçom e só é paga quando ele a deixa.
	scene.player.global_position = Vector3(8.0, 0.0, 6.0)
	scene.player.rotation.y = 0.0
	var coins_before: int = GameState.coins
	scene._start_buying_table(Catalog.upgrade("mesa_2_lugares"))
	_check(not scene.placing["valid"], "não cabe em cima das outras mesas: %s" % [scene.placing["spot"]])
	# Encostada no balcão, não: o corredor do balcão fica livre.
	scene.player.global_position = Vector3(14.5, 0.0, 9.5)
	scene._update_placement()
	_check(not scene.placing["valid"], "não tapa o corredor do balcão: %s" % [scene.placing["spot"]])
	# Na porta da fila, não.
	scene.player.global_position = Vector3(2.5, 0.0, 6.0)
	scene.player.rotation.y = PI
	scene._update_placement()
	_check(not scene.placing["valid"], "não tapa a porta: %s %s" % [scene.placing["spot"], scene.placing["problem"]])
	scene.player.global_position = Vector3(12.8, 0.0, 3.5)
	scene.player.rotation.y = PI * 0.5
	scene._update_placement()
	_check(scene.placing["valid"], "cabe na ponta direita do salão: %s %s" % [scene.placing["spot"], scene.placing["problem"]])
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
	# Ampliar o salão: a parede da direita vai para longe e cabe mesa lá.
	await physics_frame
	again.player.global_position = Vector3(15.0, 0.0, 6.0)
	again.player.rotation.y = PI * 0.5
	again._start_buying_table(Catalog.upgrade("mesa_2_lugares"))
	_check(not again.placing["valid"], "sem ampliação a mesa não passa da parede: %s" % [again.placing["spot"]])
	again._cancel_placement()
	var wing := Catalog.upgrade("ampliacao_1")
	GameState.minerals["madeira"] = 200
	_check(GameState.buy_upgrade(wing), "compra a ampliação")
	again._on_upgrade_bought(wing)
	await physics_frame
	_check(is_equal_approx(again.room_width, GameState.ROOM_DEPTH + wing.room_extra), "o salão fica mais largo")
	again.player.global_position = Vector3(16.5, 0.0, 6.0)
	again._start_buying_table(Catalog.upgrade("mesa_2_lugares"))
	_check(again.placing["valid"], "na parte nova do salão cabe mesa: %s %s" % [again.placing["spot"], again.placing["problem"]])
	again._cancel_placement()
	# A imagem do baú monta sem erro para todas as melhorias.
	for upgrade in Catalog.upgrades():
		var preview := UpgradePreview.make(upgrade, Vector2i(64, 40))
		_check(preview.get_child_count() == 1, "imagem de %s" % upgrade.id)
		preview.free()
	again.upgrade_panel.open()
	await process_frame
	_check(again.upgrade_panel._cards.get_child_count() == Catalog.upgrades().size(), "o baú mostra um cartão por melhoria")
	again.upgrade_panel.close()
	# A bancada de trabalho lá fora: perto dela, E abre o craft, que gasta o
	# que está no baú de casa.
	_check(again.find_child("Workbench", true, false) != null, "a bancada de trabalho fica do lado de fora")
	again.player.global_position = again.WORKBENCH_SPOT
	_check(again._get_available_action().get("kind") == "workbench", "perto da bancada, a ação é usar a bancada")
	GameState.minerals["pedra"] = 5
	again.workbench_panel.open()
	await process_frame
	var pickaxe := Catalog.tool("picareta_de_pedra")
	_check(again.workbench_panel.find_child("Craft_picareta_de_pedra", true, false) != null, "a bancada mostra a picareta de pedra")
	_check(again.workbench_panel.craft(pickaxe) and GameState.tool_count(pickaxe.id) == 1, "a bancada fabrica a picareta com as pedras de casa")
	_check(GameState.mineral_stock("pedra") == 0 and GameState.hotbar.has(pickaxe.id), "gasta as pedras e a picareta vai para a barra")
	_check(not again.workbench_panel.craft(Catalog.tool("tocha_de_carvao")), "sem carvão não sai tocha")
	again.workbench_panel.close()
	again.queue_free()
	await process_frame


func _test_order_uses_pantry() -> void:
	GameState.new_game()
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	_check(scene.planning, "o turno começa antes de abrir o salão")
	scene._try_open_restaurant()
	_check(not scene.planning and scene.menu.dishes.size() == GameState.START_RECIPES.size(), "abrir o salão monta o cardápio do quadro")
	scene._spawn_waiting_group()
	var group: GuestGroup = scene.guest_queue.groups()[0]
	# E na fila: o grupo sai da fila e segue o garçom; E na porta o devolve.
	scene._lead_group(group)
	_check(scene.escorted == group and scene.guest_queue.is_empty(), "o grupo sai da fila e segue o garçom")
	scene._return_escorted()
	_check(scene.escorted == null and scene.guest_queue.position_of(group) == 1, "o grupo volta para o começo da fila")
	scene._lead_group(group)
	scene._update_escorted(0.1)
	# O jogador escolhe a mesa: aqui, a última de quatro lugares (o jogo
	# escolheria a menor que serve).
	var table: Table = null
	for candidate in scene.tables:
		if candidate.capacity == 4:
			table = candidate
	scene._seat_escorted(table)
	_check(table != null and table.group == group and scene.escorted == null, "o grupo senta na mesa escolhida")
	# Barulho: um grupo barulhento na mesa ao lado apressa só o silencioso.
	var neighbor: Table = null
	for candidate in scene.tables:
		if candidate != table and candidate.is_free() and candidate.position.distance_to(table.position) < scene.NOISE_RANGE:
			neighbor = candidate
	var noisy := GuestGroup.new(90, GuestGroup.PROFILE_HURRIED, 1, [] as Array[String], {})
	if neighbor != null:
		neighbor.seat(noisy)
	var expected_noise := 0 if group.is_noisy() else 1
	_check(neighbor != null and scene._noisy_neighbors(table) == expected_noise, "barulho do vizinho incomoda só o silencioso")
	_check(neighbor != null and scene._noisy_neighbors(neighbor) == 0, "o barulhento não se incomoda")
	if neighbor != null:
		neighbor.group = null
		neighbor.state = Table.State.FREE
	if table == null:
		return
	var before: Dictionary = GameState.pantry.duplicate()
	# Sem ingredientes para todos, o grupo sai sem a poeira de quem perde a paciência.
	var unserved_table: Table = null
	for candidate in scene.tables:
		if candidate.is_free():
			unserved_table = candidate
	var unserved := GuestGroup.new(91, GuestGroup.PROFILE_RELAXED, 2, GuestGroup.models_for(GuestGroup.PROFILE_RELAXED), {})
	unserved.enter_queue(scene)
	unserved.sit_at(scene, unserved_table.position_3d())
	unserved_table.seat(unserved)
	var children_before: int = scene.get_child_count()
	GameState.pantry = {}
	scene._interact_with_table(unserved_table)
	GameState.pantry = before.duplicate()
	_check(unserved_table.is_free() and scene.lost_groups == 1, "sem ingredientes, o grupo sai e conta como perdido")
	_check(scene.get_child_count() == children_before, "quem sai por falta de ingredientes não vira poeira")
	_check(scene.hud._notice.visible and scene.hud._notice.text.contains("ingredientes"), "a falta de ingredientes aparece num aviso")
	scene.lost_groups = 0
	scene.shift_scores.clear()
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
		_check(group.stage_patience.size() == 2, "sentar e pedir fecham duas etapas de paciência")
		# Servido sem espera, o grupo come, sai e dá a nota do atendimento.
		var meal := Node3D.new()
		scene.add_child(meal)
		table.order.update(table.order.prep_total + 0.1)
		table.pick_up_order()
		# Sem cerveja pedida: quem a espera fica 3 s a mais (tests/test_beer.gd).
		table.wanted_drink = Drink.NONE
		table.serve(meal)
		table.update(Table.EATING_TIME + 0.1)
		table.update(Table.LEAVING_TIME + 0.1)
		_check(table.state == Table.State.DIRTY and scene.shift_scores.size() == 1, "quem sai deixa uma nota")
		_check(scene.shift_scores[0] >= Reputation.HAPPY_SCORE if scene.shift_scores.size() > 0 else false, "atendimento rápido deixa o grupo feliz")
	scene.queue_free()
	await process_frame


## O F1 libera tudo sem limite, e ao desligar volta o que o jogador tinha.
func _test_debug_mode() -> void:
	GameState.new_game()
	var before := JSON.stringify(GameState.to_dict())
	var stew := Catalog.recipe("ensopado_de_cogumelo")
	GameState.toggle_debug()
	for recipe in Catalog.recipes():
		_check(GameState.knows(recipe.id) and GameState.portions_available(recipe) > 0, "no modo debug dá para servir " + recipe.id)
	for mineral in Catalog.minerals():
		_check(GameState.mineral_stock(mineral.id) > 0, "no modo debug há " + mineral.id)
	for item in Catalog.tools():
		_check(GameState.tool_count(item.id) > 0, "no modo debug há " + item.id)
	# São mais ferramentas do que espaços: ficam as das eras mais novas.
	for tool_id in ["espada_velha", "tocha_de_carvao", "espada_de_ferro", "picareta_de_prata", "espada_de_prata"]:
		_check(GameState.hotbar.has(tool_id), "no modo debug a barra tem " + tool_id)
	_check(Menu.from_board([stew] as Array[RecipeData]).choose_for(GuestGroup.PROFILE_HURRIED, 2, GameState.usable_pantry()) != null, "no modo debug o cliente pode pedir qualquer prato")
	_check(GameState.why_not_buy(Catalog.upgrade("ampliacao_2")) == "", "no modo debug a segunda ampliação não pede a primeira")
	_check(GameState.consume(stew, 4), "no modo debug servir não gasta")
	_check(GameState.use_tool("tocha_de_carvao"), "no modo debug a tocha não gasta")
	_check(GameState.buy_pack(Catalog.ingredient("carne")), "no modo debug o fornecedor não muda a despensa")
	_check(GameState.toggle_on_board(stew.id), "no modo debug a receita vai para a lousa")
	_check(GameState.equip_armor("ferro_elmo"), "no modo debug veste qualquer peça")
	_check(GameState.is_invincible(), "o modo debug começa sem dano")
	GameState.toggle_debug_damage()
	_check(not GameState.is_invincible(), "o F2 liga o dano")
	GameState.toggle_debug()
	_check(JSON.stringify(GameState.to_dict()) == before, "sem o modo debug volta o que ele tinha")
	GameState.load_game()
	_check(JSON.stringify(GameState.to_dict()) == before, "e o save também")
	# O que a masmorra traz com o debug ligado soma no que ele tem de verdade.
	GameState.toggle_debug()
	GameState.bring_home({"carne": 2, "pedra": 3}, false)
	GameState.toggle_debug()
	_check(GameState.stock("carne") == int(GameState.START_PANTRY["carne"]) + 2 and GameState.mineral_stock("pedra") == 3, "o saque não soma no estoque sem limite")
	GameState.new_game()
	GameState.coins = 0
