extends SceneTree
## Testes dos primeiros dias, da comida que estraga e da fama: o que abre em cada
## dia, os objetivos, a carta de cada coisa, o que se joga fora e o que os clientes
## passam a exigir.
## Rodar: godot --headless --path . -s tests/test_first_days.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	await process_frame
	_test_steps()
	_test_goals()
	_test_old_save()
	_test_spoiling()
	_test_basket()
	_test_fame()
	await _test_in_game()
	Story.quiet = true
	print("primeiros dias: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _good(shop: ShopData, item_id: String) -> Dictionary:
	return shop.goods.filter(func(good: Dictionary) -> bool: return good["item"] == item_id)[0]


func _test_steps() -> void:
	GameState.new_game()
	_check(FirstDays.is_active() and FirstDays.is_open("servir"), "o jogo novo começa pelos primeiros dias")
	var letters: Array[String] = []
	for day in range(1, 7):
		GameState.day = day
		for entry in FirstDays.STEPS:
			_check(FirstDays.is_open(entry["id"]) == (day >= int(entry["day"])), "%s no dia %d" % [entry["id"], day])
		_check(Story.pending() != "" or day > 5, "o dia %d traz uma carta" % day)
		while Story.pending() != "":
			letters.append(Story.pending())
			Story.mark_read(Story.pending())
	_check(letters == (["comeco", "lojas", "construir", "floresta", "masmorra"] as Array[String]), "uma carta por dia, na ordem: %s" % [letters])
	GameState.day = 1
	GameState.toggle_debug()
	_check(FirstDays.is_open("masmorra"), "o F1 abre tudo")
	GameState.toggle_debug()
	FirstDays.skip()
	_check(FirstDays.is_open("masmorra") and FirstDays.goal() == "", "e pular também")


func _test_goals() -> void:
	GameState.new_game()
	var coins: int = GameState.coins
	FirstDays.complete("masmorra")
	_check(GameState.coins == coins, "o que não abriu não conta")
	FirstDays.complete("servir")
	FirstDays.complete("servir")
	_check(GameState.coins == coins + int(FirstDays.step("servir")["reward"]) and FirstDays.news != "", "o objetivo paga uma vez só")
	_check(not Story.goal().contains("grupos") and FirstDays.goal() == "", "cumprido, não aparece mais")
	GameState.day = 5
	GameState.coins = 500
	GameState.minerals["madeira"] = 20
	GameState.buy_good(Catalog.shop_at("barraca"), _good(Catalog.shop_at("barraca"), "arroz"))
	_check(GameState.goals_done.has("lojas"), "comprar cumpre o das lojas")
	_check(FirstDays.current()["id"] == "construir", "o que ficou para trás continua valendo")
	_check(GameState.build_piece({"piece": "mesa_2_lugares", "x": 1.5, "z": 1.5, "turn": 1}) and GameState.goals_done.has("construir"), "construir cumpre o da obra")
	GameState.take_wild("planta_1", {"amora": 2})
	_check(GameState.goals_done.has("floresta"), "colher cumpre o da floresta")
	GameState.bring_home({"cogumelo_das_cavernas": 2}, false)
	_check(GameState.goals_done.has("masmorra") and FirstDays.current().is_empty(), "voltar com algo cumpre o da masmorra")
	_check(Story.goal().contains("terreno"), "depois vem o objetivo do terreno")
	var saved := JSON.stringify(GameState.to_dict())
	GameState.goals_done.clear()
	GameState.first_days = false
	GameState.pantry_lots = {}
	_check(GameState.load_game() and JSON.stringify(GameState.to_dict()) == saved, "tudo fica no save")


func _test_old_save() -> void:
	GameState.new_game()
	var old := GameState.to_dict().duplicate(true)
	old.erase("first_days")
	old.erase("goals_done")
	old.erase("pantry_lots")
	GameState.from_dict(old)
	_check(not FirstDays.is_active() and FirstDays.is_open("masmorra"), "um save de antes já tem tudo aberto")
	_check(GameState.spoiling_today("carne") == 0, "e a comida dele conta como nova")


func _test_spoiling() -> void:
	GameState.new_game()
	GameState.pantry = {}
	GameState.store("carne", 6)
	GameState.store("arroz", 6)
	GameState.finish_day(0, 3)
	GameState.store("carne", 5)
	_check(GameState.spoiling_today("carne") == 0 and GameState.stock("carne") == 11, "no segundo dia nada estraga")
	GameState.finish_day(0, 3)
	_check(GameState.spoiling_today("carne") == 6, "no terceiro, a do primeiro dia")
	# A cozinha gasta a mais velha primeiro.
	GameState.pantry["carne"] = 7
	_check(GameState.spoiling_today("carne") == 2, "gastar 4 deixa 2 velhas")
	GameState.finish_day(0, 3)
	_check(GameState.stock("carne") == 5 and GameState.last_spoiled == {"carne": 2}, "o que passou do ponto vai para o lixo")
	_check(GameState.stock("arroz") == 6, "arroz não estraga")
	GameState.finish_day(0, 3)
	_check(GameState.stock("carne") == 0 and GameState.last_spoiled == {"carne": 5}, "e a do segundo dia, no quarto")
	GameState.store("carne", 3)
	GameState.toggle_debug()
	for _index in range(5):
		GameState.finish_day(0, 3)
	GameState.toggle_debug()
	_check(GameState.stock("carne") == 3, "no modo debug nada estraga")
	for ingredient in Catalog.ingredients():
		_check(ingredient.keeps == 0 or ingredient.keeps >= 2, "dá para usar no dia seguinte: " + ingredient.id)


func _test_basket() -> void:
	GameState.new_game()
	GameState.coins = 0
	_check(not GameState.take_basket(), "com comida em casa não vem cesta")
	GameState.pantry = {}
	GameState.coins = GameState.BASKET_COINS
	_check(not GameState.take_basket(), "com moedas para comprar também não")
	GameState.coins = 5
	_check(GameState.take_basket() and GameState.portions_available(Catalog.recipe("prato_executivo")) == 5, "sem nada, Dona Rosa ajuda")
	var price := 0
	for item_id: String in GameState.BASKET:
		price += int(_good(Catalog.shop_selling(item_id), item_id)["price"])
	_check(price == GameState.BASKET_COINS, "a cesta vem quando não dá para comprar um pacote de cada (%d)" % price)


func _test_fame() -> void:
	for index in range(1, Reputation.FAME.size()):
		var now := Reputation.FAME[index]
		var before := Reputation.FAME[index - 1]
		_check(Reputation.fame_level(int(now["stars"])) == index and Reputation.fame_level(int(now["stars"]) - 1) == index - 1, "o degrau %d começa nas estrelas dele" % index)
		_check(now["patience"] < before["patience"] and now["tip"] > before["tip"] and now["dishes"] >= before["dishes"], "mais fama, mais exigência e mais gorjeta")
		_check(int(now["dishes"]) <= GameState.BOARD_SLOTS, "os pratos pedidos cabem na lousa")
	var calm := GuestGroup.new(1, GuestGroup.PROFILE_RELAXED, 2, [] as Array[String], {})
	var picky := GuestGroup.new(2, GuestGroup.PROFILE_RELAXED, 2, [] as Array[String], {}, 0.8)
	_check(is_equal_approx(picky.patience, calm.patience * 0.8), "o cliente exigente espera menos")
	picky.wait_for_food(10.0)
	_check(is_equal_approx(picky.patience, calm.patience * 0.8 + 10.0), "mas o tempo do prato conta inteiro")
	_check(Reputation.group_score(1.0, false, 0, true) == 4, "cardápio curto tira um ponto")


func _test_in_game() -> void:
	GameState.new_game()
	Story.mark_read("comeco")
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for _index in range(3):
		await physics_frame
	var spots := {
		"lojas": scene.town.talk_spot("barraca") + Vector3(0.0, 0.0, 0.5),
		"floresta": scene.WORKBENCH_SPOT,
		"masmorra": scene.DUNGEON_CAVE_SPOT,
	}
	for id: String in spots:
		scene.player.global_position = spots[id]
		var action: Dictionary = scene._get_available_action()
		_check(action.get("kind") == "closed" and String(action.get("text")).contains("dia"), "no dia 1 está fechado: " + id)
		_check(str(scene._hint_parts()).contains(FirstDays.day_text(id)), "a dica diz o dia: " + id)
		scene._perform_interaction()
		_check(not scene._panel_open(), "e E só avisa: " + id)
	scene.player.global_position = scene._role_spot("chaleira")
	_check(scene._get_available_action().get("kind") == "closed", "a chaleira diz que falta a receita")
	scene._update_hud()
	_check(scene.hud._day_note.visible, "o bilhete aparece no dia 1")
	scene.pause_menu.open()
	_check(scene.pause_menu._skip_button.visible, "o menu deixa pular")
	scene.pause_menu.close()
	scene.pause_menu.first_days_skipped.emit()
	for id: String in spots:
		scene.player.global_position = spots[id]
		_check(scene._get_available_action().get("kind") != "closed", "pulando, abre: " + id)
	# Famoso e com um prato só: as notas caem, e o resumo conta.
	GameState.reputation = int(Reputation.FAME[2]["stars"])
	scene._open_restaurant()
	_check(scene.short_menu, "famoso com um prato só: cardápio curto")
	scene._spawn_waiting_group()
	_check(scene._selected_group().patience_scale < 1.0, "os clientes chegam com menos paciência")
	GameState.pantry_lots["carne"] = [[-5, 12]]
	scene.shift_scores.assign([5])
	scene._finish_day()
	_check(scene.day_notes.size() == 2 and scene.day_notes[0].contains("12 carne"), "o resumo diz o que estragou: %s" % [scene.day_notes])
	scene.queue_free()
	await process_frame
