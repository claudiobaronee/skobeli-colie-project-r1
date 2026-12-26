extends SceneTree
## Testes do lado de fora: o mapa (onde se pisa, o que nasce onde), a lenha, a
## colheita, a caça, a pesca, o enigma e o baú das ruínas, a madeira nas
## ampliações e na bancada, e o garçom indo até lá na cena principal.
## Rodar: godot --headless --path . -s tests/test_wilds.gd
## Sai com código 1 se algum teste falhar.

const SEED := 4242

var _failures := 0
var _game: Node3D


func _initialize() -> void:
	GameState.save_path = "user://save_teste.json"
	await process_frame
	_test_map()
	_test_fish_of_the_day()
	_test_state()
	_test_fishing_rules()
	_test_puzzles()
	_test_reward()
	_test_wood()
	await _test_scene()
	print("lado de fora: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _test_map() -> void:
	for width: float in [16.0, 24.0]:
		var trees := WildsMap.trees(SEED, width)
		_check(trees.size() == WildsMap.TREE_COUNT, "a floresta tem todas as árvores")
		_check(trees == WildsMap.trees(SEED, width), "as árvores ficam sempre no mesmo lugar")
		var plants := WildsMap.plants(SEED, width)
		_check(plants.size() == 16, "a floresta tem todas as plantas (%d)" % plants.size())
		for thing in trees + plants:
			var spot: Vector3 = thing["spot"]
			_check(WildsMap.is_dry(width, Vector2(spot.x, spot.z)) and WildsMap.trail_distance(width, Vector2(spot.x, spot.z)) > 0.5, "nada nasce na água nem na trilha")
		var bank := WildsMap.river_x(width, 20.0)
		_check(not WildsMap.is_dry(width, Vector2(bank, 20.0)), "não se pisa no meio do rio")
		_check(WildsMap.is_dry(width, Vector2(WildsMap.river_x(width, WildsMap.BRIDGE_Z), WildsMap.BRIDGE_Z)), "pela ponte se passa")
		_check(WildsMap.is_dry(width, Vector2(WildsMap.dock_end(width).x - 0.3, WildsMap.DOCK_Z)), "no trapiche se pisa")
		# Andando em linha reta contra o rio, ele nunca entra na água.
		var spot := Vector3(bank - 8.0, 0.0, 20.0)
		for _step in range(300):
			spot = WildsMap.keep_dry(width, spot, spot + Vector3(0.08, 0.0, 0.05))
			if not WildsMap.is_dry(width, Vector2(spot.x, spot.z)):
				_check(false, "o garçom entrou na água")
				break
		_check(spot.x < WildsMap.river_x(width, spot.z), "o rio segura o garçom")
		_check(spot.z > 22.0, "na margem ele desliza em vez de travar")


func _test_fish_of_the_day() -> void:
	var seen := {}
	var lists := {}
	for day in range(1, 41):
		var fish := WildsMap.fish_today(SEED, day)
		_check(fish == WildsMap.fish_today(SEED, day), "os peixes do dia não mudam no mesmo dia")
		_check(fish.has("lambari") and fish.size() >= 3 and fish.size() <= 4, "todo dia tem lambari e mais dois ou três")
		lists[str(fish)] = true
		for id in fish:
			seen[id] = true
			_check(Catalog.ingredient(id) != null and Catalog.ingredient(id).place == "rio", id + " é um ingrediente do rio")
	_check(seen.size() == WildsMap.FISH.size(), "todos os peixes aparecem em algum dia")
	_check(lists.size() >= 4, "os peixes mudam conforme o dia")


func _test_state() -> void:
	GameState.new_game()
	_check(GameState.wild_ready("arvore_1", WildsMap.TREE_REST), "no jogo novo tudo está lá")
	GameState.take_wild("arvore_1", {"madeira": 3})
	_check(GameState.mineral_stock("madeira") == 3 and GameState.stock("madeira") == 0, "a madeira fica com os materiais")
	_check(not GameState.wild_ready("arvore_1", WildsMap.TREE_REST), "a árvore cortada não dá lenha de novo")
	var learned := GameState.take_wild("peixe_0", {"lambari": 1})
	_check(learned.size() == 1 and learned[0].id == "lambari_frito" and GameState.knows("lambari_frito"), "o primeiro lambari ensina a receita")
	_check(GameState.take_wild("peixe_1", {"lambari": 1}).is_empty() and GameState.stock("lambari") == 2, "o segundo só vai para a despensa")
	_check(WildsMap.fish_left() == WildsMap.FISH_PER_DAY - 2, "os peixes de hoje acabam")
	GameState.load_game()
	_check(not GameState.wild_ready("arvore_1", WildsMap.TREE_REST) and GameState.stock("lambari") == 2, "o que se tirou fica no save")
	for _day in range(WildsMap.TREE_REST):
		GameState.finish_day(0, 0)
	_check(GameState.wild_ready("arvore_1", WildsMap.TREE_REST) and WildsMap.fish_left() == WildsMap.FISH_PER_DAY, "depois de uns dias a árvore volta")
	for recipe in Catalog.recipes():
		for ingredient_id in recipe.ingredients:
			_check(Catalog.ingredient(ingredient_id) != null, "%s leva um ingrediente que existe (%s)" % [recipe.name, ingredient_id])
	# O prato em alta nunca pede peixe que não está no rio.
	var known: Array[String] = ["prato_executivo", "truta_com_ervas", "dourado_na_brasa"]
	var hot := {}
	for day in range(1, 60):
		var plan := DayPlan.make(day, SEED, known)
		hot[plan.recipe_id] = true
		_check(WildsMap.fish_available(plan.recipe(), SEED, day), "o prato em alta tem os peixes de hoje")
	_check(hot.has("truta_com_ervas"), "os pratos do rio entram em alta")


## Puxa como um jogador atento: solta quando a linha estica.
func _reel_in(fishing: Fishing, limit: float) -> void:
	var pulling := true
	for _step in range(3000):
		if fishing.state != Fishing.State.REEL:
			return
		if fishing.tension > limit:
			pulling = false
		elif fishing.tension < 0.2:
			pulling = true
		fishing.step(1.0 / 60.0, pulling)


func _test_fishing_rules() -> void:
	for id: String in WildsMap.FISH:
		var wins := 0
		for attempt in range(10):
			var fishing := Fishing.new()
			var result := []
			fishing.caught.connect(func(fish_id: String) -> void: result.append(fish_id))
			fishing.cast([id] as Array[String], 100 + attempt)
			for _step in range(1000):
				if fishing.state == Fishing.State.BITE:
					break
				fishing.step(1.0 / 60.0, false)
			fishing.press()
			_reel_in(fishing, 0.7)
			if result == [id]:
				wins += 1
		_check(wins >= 8, "com cuidado se pega %s (%d de 10)" % [id, wins])
	var greedy := Fishing.new()
	var lost := []
	greedy.lost.connect(func(reason: String) -> void: lost.append(reason))
	greedy.cast(["dourado"] as Array[String], 7)
	while greedy.state != Fishing.State.BITE:
		greedy.step(1.0 / 60.0, false)
	greedy.press()
	for _step in range(600):
		greedy.step(1.0 / 60.0, true)
	_check(lost == ["arrebentou"], "só segurar arrebenta a linha do dourado")
	greedy.cast(["lambari"] as Array[String], 7)
	greedy.step(1.0, false)
	greedy.press()
	_check(lost.back() == "cedo" and not greedy.is_active(), "puxar antes da hora recolhe a linha")
	greedy.cast(["lambari"] as Array[String], 7)
	for _step in range(900):
		greedy.step(1.0 / 60.0, false)
	_check(lost.back() == "tarde", "quem não fisga perde o peixe")


func _test_puzzles() -> void:
	var kinds := {}
	for day in range(1, 31):
		var puzzle := RuinPuzzle.make(SEED, day)
		kinds[puzzle.kind] = true
		_check(not puzzle.is_solved(), "o enigma do dia %d não vem resolvido" % day)
		_check(puzzle.clue == RuinPuzzle.make(SEED, day).clue and not puzzle.clue.is_empty(), "o enigma é o mesmo o dia todo")
		_solve(puzzle)
		_check(puzzle.is_solved(), "o enigma do dia %d tem solução" % day)
		_check(puzzle.touch(0) == "", "resolvido, nada mais mexe")
	_check(kinds.size() == 3, "os três enigmas aparecem")
	var order := RuinPuzzle.make(SEED, 1)
	order.touch(order.answer[0])
	_check(order.touch(order.answer[3]) == "errado" and order.state.is_empty(), "errar a ordem apaga as runas")


func _solve(puzzle: RuinPuzzle, touch := Callable()) -> void:
	var press := touch if touch.is_valid() else puzzle.touch
	match puzzle.kind:
		RuinPuzzle.Kind.ORDER:
			for index in puzzle.answer.duplicate():
				press.call(index)
		RuinPuzzle.Kind.STATUES:
			for index in range(puzzle.size()):
				while puzzle.state[index] != puzzle.answer[index]:
					press.call(index)
		RuinPuzzle.Kind.LIGHTS:
			# São só 512 jeitos: procura o que acende tudo.
			for mask in range(512):
				var trial := RuinPuzzle.new()
				trial.kind = RuinPuzzle.Kind.LIGHTS
				trial.state = puzzle.state.duplicate()
				for index in range(9):
					if mask & (1 << index):
						trial._flip(index)
				if trial.is_solved():
					for index in range(9):
						if mask & (1 << index):
							press.call(index)
					return


func _test_reward() -> void:
	GameState.new_game()
	var coins := GameState.coins
	var prize := RuinPuzzle.reward(SEED, 1)
	_check(prize["recipe"] != "", "o primeiro baú traz uma receita")
	GameState.take_ruin_prize(prize)
	_check(GameState.knows(prize["recipe"]) and GameState.coins == coins + int(prize["coins"]), "o prêmio do baú fica com ele")
	_check(not GameState.wild_ready("ruinas", WildsMap.DAILY), "o baú é um por dia")
	var second := RuinPuzzle.reward(SEED, 2)
	_check(second["recipe"] != "" and second["recipe"] != prize["recipe"], "o segundo traz outra receita")
	GameState.take_ruin_prize(second)
	_check(RuinPuzzle.reward(SEED, 3)["recipe"] == "", "depois acabam as receitas")


func _test_wood() -> void:
	GameState.new_game()
	var bigger := Catalog.upgrade("ampliacao_1")
	GameState.coins = 1000
	GameState.reputation = 100
	_check(GameState.why_not_buy(bigger).begins_with("Falta") and not GameState.buy_upgrade(bigger), "sem madeira não se amplia o salão")
	GameState.minerals["madeira"] = 28
	_check(GameState.buy_upgrade(bigger) and GameState.mineral_stock("madeira") == 8, "a ampliação gasta 20 de madeira")
	_check(GameState.best_tool(ToolData.Kind.AXE).id == "machado_velho", "ele começa com o machado velho")
	_check(GameState.best_tool(ToolData.Kind.BOW) == null, "e sem arco")
	_check(GameState.craft(Catalog.tool("arco_de_caca")) and GameState.best_tool(ToolData.Kind.BOW) != null, "o arco se fabrica com madeira")
	_check(not GameState.hotbar.has("arco_de_caca") and not GameState.hotbar.has("machado_velho"), "arco e machado não vão para a barra da masmorra")
	GameState.minerals["madeira"] = 3
	GameState.minerals["pedra"] = 5
	GameState.craft(Catalog.tool("machado_de_pedra"))
	_check(GameState.best_tool(ToolData.Kind.AXE).id == "machado_de_pedra", "o machado melhor vai para a mão")
	GameState.load_game()
	_check(GameState.best_tool(ToolData.Kind.BOW) != null, "as ferramentas ficam no save")


## Põe o garçom em `spot` olhando para `at`.
func _stand(spot: Vector3, at: Vector3) -> void:
	_game.player.global_position = Vector3(spot.x, 0.05, spot.z)
	_game.player.velocity = Vector3.ZERO
	var to := at - spot
	_game.follow_camera.rotation.y = atan2(to.x, to.z) + PI
	await physics_frame
	await process_frame
	await process_frame


func _test_scene() -> void:
	GameState.new_game()
	GameState.world_seed = SEED
	GameState.day = 1
	GameState.tools["arco_de_caca"] = 1
	GameState.tools["vara_de_pesca"] = 1
	_game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	await process_frame
	await process_frame
	var wilds: Wilds = _game.wilds
	_check(not wilds.enabled and wilds.tool == null, "no vilarejo as mãos ficam livres")

	# Lenha.
	var tree := wilds.trees[0]
	await _stand(tree.global_position + Vector3(-1.5, 0.0, 0.0), tree.global_position)
	_check(wilds.enabled and wilds.action().get("icon") != null, "perto da árvore aparece a ação")
	_check(String(wilds.find_target().get("kind", "")) == "tree", "o alvo é a árvore")
	_game._perform_interaction()
	_check(wilds.tool != null and wilds.tool.kind == ToolData.Kind.AXE, "o machado vai para a mão")
	var swings := 1
	while tree.standing and swings < 20:
		for _frame in range(400):
			await process_frame
			if wilds._cooldown <= 0.0 and wilds._chop_left < 0.0:
				break
		if tree.standing:
			wilds.interact()
			swings += 1
	_check(swings == WildsMap.TREE_LIFE, "o machado velho corta em %d golpes (%d)" % [WildsMap.TREE_LIFE, swings])
	_check(GameState.mineral_stock("madeira") >= 2, "a árvore dá lenha")

	# Colheita.
	var plant: WildPlant = wilds.plants[0]
	await _stand(plant.global_position + Vector3(-1.2, 0.0, 0.0), plant.global_position)
	wilds.interact()
	_check(not plant.ripe and GameState.stock(plant.id) == plant.amount, "a planta colhida vai para a despensa")

	# Caça.
	var rabbit: WildAnimal = wilds.animals.filter(func(animal: WildAnimal) -> bool: return not animal.deer)[0]
	var arrow := WildArrow.new(Vector3(20.0, 1.0, 0.0), 1)
	arrow.animals = wilds.animals
	arrow.struck.connect(wilds._on_struck)
	arrow.position = rabbit.center() - Vector3(6.0, 0.0, 0.0)
	wilds.add_child(arrow)
	arrow.set_physics_process(false)
	for _step in range(40):
		if rabbit.is_alive():
			arrow.fly(1.0 / 60.0)
	_check(not rabbit.is_alive(), "a flecha derruba o coelho")
	await _stand(rabbit.global_position + Vector3(-0.8, 0.0, 0.0), rabbit.global_position)
	wilds.interact()
	_check(GameState.stock("coelho") == 1 and GameState.knows("ensopado_de_coelho"), "o coelho vai para a despensa e ensina o ensopado")
	var deer: WildAnimal = wilds.animals.filter(func(animal: WildAnimal) -> bool: return animal.deer)[0]
	deer.live(0.1, deer.global_position + Vector3(4.0, 0.0, 0.0), false)
	_check(deer.state == WildAnimal.State.FLEE, "o veado foge de quem chega perto")
	deer.global_position = tree.global_position
	tree.standing = true
	deer.live(0.02, deer.global_position + Vector3(40.0, 0.0, 0.0), false)
	_check(deer.global_position.distance_to(tree.global_position) > 0.8, "o veado contorna as árvores")
	tree.standing = false
	_check(not deer.hit(1, Vector3.ZERO) and deer.hit(1, Vector3.ZERO), "o veado aguenta uma flechada fraca")

	# Pesca, do trapiche.
	var dock := WildsMap.dock_end(16.0) - Vector3(0.5, 0.0, 0.0)
	await _stand(dock, dock + Vector3(3.0, 0.0, 0.0))
	_check(String(wilds.find_target().get("kind", "")) == "water", "do trapiche dá para pescar")
	wilds.interact()
	_check(wilds.fishing.is_active() and wilds.tool.kind == ToolData.Kind.ROD, "a linha foi lançada")
	wilds.fishing.fish_id = "truta"
	wilds.fishing.state = Fishing.State.REEL
	wilds.fishing.progress = 0.999
	wilds.fishing.tension = 0.0
	wilds.fishing._reel(0.1, true)
	_check(GameState.stock("truta") == 1 and GameState.knows("truta_com_ervas"), "o peixe vai para a despensa e ensina a receita")

	# Ruínas.
	_solve(wilds.ruins.puzzle, wilds.ruins.touch)
	_check(wilds.ruins.puzzle.is_solved(), "o enigma se resolve na cena")
	var chest := wilds.ruins.to_global(Ruins.CHEST)
	await _stand(chest - Vector3(1.3, 0.0, 0.0), chest)
	_check(int(wilds.find_target().get("thing", -1)) == Ruins.CHEST_PIECE, "resolvido, o baú pode ser aberto")
	wilds.interact()
	_check(wilds.ruins.opened and not GameState.wild_ready("ruinas", WildsMap.DAILY), "o baú abre uma vez por dia")
	for day in [2, 3]:
		GameState.day = day
		wilds.refresh()
		_check(wilds.ruins.puzzle.kind == day - 1 and not wilds.ruins.opened, "no dia seguinte há outro enigma")
		await process_frame
	_check(not wilds.trees[0].standing, "a árvore cortada segue cortada no outro dia")

	# Abrir o salão lá de longe o leva de volta.
	_game._open_restaurant()
	await process_frame
	_check(not wilds.is_outside() and not wilds.enabled, "ao abrir o salão ele está na taverna")
	_game.queue_free()
	await process_frame
