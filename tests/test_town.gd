extends SceneTree
## Testes das lojas do vilarejo e da história: o que cada morador vende, o estoque
## do dia, as receitas que se aprendem comprando, as cartas e a conversa no lugar.
## Rodar: godot --headless --path . -s tests/test_town.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
	await process_frame
	_test_goods()
	_test_buying()
	_test_save()
	_test_letters()
	await _test_in_village()
	print("cidade: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _good(shop: ShopData, item_id: String) -> Dictionary:
	for good: Dictionary in shop.goods:
		if good["item"] == item_id:
			return good
	return {}


func _test_goods() -> void:
	_check(Catalog.shops().size() == Catalog.SHOP_PATHS.size(), "todas as lojas carregam")
	for shop in Catalog.shops():
		_check(not shop.goods.is_empty() and shop.greeting != "", "tem o que vender: " + shop.id)
		for good: Dictionary in shop.goods:
			var item_id := String(good["item"])
			_check(Catalog.item_name(item_id) != item_id, "%s vende algo que existe: %s" % [shop.id, item_id])
			_check(int(good["price"]) > 0 and int(good["amount"]) > 0 and int(good["daily"]) > 0, "preço e estoque: %s/%s" % [shop.id, item_id])


func _test_buying() -> void:
	GameState.new_game()
	var smith := Catalog.shop_at("ferraria")
	var stone := _good(smith, "pedra")
	GameState.coins = 0
	_check(not GameState.buy_good(smith, stone), "sem moedas não se compra")
	GameState.coins = 1000
	for _index in range(int(stone["daily"])):
		_check(GameState.buy_good(smith, stone), "compra até acabar")
	_check(GameState.mineral_stock("pedra") == int(stone["daily"]) * int(stone["amount"]), "a pedra vai para casa")
	_check(GameState.coins == 1000 - int(stone["daily"]) * int(stone["price"]), "e sai do cofre")
	_check(GameState.why_not_shop(smith, stone) == "Volte amanhã", "o estoque do dia acaba")
	GameState.finish_day(0, 3)
	_check(GameState.why_not_shop(smith, stone) == "", "e volta no dia seguinte")
	GameState.coins = 5000
	var taught := 0
	for shop in Catalog.shops():
		for good: Dictionary in shop.goods:
			if Catalog.recipe(String(good["item"])) == null or GameState.knows(String(good["item"])):
				continue
			var learned: Array[RecipeData] = []
			_check(GameState.buy_good(shop, good, learned) and learned.size() == 1 and GameState.knows(String(good["item"])), "a receita comprada se aprende: " + String(good["item"]))
			_check(GameState.why_not_shop(shop, good) != "", "e não se compra de novo")
			taught += 1
	_check(taught > 0, "alguém ensina receitas")


func _test_save() -> void:
	GameState.new_game()
	GameState.coins = 500
	GameState.buy_good(Catalog.shop_at("ferraria"), _good(Catalog.shop_at("ferraria"), "pedra"))
	GameState.buy_parcel(1)
	Story.mark_read("comeco")
	GameState.save_game()
	var saved := JSON.stringify(GameState.to_dict())
	GameState.shop_sold.clear()
	GameState.parcels.clear()
	GameState.letters_read.clear()
	_check(GameState.load_game() and JSON.stringify(GameState.to_dict()) == saved, "o save guarda as lojas, o terreno e as cartas")


func _test_letters() -> void:
	GameState.new_game()
	Story.quiet = false
	_check(Story.pending() == "comeco", "o jogo novo abre com a carta do tio")
	Story.mark_read("comeco")
	_check(Story.pending() == "", "cada carta aparece uma vez")
	for index in range(GameState.PARCELS * GameState.PARCELS):
		if not GameState.owns_parcel(index):
			GameState.parcels.append(index)
	_check(Story.pending() == "terreno", "o terreno inteiro traz outra carta")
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
	var sky := scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_check(sky != null and sky.environment.resource_path == "res://default_env.tres", "o ambiente do vilarejo vem do .tres")
	_check(scene.find_children("*", "WorldEnvironment", true, false).size() == 1 and scene.get_node_or_null("Sun") != null, "um ambiente só, e o sol na cena")
	FirstDays.skip()
	GameState.coins = 5000
	# Dá para chegar perto de cada vendedor, com os pés em lugar livre.
	for place: String in Town.spots(GameState.PLOT, GameState.PLOT):
		_check(Catalog.shop_at(place) != null, "há uma loja em " + place)
		var reachable := false
		for turn in range(12):
			var spot: Vector3 = scene.town.talk_spot(place) + Vector3(1.2, 0.0, 0.0).rotated(Vector3.UP, TAU * float(turn) / 12.0)
			if _is_free(scene, spot):
				reachable = true
				scene.player.global_position = spot
		_check(reachable, "dá para chegar em " + place)
		var action: Dictionary = scene._get_available_action()
		_check(action.get("kind") == "talk" and action.get("place") == place, "E fala com o vendedor em %s: %s" % [place, action])
	scene.player.global_position = scene.town.talk_spot("ferraria") + Vector3(0.0, 0.0, 0.5)
	scene._perform_interaction()
	_check(scene.shop_panel.is_open() and scene.shop_panel.shop.id == "ferraria", "E abre a banca")
	var stone: int = GameState.mineral_stock("pedra")
	scene.shop_panel._buy(_good(scene.shop_panel.shop, "pedra"))
	_check(GameState.mineral_stock("pedra") > stone, "comprar na banca entrega na hora")
	scene.shop_panel.close()
	Story.quiet = true
	scene.queue_free()
	await process_frame


## O corpo do garçom cabe em pé neste lugar?
func _is_free(scene: Node, spot: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 1.2, 0.6)
	query.shape = box
	query.transform = Transform3D(Basis(), spot + Vector3(0.0, 0.8, 0.0))
	query.exclude = [scene.player.get_rid()]
	return scene.get_world_3d().direct_space_state.intersect_shape(query).is_empty()
