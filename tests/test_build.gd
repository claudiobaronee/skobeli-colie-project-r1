extends SceneTree
## Testes do modo de construir: o encaixe na grade, o que não cabe, o que as paredes
## fecham, o que falta para abrir, o preço, o conforto e a construção de verdade no
## terreno e na taverna.
## Rodar: godot --headless --path . -s tests/test_build.gd
## Sai com código 1 se algum teste falhar.

const LOT := Vector2(8.0, 10.0)

var _failures := 0


func _initialize() -> void:
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
	await process_frame
	_test_pieces()
	_test_snap()
	_test_problems()
	_test_rooms()
	_test_money()
	_test_save()
	await _test_in_scene()
	print("construção: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _entry(id: String, x: float, z: float, turn := 0) -> Dictionary:
	return {"piece": id, "x": x, "z": z, "turn": turn}


func _problem(layout: Array, entry: Dictionary, plot := LOT, walled := false) -> String:
	return BuildRules.problem(plot, walled, layout, BuildRules.piece_of(entry), entry)


## Uma sala de 4 x 4 m no canto do lote, com a porta para a rua (z = 0).
func _room() -> Array:
	return [
		_entry("porta_madeira", 1, 0, 2), _entry("parede_reboco", 3, 0, 2),
		_entry("parede_reboco", 1, 4, 0), _entry("parede_reboco", 3, 4, 0),
		_entry("parede_reboco", 0, 1, 3), _entry("janela_arco", 0, 3, 3),
		_entry("parede_reboco", 4, 1, 1), _entry("parede_reboco", 4, 3, 1),
	]


func _test_pieces() -> void:
	_check(Catalog.pieces().size() == Catalog.PIECE_PATHS.size(), "todas as peças carregam")
	for piece in Catalog.pieces():
		_check(Catalog.piece(piece.id) == piece, "o arquivo tem o nome da peça: " + piece.id)
		_check(piece.on_lot or piece.in_tavern, "serve para algum lugar: " + piece.id)
		for material_id: String in piece.materials:
			_check(Catalog.mineral(material_id) != null, "%s usa um material que existe: %s" % [piece.id, material_id])
		var model := PieceModels.make(piece)
		var bounds := DungeonTavern.mesh_bounds(model)
		_check(bounds.size.length() > 0.2, "tem desenho: " + piece.id)
		if piece.kind == PieceData.Kind.FURNITURE:
			_check(bounds.size.x <= piece.size.x + 0.05 and bounds.size.z <= piece.size.y + 0.05, "cabe nos quadrados dela: %s %s" % [piece.id, bounds.size])
		model.free()


func _test_snap() -> void:
	var edge := BuildRules.snap_edge(LOT, false, Vector2(2.7, 0.3), false)
	_check(edge == {"x": 3.0, "z": 0.0, "turn": 2}, "a parede deitada vai para a borda, de frente para a rua: %s" % edge)
	edge = BuildRules.snap_edge(LOT, false, Vector2(7.8, 4.9), false)
	_check(edge == {"x": 8.0, "z": 5.0, "turn": 1}, "a parede em pé também: %s" % edge)
	_check(int(BuildRules.snap_edge(LOT, false, Vector2(7.8, 4.9), true)["turn"]) == 3, "girar troca o lado")
	edge = BuildRules.snap_edge(Vector2(16, 16), true, Vector2(0.1, 5.0), false)
	_check(edge == {"x": 1.0, "z": 6.0, "turn": 2}, "na taverna não há parede nova em cima das de fora")
	var counter := Catalog.piece("balcao")
	_check(BuildRules.snap_cells(LOT, counter, Vector2(-3, 40), 0) == {"x": 1.0, "z": 9.5, "turn": 0}, "o móvel fica dentro do lote")
	_check(BuildRules.span(counter, 1) == Vector2(1, 2), "girado, troca largura e fundo")


func _test_problems() -> void:
	var room := _room()
	_check(_problem(room, _entry("parede_reboco", 3, 0)) != "", "duas paredes não ficam na mesma borda")
	_check(_problem(room, _entry("barril", 1.5, 0.5)) != "", "não se tapa a porta por dentro")
	_check(_problem(room, _entry("tapete_azul", 2, 1.5)) == "", "mas um tapete na porta pode")
	_check(_problem(room, _entry("balcao", 4, 2.5)) != "", "um móvel não atravessa a parede")
	_check(_problem(room, _entry("balcao", 3, 2.5)) == "", "e cabe encostado nela")
	room.append(_entry("balcao", 2, 2.5))
	_check(_problem(room, _entry("barril", 2.5, 2.5)) != "", "dois móveis não ficam no mesmo lugar")
	_check(_problem(room, _entry("parede_reboco", 2, 3, 1)) != "", "uma parede não corta um móvel")
	_check(_problem(room, _entry("piso_tabuas", 1, 3)) == "", "o piso entra por baixo de tudo")
	_check(_problem(room, _entry("tocha_de_parede", 3, 0, 0)) == "", "a tocha se pendura na parede")
	_check(_problem(room, _entry("tocha_de_parede", 0, 3, 1)) != "", "mas não na janela")
	_check(_problem(room, _entry("tocha_de_parede", 5, 5, 0)) != "", "nem no ar")
	room.append(_entry("tocha_de_parede", 3, 0, 0))
	_check(_problem(room, _entry("armas_cruzadas", 3, 0, 0)) != "", "uma coisa por lado da parede")
	_check(_problem(room, _entry("armas_cruzadas", 3, 0, 2)) == "", "e o outro lado fica livre")
	_check(BuildRules.holds_something(room, room[1]), "a parede sabe que segura a tocha")


func _test_rooms() -> void:
	var room := _room()
	_check(BuildRules.enclosed(LOT, room).size() == 4, "as paredes fecham os 4 quadrados")
	_check(BuildRules.missing(LOT, room).size() == 1, "só falta o balcão: %s" % [BuildRules.missing(LOT, room)])
	room.append(_entry("balcao", 1, 3.5))
	_check(BuildRules.missing(LOT, room).is_empty(), "com o balcão, está pronto: %s" % [BuildRules.missing(LOT, room)])
	# Um cerco de caixotes entre a porta e o balcão.
	var blocked := room + [_entry("caixotes", 0.5, 2.5), _entry("caixotes", 1.5, 2.5), _entry("caixotes", 2.5, 2.5), _entry("caixotes", 3.5, 2.5)]
	_check(BuildRules.missing(LOT, blocked).size() == 1, "o caminho até o balcão precisa estar livre")
	var wall: Dictionary = room.pop_at(2)
	_check(BuildRules.enclosed(LOT, room).is_empty(), "sem uma parede, nada fica fechado")
	room.append(_entry("meia_parede", wall["x"], wall["z"]))
	_check(BuildRules.enclosed(LOT, room).is_empty(), "a meia parede não fecha")
	var two := _room() + [_entry("parede_reboco", 2, 1, 1), _entry("parede_reboco", 2, 3, 1)]
	_check(BuildRules.regions(BuildRules.enclosed(LOT, two)).size() == 1, "uma parede no meio não divide o telhado")
	_check(BuildRules.wall_between([_entry("parede_pedra", 6, 3, 1)], Vector2(4, 3), Vector2(8, 3)), "a parede segura o barulho")
	_check(not BuildRules.wall_between([_entry("meia_parede", 6, 3, 1)], Vector2(4, 3), Vector2(8, 3)), "a meia parede não")


func _test_money() -> void:
	GameState.new_game()
	GameState.coins = 100
	var wall := _entry("parede_reboco", 1, 0)
	_check(not GameState.build_piece("terreno", wall), "sem madeira não se levanta parede")
	GameState.minerals["madeira"] = 3
	_check(GameState.build_piece("terreno", wall) and GameState.coins == 75 and GameState.mineral_stock("madeira") == 1, "a peça gasta moedas e madeira")
	GameState.dismantle("terreno", 0)
	_check(GameState.coins == 87 and GameState.mineral_stock("madeira") == 3 and GameState.building("terreno").is_empty(), "desmontar devolve a madeira e metade das moedas")
	GameState.debt = 10
	_check(GameState.why_not_build(Catalog.piece("parede_reboco")) != "", "com dívida não se constrói")
	GameState.debt = 0
	for index in range(5):
		GameState.building("taverna").append(_entry("vaso_de_flores", index + 0.5, 5.5))
	_check(is_equal_approx(GameState.comfort("taverna"), 0.06), "a mesma peça conta três vezes para o conforto")
	for piece in Catalog.pieces():
		for index in range(3):
			GameState.building("taverna").append(_entry(piece.id, 0, 0))
	_check(is_equal_approx(GameState.comfort("taverna"), GameState.COMFORT_MAX), "o conforto tem um máximo")


func _test_save() -> void:
	GameState.new_game()
	GameState.building("terreno").assign(_room())
	GameState.building("terreno").append(_entry("tocha_de_parede", 3, 0, 0))
	GameState.save_game()
	var saved := JSON.stringify(GameState.to_dict())
	GameState.buildings = {}
	_check(GameState.load_game() and JSON.stringify(GameState.to_dict()) == saved, "o save guarda a construção")
	GameState.from_dict({"version": 5, "day": 4, "buildings": {"terreno": [{"piece": "sumiu", "x": 1, "z": 1, "turn": 0}]}})
	_check(GameState.building("terreno").is_empty(), "uma peça que não existe mais é ignorada")
	GameState.new_game()
	GameState.coins = 100000
	GameState.reputation = 500
	GameState.minerals["madeira"] = 999
	GameState.building("taverna").append(_entry("armas_cruzadas", 16, 7, 3))
	var expansion: UpgradeData = Catalog.upgrades().filter(func(item: UpgradeData) -> bool: return item.kind == UpgradeData.Kind.EXPANSION)[0]
	_check(GameState.buy_upgrade(expansion) and float(GameState.building("taverna")[0]["x"]) == GameState.room_width(), "o que pende da parede da direita vai com ela na ampliação")


## Olha para `point` (no mundo) de onde o jogador está.
func _look(scene: Node, point: Vector3) -> void:
	var eye: Vector3 = scene.follow_camera.eye_position()
	var away := point - eye
	scene.follow_camera.rotation.y = atan2(-away.x, -away.z)
	eye = scene.follow_camera.eye_position()
	away = point - eye
	scene.follow_camera.rotation.y = atan2(-away.x, -away.z)
	scene.follow_camera._pitch = atan2(away.y, Vector2(away.x, away.z).length())
	scene.player.rotation.y = scene.follow_camera.facing_yaw()
	await process_frame
	await process_frame


func _stand(scene: Node, spot: Vector3) -> void:
	scene.player.global_position = spot
	scene.player.velocity = Vector3.ZERO
	scene.player.reset_physics_interpolation()
	await physics_frame
	await physics_frame


func _press(scene: Node, action: String) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = GameSettings.DEFAULT_KEYS[action][0]
	event.pressed = true
	root.push_input(event)
	await process_frame


func _test_in_scene() -> void:
	GameState.new_game()
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for _index in range(3):
		await physics_frame
	var lot: BuildSite = scene.sites[0]
	var build: BuildMode = scene.build
	await _stand(scene, Vector3(17.0, 0.0, 26.5))
	await _press(scene, "build_mode")
	_check(not build.is_active(), "no terreno dos outros não se constrói")
	GameState.properties.assign(["taverna", "terreno"])
	GameState.coins = 3000
	GameState.minerals = {"madeira": 99, "pedra": 99, "carvao": 9, "ferro": 9, "cobre": 9}
	await _press(scene, "build_mode")
	_check(build.is_active() and build.panel.is_open(), "B abre o catálogo no terreno")
	build.panel.close()

	# Ergue a sala de verdade, olhando para cada borda de dentro dela.
	await _stand(scene, Vector3(15.0, 0.0, 27.0))
	for wanted: Dictionary in _room():
		build.take_piece(BuildRules.piece_of(wanted))
		var at := lot.position + Vector3(wanted["x"], 0.0, wanted["z"])
		await _look(scene, at)
		await process_frame
		var got := build.entry
		_check(got.get("x") == float(wanted["x"]) and got.get("z") == float(wanted["z"]), "a mira encaixa %s: %s" % [wanted, got])
		await _press(scene, "interact")
	_check(lot.layout().size() == 8, "as 8 peças entram: %d (%s)" % [lot.layout().size(), build.problem])
	_check(lot.find_children("Roof", "", true, false).size() == 1, "o telhado aparece quando a sala fecha")
	_check(build.piece != null, "a peça continua na mão para pôr outra")
	await _press(scene, "build_cancel")
	_check(build.piece == null and build.is_active(), "X larga a peça e continua construindo")

	# Pendura uma tocha por dentro, tenta tirar a parede dela e troca a tocha de lugar.
	build.take_piece(Catalog.piece("tocha_de_parede"))
	await _look(scene, lot.position + Vector3(4.0, 1.6, 1.0))
	await process_frame
	await _press(scene, "interact")
	_check(lot.layout().size() == 9 and lot.layout()[8]["piece"] == "tocha_de_parede" and int(lot.layout()[8]["turn"]) == 3, "a tocha fica do lado de dentro: %s %s" % [lot.layout().back(), build.problem])
	await _press(scene, "build_cancel")
	await physics_frame
	await _look(scene, lot.position + Vector3(4.0, 0.4, 1.0))
	await process_frame
	_check(build.target == 6, "a mira acha a parede: %d" % build.target)
	await _press(scene, "build_remove")
	_check(lot.layout().size() == 9, "não se desmonta a parede com algo pendurado")
	await _look(scene, lot.position + Vector3(4.0, 1.7, 1.0))
	await process_frame
	_check(build.target == 8, "a mira acha a tocha: %d" % build.target)
	var coins := GameState.coins
	await _press(scene, "interact")
	_check(build.piece != null and lot.layout().size() == 8, "E pega a tocha")
	await _press(scene, "build_cancel")
	_check(lot.layout().size() == 9 and GameState.coins == coins, "largar a devolve ao lugar, de graça")
	await physics_frame
	await process_frame
	await process_frame
	await _press(scene, "build_remove")
	_check(lot.layout().size() == 8 and GameState.coins == coins + 15, "G desmonta e devolve metade")

	# As paredes seguram o garçom, e pela porta ele passa.
	build.stop()
	await _stand(scene, Vector3(14.0, 0.0, 27.0))
	_check(scene.player.test_move(scene.player.global_transform, Vector3(-3.0, 0.0, 0.0)), "a parede barra")
	_check(not scene.player.test_move(scene.player.global_transform, Vector3(0.0, 0.0, -3.0)), "pela porta se passa")

	# Na taverna: as regras do salão.
	await _stand(scene, Vector3(8.0, 0.0, 6.0))
	await _press(scene, "build_mode")
	_check(build.is_active() and build.site == scene.sites[1], "com a escritura, B constrói na taverna")
	build.panel.close()
	var tavern: BuildSite = scene.sites[1]
	var barrel := Catalog.piece("barril")
	_check(scene._build_problem(tavern, barrel, _entry("barril", 4.5, 3.5)) != "", "nada em cima das mesas")
	_check(scene._build_problem(tavern, barrel, _entry("barril", 1.5, 3.5)) != "", "nem na frente da porta")
	_check(scene._build_problem(tavern, barrel, _entry("barril", 8.5, 12.5)) != "", "nem no corredor do balcão")
	_check(scene._build_problem(tavern, barrel, _entry("barril", 6.5, 6.5)) == "", "no meio do salão pode")
	# Uma parede de fora a fora corta o caminho até o balcão; com uma passagem, não.
	for x in range(1, 15, 2):
		tavern.layout().append(_entry("parede_pedra", x, 6))
	tavern.refresh()
	await physics_frame
	var last := _entry("parede_pedra", 15, 6)
	_check(scene._build_path_problem(tavern, Catalog.piece("parede_pedra"), last) != "", "a última parede fecharia o salão")
	var started := Time.get_ticks_msec()
	var reason: String = scene._build_path_problem(tavern, Catalog.piece("passagem_pedra"), last)
	_check(reason == "", "uma passagem deixa ir ao balcão: " + reason)
	print("caminho conferido em %d ms" % (Time.get_ticks_msec() - started))
	build.stop()
	GameState.new_game()
	scene.queue_free()
	await process_frame
