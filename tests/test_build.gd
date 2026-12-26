extends SceneTree
## Testes do modo de construir: o encaixe na grade, o que não cabe, o que as paredes
## fecham, o telhado, o que falta para abrir, o preço, o terreno em pedaços, o
## conforto e a construção de verdade, vista de cima.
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
	_test_roof()
	_test_missing()
	_test_money()
	_test_land()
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


func _problem(layout: Array, entry: Dictionary) -> String:
	var land: Array[Rect2] = [Rect2(Vector2.ZERO, LOT)]
	return BuildRules.problem(land, BuildRules.enclosed(LOT, layout), layout, BuildRules.piece_of(entry), entry)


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
		for material_id: String in piece.materials:
			_check(Catalog.mineral(material_id) != null, "%s usa um material que existe: %s" % [piece.id, material_id])
		var model := PieceModels.make(piece)
		var bounds := DungeonTavern.mesh_bounds(model)
		_check(bounds.size.length() > 0.2, "tem desenho: " + piece.id)
		if piece.kind == PieceData.Kind.FURNITURE and piece.seats == 0:
			# (As mesas têm um tapete, que passa por baixo das cadeiras.)
			_check(bounds.size.x <= piece.size.x + 0.1 and bounds.size.z <= piece.size.y + 0.1, "cabe nos quadrados dela: %s %s" % [piece.id, bounds.size])
		model.free()


func _test_snap() -> void:
	var edge := BuildRules.snap_edge(LOT, Vector2(2.7, 0.3))
	_check(edge == {"x": 3.0, "z": 0.0, "turn": 2}, "a parede deitada vai para a borda, de frente para a rua: %s" % edge)
	edge = BuildRules.snap_edge(LOT, Vector2(7.8, 4.9))
	_check(edge == {"x": 8.0, "z": 5.0, "turn": 1}, "a parede em pé também: %s" % edge)
	_check(int(BuildRules.snap_edge(LOT, Vector2(7.8, 4.9), true)["turn"]) == 3, "girar troca o lado")
	_check(BuildRules.edge_run(LOT, Vector2(0.2, 3.9), Vector2(5.8, 4.4)).size() == 3, "arrastar 6 metros levanta 3 paredes")
	var box := BuildRules.edge_run(LOT, Vector2(0.1, 0.1), Vector2(4.1, 6.1), true)
	_check(box.size() == 10, "com Shift, a volta toda de uma sala: %d" % box.size())
	_check(BuildRules.floor_run(LOT, Vector2(0.5, 0.5), Vector2(3.5, 5.5)).size() == 6, "o chão se pinta em retângulo")
	var counter := Catalog.piece("balcao")
	_check(BuildRules.snap_cells(LOT, counter, Vector2(-3, 40), 0) == {"x": 1.0, "z": 9.5, "turn": 0}, "o móvel fica dentro do terreno")
	_check(BuildRules.span(counter, 1) == Vector2(1, 2), "girado, troca largura e fundo")


func _test_problems() -> void:
	var room := _room()
	_check(_problem(room, _entry("parede_reboco", 3, 0)) != "", "duas paredes não ficam na mesma borda")
	_check(_problem(room, _entry("parede_reboco", 9, 4)) != "", "nem no terreno dos outros")
	_check(_problem(room, _entry("barril", 1.5, 0.5)) != "", "não se tapa a porta por dentro")
	_check(_problem(room, _entry("tapete_azul", 2, 1.5)) == "", "mas um tapete na porta pode")
	_check(_problem(room, _entry("balcao", 4, 2.5)) != "", "um móvel não atravessa a parede")
	_check(_problem(room, _entry("balcao", 3, 2.5)) == "", "e cabe encostado nela")
	_check(_problem(room, _entry("mesa_de_quintal", 6.5, 6.5)) == "", "a mesa de quintal fica fora")
	_check(_problem(room, _entry("mesa_de_quintal", 2, 2.5)) != "", "e não dentro")
	_check(_problem(room, _entry("mesa_2_lugares", 6.5, 6.5)) != "", "a mesa do salão, o contrário")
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
	var wall: Dictionary = room.pop_at(2)
	_check(BuildRules.enclosed(LOT, room).is_empty(), "sem uma parede, nada fica fechado")
	room.append(_entry("meia_parede", wall["x"], wall["z"]))
	_check(BuildRules.enclosed(LOT, room).is_empty(), "a meia parede não fecha")
	var two := _room() + [_entry("parede_reboco", 2, 1, 1), _entry("parede_reboco", 2, 3, 1)]
	_check(BuildRules.regions(BuildRules.enclosed(LOT, two)).size() == 1, "uma parede no meio não divide o telhado")
	_check(BuildRules.wall_between([_entry("parede_pedra", 6, 3, 1)], Vector2(4, 3), Vector2(8, 3)), "a parede segura o barulho")
	_check(not BuildRules.wall_between([_entry("meia_parede", 6, 3, 1)], Vector2(4, 3), Vector2(8, 3)), "a meia parede não")


## O telhado cobre a sala toda, seja qual for o desenho dela.
func _test_roof() -> void:
	var shapes := {
		"um quadrado": [Vector2i(0, 0)],
		"um L": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(0, 2)],
		"um pátio": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2)],
	}
	for called: String in shapes:
		var cells: Array[Vector2i] = []
		cells.assign(shapes[called])
		var faces := RoofShape.mesh(cells).get_faces()
		for cell in cells:
			for spot: Vector2 in [Vector2(0.4, 0.7), Vector2(1.3, 0.55), Vector2(1.7, 1.6)]:
				var point := Vector2(cell) * BuildRules.MODULE + spot
				_check(_covered(faces, point), "o telhado de %s cobre %s" % [called, point])


func _covered(faces: PackedVector3Array, point: Vector2) -> bool:
	for index in range(0, faces.size(), 3):
		var a := Vector2(faces[index].x, faces[index].z)
		var b := Vector2(faces[index + 1].x, faces[index + 1].z)
		var c := Vector2(faces[index + 2].x, faces[index + 2].z)
		if Geometry2D.point_is_inside_triangle(point, a, b, c):
			return true
	return false


func _test_missing() -> void:
	GameState.new_game()
	var plot := BuildSite.PLOT
	var layout := GameState.building
	_check(BuildRules.missing(plot, layout).is_empty(), "a casinha do primeiro dia abre: %s" % [BuildRules.missing(plot, layout)])
	var without := layout.filter(func(entry: Dictionary) -> bool: return entry["x"] != 1.0 or entry["z"] != 0.0)
	_check(not BuildRules.missing(plot, without).is_empty(), "sem uma parede, não")
	without = layout.filter(func(entry: Dictionary) -> bool: return BuildRules.piece_of(entry).seats == 0)
	_check(not BuildRules.missing(plot, without).is_empty(), "nem sem mesa")
	var blocked := layout.duplicate()
	for z in range(1, 8, 2):
		blocked.append(_entry("parede_pedra", 2, z, 1))
	_check(not BuildRules.missing(plot, blocked).is_empty(), "nem com uma parede entre a porta e o resto")
	blocked[-2] = _entry("passagem_pedra", 2, 5, 1)
	_check(not BuildRules.missing(plot, blocked).has("deixe um caminho livre até a tina de lavar"), "uma passagem resolve: %s" % [BuildRules.missing(plot, blocked)])


func _test_money() -> void:
	GameState.new_game()
	var before := GameState.building.size()
	GameState.coins = 100
	var wall := _entry("parede_reboco", 3, 4)
	_check(not GameState.build_piece(wall), "sem madeira não se levanta parede")
	GameState.minerals["madeira"] = 3
	_check(GameState.build_piece(wall) and GameState.coins == 75 and GameState.mineral_stock("madeira") == 1, "a peça gasta moedas e madeira")
	GameState.dismantle(before)
	_check(GameState.coins == 87 and GameState.mineral_stock("madeira") == 3 and GameState.building.size() == before, "desmontar devolve a madeira e metade das moedas")
	_check(GameState.why_not_build(Catalog.piece("pia")) != "", "a pia é uma só")
	GameState.building.clear()
	for index in range(5):
		GameState.building.append(_entry("vaso_de_flores", index + 0.5, 5.5))
	_check(is_equal_approx(GameState.comfort(), 0.06), "a mesma peça conta três vezes para o conforto")
	for piece in Catalog.pieces():
		for index in range(3):
			GameState.building.append(_entry(piece.id, 0, 0))
	_check(is_equal_approx(GameState.comfort(), GameState.COMFORT_MAX), "o conforto tem um máximo")


func _test_land() -> void:
	GameState.new_game()
	_check(GameState.owns_parcel(0) and not GameState.owns_parcel(1), "ele começa com um pedaço")
	GameState.coins = 100
	_check(not GameState.buy_parcel(1), "sem moedas não se compra terreno")
	GameState.coins = 10000
	_check(not GameState.buy_parcel(8), "só se compra o pedaço vizinho")
	var last := 0
	for index in [1, 2, 5, 4, 3, 6, 7, 8]:
		_check(GameState.parcel_price() > last, "cada pedaço custa mais")
		last = GameState.parcel_price()
		_check(GameState.buy_parcel(index), "compra o pedaço %d" % index)
	_check(GameState.owns_all_land(), "até o terreno inteiro")


func _test_save() -> void:
	GameState.new_game()
	GameState.building.append(_entry("parede_pedra", 3, 4))
	var size := GameState.building.size()
	GameState.save_game()
	var saved := JSON.stringify(GameState.to_dict())
	GameState.building.clear()
	_check(GameState.load_game() and JSON.stringify(GameState.to_dict()) == saved, "o save guarda a construção")
	var data := GameState.to_dict().duplicate(true)
	data["building"].append({"piece": "sumiu", "x": 1, "z": 1, "turn": 0})
	GameState.from_dict(data)
	_check(GameState.building.size() == size, "uma peça que não existe mais é ignorada")


func _key(action: String) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = GameSettings.DEFAULT_KEYS[action][0]
	event.pressed = true
	root.push_input(event)
	await process_frame


## Clica num ponto do terreno, ou arrasta de `from` a `to`.
func _drag(build: BuildMode, from: Vector2, to := Vector2.INF, box := false) -> void:
	build.aim_at(from)
	build.press(box)
	if to.is_finite():
		build.aim_at(to)
	build.release()


func _count(id: String) -> int:
	return GameState.building.filter(func(entry: Dictionary) -> bool: return entry["piece"] == id).size()


func _test_in_scene() -> void:
	GameState.new_game()
	GameState.coins = 3000
	GameState.reputation = 50
	GameState.minerals = {"madeira": 99, "pedra": 99, "carvao": 9, "ferro": 9, "cobre": 9}
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for _index in range(3):
		await physics_frame
	var build: BuildMode = scene.build
	var site: BuildSite = scene.site
	await _key("build_mode")
	_check(build.is_active() and build.panel.is_open(), "B sobe a vista e abre a barra das peças")
	# O teste aponta para onde quer, não para o mouse.
	build.set_process(false)

	# Compra o pedaço ao lado e estende o salão para ele, arrastando.
	build.take_piece(Catalog.piece("parede_reboco"))
	_drag(build, Vector2(8, 0), Vector2(14, 6), true)
	_check(_count("parede_reboco") == 6, "não se constrói no terreno dos outros")
	build.let_go()
	var coins := GameState.coins
	_drag(build, Vector2(12, 4))
	_check(GameState.owns_parcel(1) and GameState.coins == coins - 150, "um clique compra o pedaço vizinho")
	build.take_piece(Catalog.piece("parede_reboco"))
	coins = GameState.coins
	_drag(build, Vector2(8, 0), Vector2(14, 6), true)
	_check(site.inside.size() == 16 + 9, "arrastar com Shift fecha a sala nova: %d" % site.inside.size())
	_check(GameState.coins < coins, "e cobra a fileira")
	await _key("build_cancel")
	_check(build.piece == null and build.is_active(), "X larga a peça e continua construindo")

	# Derruba uma parede do meio, desfaz e refaz.
	build.take_hammer()
	var walls := _count("parede_reboco")
	coins = GameState.coins
	_drag(build, Vector2(8, 5))
	_check(_count("parede_reboco") == walls - 1 and site.inside.size() == 25, "a marreta derruba a parede, e o telhado continua")
	build.undo()
	_check(_count("parede_reboco") == walls and GameState.coins == coins, "desfazer devolve a parede e as moedas")
	build.take_hammer()
	_drag(build, Vector2(8, 5))
	_drag(build, Vector2(0, 3))
	_check(_count("porta_madeira") == 1, "a porta da rua não cai")
	_drag(build, Vector2(7, 7.5))
	_check(_count("pia") <= 1, "a pia não se duplica")
	if _count("pia") == 0:
		build.undo()

	# Troca uma parede por janela com um clique, sem tirar antes.
	build.take_piece(Catalog.piece("janela_arco"))
	_drag(build, Vector2(14, 3))
	_check(_count("janela_arco") == 1 and site.inside.size() == 25, "a janela entra no lugar da parede")

	# Muda uma mesa de lugar, de graça.
	build.let_go()
	coins = GameState.coins
	_drag(build, Vector2(4.5, 4.5))
	_check(build.piece != null and build.piece.id == "mesa_2_lugares", "um clique pega a mesa")
	_drag(build, Vector2(10.5, 2.5))
	_check(GameState.coins == coins and scene.tables.size() == 2, "mudar de lugar é de graça")
	var moved := false
	for table in scene.tables:
		moved = moved or table.position.x > 8.0
	_check(moved, "e a mesa do turno vai junto")

	# Com o mouse de verdade: o clique na tela acha a mesa, e o botão direito larga.
	build.let_go()
	root.size = Vector2i(1600, 900)
	await process_frame
	build._move_camera(100.0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = build._camera.unproject_position(Vector3(10.5, 0.8, 2.5))
	click.global_position = click.position
	root.push_input(click, true)
	_check(build.piece != null and build.piece.id == "mesa_2_lugares", "o clique na tela pega a mesa em %s" % click.position)
	click = click.duplicate()
	click.button_index = MOUSE_BUTTON_RIGHT
	root.push_input(click, true)
	_check(build.piece == null and scene.tables.size() == 2, "o botão direito a devolve ao lugar")

	# Uma mesa no quintal novo.
	build.let_go()
	build.take_piece(Catalog.piece("mesa_de_quintal"))
	_drag(build, Vector2(11.5, 7.2))
	_check(scene.tables.size() == 3, "a mesa de quintal também recebe clientes")
	await _key("build_mode")
	_check(not build.is_active() and not build.panel.is_open(), "B de novo volta a andar")
	print("falta para abrir: ", site.missing)

	# As paredes seguram o garçom, e pela porta ele passa.
	await physics_frame
	await physics_frame
	scene.player.global_position = Vector3(1.0, 0.0, 1.0)
	await physics_frame
	_check(scene.player.test_move(scene.player.global_transform, Vector3(-2.0, 0.0, 0.0)), "a parede barra")
	scene.player.global_position = Vector3(1.0, 0.0, 3.0)
	await physics_frame
	_check(not scene.player.test_move(scene.player.global_transform, Vector3(-2.5, 0.0, 0.0)), "pela porta se passa")
	GameState.new_game()
	scene.queue_free()
	await process_frame
