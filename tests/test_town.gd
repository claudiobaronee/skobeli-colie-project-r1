extends SceneTree
## Testes da economia da cidade: aluguel, dívida, compra das propriedades, o que
## cada uma dá, as cartas da história e a conversa com os donos no vilarejo.
## Rodar: godot --headless --path . -s tests/test_town.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
	await process_frame
	_test_rent()
	_test_debt()
	_test_buying()
	_test_benefits()
	_test_save()
	_test_letters()
	await _test_in_village()
	print("cidade: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _test_rent() -> void:
	GameState.new_game()
	_check(GameState.rent_on(2) == 0 and GameState.rent_on(3) == GameState.RENT_BASE, "o aluguel começa no terceiro dia")
	_check(GameState.rent_on(6) == GameState.RENT_BASE + GameState.RENT_STEP, "e sobe a cada três dias")
	_check(GameState.rent_on(500) == GameState.RENT_MAX, "até o máximo")
	GameState.coins = 0
	_check(GameState.finish_day(200, 3)["rent"] == 0 and GameState.coins == 200, "o primeiro dia não paga nada")
	GameState.finish_day(0, 3)
	var report := GameState.finish_day(0, 3)
	_check(report["rent"] == 60 and GameState.coins == 140 and GameState.debt == 0, "o terceiro dia paga o aluguel")
	GameState.properties.append(GameState.TAVERN)
	_check(GameState.rent_on(50) == 0, "dono da taverna não paga aluguel")


func _test_debt() -> void:
	GameState.new_game()
	GameState.day = 3
	GameState.coins = 0
	GameState.finish_day(75, 3)
	_check(GameState.coins == GameState.RENT_SPARES and GameState.debt == 20, "a cobrança deixa o da feira, e o resto vira dívida")
	GameState.finish_day(0, 3)
	_check(GameState.debt == 20 + 2 + 60, "a dívida cresce com juros e com o aluguel novo")
	GameState.coins = 5000
	GameState.reputation = 99
	_check(GameState.why_not_buy_property(Catalog.property("barraca")) != "" and not GameState.can_buy(Catalog.upgrade("mesa_2_lugares")), "com dívida não se compra")
	_check(GameState.pay_debt() == 82 and GameState.debt == 0 and GameState.coins == 4918, "dá para pagar antes do fechamento")
	_check(GameState.can_buy(Catalog.upgrade("mesa_2_lugares")), "sem dívida as compras voltam")


func _test_buying() -> void:
	GameState.new_game()
	_check(Catalog.properties().size() == Catalog.PROPERTY_PATHS.size(), "todas as propriedades carregam")
	var stall := Catalog.property("barraca")
	var tavern := Catalog.property(GameState.TAVERN)
	_check(not GameState.buy_property(stall), "sem moedas nem estrelas não compra")
	GameState.coins = 100000
	_check(not GameState.buy_property(stall), "só dinheiro não basta")
	GameState.reputation = 200
	_check(not GameState.buy_property(Catalog.property("armazem")), "o armazém pede a taverna antes")
	_check(GameState.buy_property(stall) and GameState.coins == 100000 - stall.price, "a barraca se compra antes da taverna")
	_check(not GameState.buy_property(stall), "uma vez só")
	_check(GameState.property_price(tavern) == 1980, "cada compra encarece as outras em 10%")
	_check(Town.property_at("mansao") == tavern, "o Barão vende a taverna primeiro")
	_check(GameState.buy_property(tavern), "a taverna se compra")
	var manor := Catalog.property("mansao")
	_check(Town.property_at("mansao") == manor and not GameState.buy_property(manor), "a mansão é a última")
	for item in Catalog.properties():
		if not item.last and not GameState.owns_property(item.id):
			_check(GameState.buy_property(item), "compra " + item.id)
	_check(GameState.buy_property(manor) and GameState.owns_city(), "com todas, a cidade é do jogador")


func _test_benefits() -> void:
	GameState.new_game()
	var rice := Catalog.ingredient("arroz")
	var before := GameState.pack_price(rice)
	GameState.properties.assign(["taverna", "barraca", "horta", "ferraria", "armazem", "hospedaria"])
	_check(GameState.pack_price(rice) == ceili(before * 0.75), "a barraca baixa o preço do fornecedor")
	var veggies: int = GameState.stock("legumes")
	var coins: int = GameState.coins
	var report := GameState.finish_day(0, 3)
	_check(GameState.stock("legumes") == veggies + 4 and GameState.mineral_stock("carvao") == 2, "a horta e a ferraria entregam todo dia")
	_check(GameState.coins == coins + 110 and report["income"] == 110, "o armazém rende todo dia")
	var plan := DayPlan.new()
	_check(Traffic.new(plan, 3.0, 0, 10, GameState.extra_groups()).groups_today() == Traffic.new(plan, 3.0, 0, 10).groups_today() + 2, "a hospedaria manda dois grupos")
	for item in Catalog.properties():
		for good_id: String in item.daily_goods:
			_check(Catalog.item_name(good_id) != good_id, "%s entrega algo que existe: %s" % [item.id, good_id])


func _test_save() -> void:
	GameState.new_game()
	GameState.properties.assign(["taverna", "horta"])
	GameState.debt = 33
	Story.mark_read("comeco")
	GameState.save_game()
	var saved := JSON.stringify(GameState.to_dict())
	GameState.properties.clear()
	GameState.debt = 0
	GameState.letters_read.clear()
	_check(GameState.load_game() and JSON.stringify(GameState.to_dict()) == saved, "o save guarda a cidade")
	GameState.from_dict({"version": 4, "day": 20})
	_check(GameState.rent_on(21) == 0 and GameState.rent_on(22) == GameState.RENT_BASE, "um save antigo ganha a mesma carência")


func _test_letters() -> void:
	GameState.new_game()
	Story.quiet = false
	_check(Story.pending() == "comeco", "o jogo novo abre com a carta do tio")
	Story.mark_read("comeco")
	_check(Story.pending() == "", "cada carta aparece uma vez")
	GameState.debt = 5
	_check(Story.pending() == "divida", "a primeira dívida traz o aviso")
	Story.mark_read("divida")
	GameState.properties.append(GameState.TAVERN)
	_check(Story.pending() == "escritura", "a escritura traz a carta da Rosa")
	for item in Catalog.properties():
		if not GameState.owns_property(item.id):
			GameState.properties.append(item.id)
	Story.mark_read("escritura")
	Story.mark_read("metade")
	_check(Story.pending() == "final", "a cidade inteira traz o final")
	Story.quiet = true


func _test_in_village() -> void:
	GameState.new_game()
	Story.quiet = false
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for _index in range(3):
		await physics_frame
	_check(scene.letter_panel.is_open() and scene._panel_open(), "a carta abre no jogo novo")
	scene.letter_panel.close()
	_check(not scene._panel_open(), "e fecha")
	GameState.coins = 5000
	GameState.reputation = 50
	# Dá para chegar perto de cada dono, com os pés em lugar livre.
	for place: String in Town.spots(scene.room_width, 16.0):
		_check(Town.property_at(place) != null, "há o que vender em " + place)
		var reachable := false
		for turn in range(12):
			var spot: Vector3 = scene.town.talk_spot(place) + Vector3(1.2, 0.0, 0.0).rotated(Vector3.UP, TAU * float(turn) / 12.0)
			if scene._solid_hits(spot + Vector3(0.0, 0.8, 0.0), Vector3(0.6, 1.2, 0.6), true).is_empty():
				reachable = true
				scene.player.global_position = spot
		_check(reachable, "dá para chegar em " + place)
		var action: Dictionary = scene._get_available_action()
		_check(action.get("kind") == "talk" and action.get("place") == place, "E fala com o dono em %s: %s" % [place, action])
	scene.player.global_position = scene.town.talk_spot("mansao") + Vector3(0.0, 0.0, -1.2)
	scene._perform_interaction()
	_check(scene.town_panel.is_open(), "E abre a conversa")
	scene.town_panel._buy(Catalog.property(GameState.TAVERN))
	_check(GameState.owns_property(GameState.TAVERN) and scene.letter_panel.is_open(), "comprar a taverna traz a carta")
	scene.letter_panel.close()
	Story.quiet = true
	scene.queue_free()
	await process_frame
