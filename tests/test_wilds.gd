extends SceneTree
## Testes do lado de fora: o mapa (onde se pisa, o que nasce onde), a lenha, a
## colheita, a caça, a pesca, a madeira nas paredes e na bancada, e o garçom indo até lá na cena principal.
## Rodar: godot --headless --path . -s tests/test_wilds.gd
## Sai com código 1 se algum teste falhar.

const SEED := 4242

var _failures := 0
var _game: Node3D


func _initialize() -> void:
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
	await process_frame
	_test_map()
	_test_fish_of_the_day()
	_test_state()
	_test_fishing_rules()

	_test_wood()
	_test_meadow()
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


## A grama só nasce onde pode, cabe nos blocos e se apaga com a densidade em zero.
func _test_meadow() -> void:
	var holder := Node3D.new()
	var area := Rect2(0.0, 0.0, 12.0, 12.0)
	Meadow.carpet(holder, area, area, 1, func(spot: Vector2) -> float: return 1.0 if spot.x < 6.0 else 0.0)
	var count := 0
	for node in holder.get_children():
		var buffer := (node as MultiMeshInstance3D).multimesh.buffer
		for at in range(0, buffer.size(), 16):
			count += 1
			_check(buffer[at + 3] <= 6.0, "a grama não nasce onde não pode")
	_check(count > 200, "o tapete de grama nasce (%d plantas)" % count)
	holder.free()
	for path: String in ["grass", "bark", "painted_surface", "floating_motes", "drifting_leaves",
			"painted_kit", "painted_cloth", "painted_flame", "window_glow", "chimney_smoke", "crystal", "glow_mushroom"]:
		var shader := load("res://shaders/stylized/%s.gdshader" % path) as Shader
		_check(not shader.get_shader_uniform_list().is_empty(), "o shader %s compila" % path)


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


func _test_wood() -> void:
	GameState.new_game()
	var wall := Catalog.piece("parede_reboco")
	GameState.coins = 1000
	_check(GameState.why_not_build(wall).begins_with("Falta") and not GameState.build_piece({"piece": wall.id, "x": 3.0, "z": 4.0, "turn": 0}), "sem madeira não se levanta parede")
	GameState.minerals["madeira"] = 10
	_check(GameState.build_piece({"piece": wall.id, "x": 3.0, "z": 4.0, "turn": 0}) and GameState.mineral_stock("madeira") == 8, "a parede gasta 2 de madeira")
	_check(GameState.best_tool(ToolData.Kind.AXE) == null and GameState.best_tool(ToolData.Kind.BOW) == null, "ele começa sem machado e sem arco")
	_check(GameState.craft(Catalog.tool("arco_de_caca")) and GameState.best_tool(ToolData.Kind.BOW) != null, "o arco se fabrica com madeira")
	_check(GameState.hotbar.has("arco_de_caca") and GameState.tool_count("flecha_de_pedra") == 10, "o arco vai para a barra e vem com flechas")
	GameState.minerals["madeira"] = 0
	GameState.minerals["pedra"] = 5
	_check(GameState.craft(Catalog.tool("machado_de_pedra")) and GameState.hotbar.has("machado_de_pedra"), "o primeiro machado se faz só com pedra")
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
	GameState.minerals["pedra"] = 5
	GameState.minerals["madeira"] = 20
	_game = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_game)
	await process_frame
	await process_frame
	var wilds: Wilds = _game.wilds
	var belt: ToolBelt = _game.belt
	_check(not wilds.enabled and wilds.tool == null, "no vilarejo as mãos ficam livres")
	_check(_game.hud.hotbar.visible, "a barra de 1 a 9 aparece na taverna")

	# Lenha.
	var tree := wilds.trees[0]
	await _stand(tree.global_position + Vector3(-1.5, 0.0, 0.0), tree.global_position)
	_check(wilds.enabled and wilds.action().get("kind") == "blocked", "sem machado, a árvore fica bloqueada")
	_check(String(wilds.hints()[0][1]).contains("5 pedra"), "a dica diz como fabricar o machado (%s)" % str(wilds.hints()))
	_game._perform_interaction()
	_check(wilds.tool == null and tree.life == WildsMap.TREE_LIFE, "e nada aparece na mão do nada")
	for tool_id in ["machado_de_pedra", "arco_de_caca", "vara_de_pesca"]:
		GameState.minerals["madeira"] = 20
		_check(GameState.craft(Catalog.tool(tool_id)), "fabrica " + tool_id)
	GameState.minerals["madeira"] = 0
	belt.select_slot(GameState.hotbar.find("machado_de_pedra"))
	_check(wilds.tool != null and wilds.tool.kind == ToolData.Kind.AXE and wilds.action().get("kind") == "wilds", "o jogador põe o machado na mão")
	var swings := 0
	while tree.standing and swings < 20:
		wilds.interact()
		swings += 1
		for _frame in range(4000):
			await process_frame
			if belt.is_ready():
				break
	_check(swings == 4, "o machado de pedra corta em 4 golpes (%d)" % swings)
	_check(GameState.mineral_stock("madeira") >= 2, "a árvore dá lenha")
	_check(_game.find_child("DustCloud", true, false) == null, "a árvore cai sem fumaça")
	await create_timer(4.5).timeout
	_check(tree.find_child("Pivot", false, false) == null and _game.find_child("DustCloud", true, false) == null, "a árvore caída vira toras, sem fumaça")
	belt.select_slot(GameState.hand_slot)
	_check(wilds.tool == null, "o mesmo número guarda o que está na mão")

	# Colheita.
	var plant: WildPlant = wilds.plants[0]
	await _stand(plant.global_position + Vector3(-1.2, 0.0, 0.0), plant.global_position)
	wilds.interact()
	_check(not plant.ripe and GameState.stock(plant.id) == plant.amount, "a planta colhida vai para a despensa")

	# Caça.
	var rabbit: WildAnimal = wilds.animals.filter(func(animal: WildAnimal) -> bool: return not animal.deer)[0]
	var arrow := Shot.make(Shot.Kind.ARROW, Vector3(20.0, 1.0, 0.0), 1)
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
	var dock := WildsMap.dock_end(GameState.PLOT) - Vector3(0.5, 0.0, 0.0)
	await _stand(dock, dock + Vector3(3.0, 0.0, 0.0))
	_check(String(wilds.find_target().get("kind", "")) == "water", "do trapiche dá para pescar")
	wilds.interact()
	_check(not wilds.fishing.is_active(), "sem a vara na mão não se pesca")
	belt.select_slot(GameState.hotbar.find("vara_de_pesca"))
	wilds.interact()
	_check(wilds.fishing.is_active(), "a linha foi lançada")
	belt.select_slot(0)
	_check(wilds.tool.kind == ToolData.Kind.ROD, "com a linha na água não se troca de ferramenta")
	wilds.fishing.fish_id = "truta"
	wilds.fishing.state = Fishing.State.REEL
	wilds.fishing.progress = 0.999
	wilds.fishing.tension = 0.0
	wilds.fishing._reel(0.1, true)
	_check(GameState.stock("truta") == 1 and GameState.knows("truta_com_ervas"), "o peixe vai para a despensa e ensina a receita")

	GameState.day = 2
	wilds.refresh()
	await process_frame
	_check(not wilds.trees[0].standing, "a árvore cortada segue cortada no outro dia")
	_check(not wilds.trees[0].standing, "a árvore cortada segue cortada no outro dia")

	# Abrir o salão lá de longe o leva de volta.
	_game._open_restaurant()
	await process_frame
	_check(not wilds.is_outside() and not wilds.enabled, "ao abrir o salão ele está na taverna")
	_check(not _game.hud.hotbar.visible and belt.tool == null, "no turno a barra some e as mãos ficam livres")
	_game.queue_free()
	await process_frame
