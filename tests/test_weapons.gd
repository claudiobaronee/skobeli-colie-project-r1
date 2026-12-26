extends SceneTree
## Testes das armas e do inventário único: a barra e a mochila, as flechas, o
## arco, o bastão e a magia dos quatro cajados na masmorra de verdade.
## Rodar: godot --headless --path . -s tests/test_weapons.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0
var _run: DungeonRun


func _initialize() -> void:
	GameState.save_path = "user://save_teste.json"
	await process_frame
	_test_bag()
	_test_old_save()
	await _test_panel()
	await _test_fight()
	print("armas: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


## Fabrica com o baú cheio.
func _craft(tool_id: String) -> void:
	for mineral in Catalog.minerals():
		GameState.minerals[mineral.id] = 99
	_check(GameState.craft(Catalog.tool(tool_id)), "fabrica %s (%s)" % [tool_id, GameState.why_not_craft(Catalog.tool(tool_id), {})])


func _test_bag() -> void:
	GameState.new_game()
	_craft("arco_de_caca")
	_check(GameState.hotbar.has("arco_de_caca"), "o arco aparece na barra")
	_check(GameState.arrow() != null and GameState.arrow().id == "flecha_de_pedra", "as flechas dele já valem")
	for tool_id in ["machado_de_pedra", "bastao_de_madeira", "vara_de_pesca", "cajado_de_fogo", "picareta_de_pedra", "bastao_de_ferro", "cajado_de_gelo", "cajado_do_trovao", "cajado_da_lua", "arco_de_prata"]:
		_craft(tool_id)
	for item in Catalog.tools():
		if item.on_bar() and GameState.tool_count(item.id) > 0:
			_check(GameState.hotbar.has(item.id) or GameState.bag_tools().has(item), "%s está na barra ou na mochila" % item.id)
	_check(not GameState.bag_tools().is_empty(), "o que não coube na barra está na mochila")
	var spare := GameState.bag_tools()[0]
	_check(GameState.place_on_bar(spare.id, 3) and GameState.hotbar[3] == spare.id and not GameState.bag_tools().has(spare), "da mochila vai para a barra")
	var moved := GameState.hotbar[5]
	GameState.place_on_bar(spare.id, 5)
	_check(GameState.hotbar[5] == spare.id and GameState.hotbar[3] == moved, "dentro da barra, os dois trocam")
	GameState.take_off_bar(5)
	_check(GameState.hotbar[5] == "" and GameState.bag_tools().has(spare), "tirado da barra, volta para a mochila")
	_craft("flecha_de_fogo")
	GameState.arrow_id = "flecha_de_pedra"
	_check(GameState.next_arrow().id != "flecha_de_pedra", "F troca de flecha")
	var bar := GameState.hotbar.duplicate()
	GameState.load_game()
	_check(GameState.hotbar == bar, "a barra fica no save")


## Um save de antes, com o arco fora da barra: ele aparece, com flechas.
func _test_old_save() -> void:
	GameState.new_game()
	var data := GameState.to_dict()
	data.erase("arrow_id")
	(data["tools"] as Dictionary)["arco_de_caca"] = 1
	(data["tools"] as Dictionary)["machado_velho"] = 1
	GameState.from_dict(JSON.parse_string(JSON.stringify(data)))
	_check(GameState.hotbar.has("arco_de_caca") and GameState.arrow() != null, "o arco do save antigo aparece na barra, com flechas")
	_check(not GameState.hotbar.has("machado_velho") and GameState.best_tool(ToolData.Kind.AXE) == null, "o machado velho não existe mais")


func _test_panel() -> void:
	GameState.new_game()
	_craft("arco_de_caca")
	var panel := InventoryPanel.new()
	root.add_child(panel)
	await process_frame
	panel.open()
	await process_frame
	_check(panel.find_child("Arrow_flecha_de_pedra", true, false) != null, "a mochila mostra as flechas fora da masmorra")
	var from := GameState.hotbar.find("arco_de_caca")
	panel.press_slot(from)
	panel.press_slot(8)
	_check(GameState.hotbar[8] == "arco_de_caca" and GameState.hotbar[from] == "", "dois cliques mudam o arco de lugar")
	panel.press_slot(8)
	panel.press_slot(8)
	await process_frame
	await process_frame
	var card := panel.find_child("Tool_arco_de_caca", true, false) as Button
	_check(card != null, "fora da barra, o arco aparece na mochila")
	if card != null:
		card.pressed.emit()
		panel.press_slot(1)
	_check(GameState.hotbar[1] == "arco_de_caca", "e volta para a barra")
	panel.close()
	panel.queue_free()
	await process_frame


func _foe(ahead: float, side := 0.0, kind := "warrior") -> SkeletonEnemy:
	var forward := _run.explorer.facing()
	var enemy := _run.spawn_enemy(kind, _run.explorer.global_position + forward * ahead + forward.cross(Vector3.UP) * side)
	enemy.max_health = 40
	enemy.health = 40
	enemy.dodge_chance = 0.0
	enemy.set_physics_process(false)
	return enemy


func _hold(tool_id: String) -> ToolData:
	GameState.place_on_bar(tool_id, 0)
	_run.select_slot(0)
	_run.ranged.mana = Magic.MAX_MANA
	_run.ranged._cooldown = 0.0
	return _run.explorer.tool


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _clear(list: Array) -> void:
	for enemy: SkeletonEnemy in list:
		_run.enemies.erase(enemy)
		enemy.queue_free()
	await physics_frame


func _test_fight() -> void:
	GameState.new_game()
	for tool_id in ["arco_de_caca", "bastao_de_madeira", "cajado_de_fogo", "cajado_de_gelo", "cajado_do_trovao", "cajado_da_lua", "flecha_de_fogo", "flecha_de_prata"]:
		_craft(tool_id)
	_run = (load("res://dungeon.tscn") as PackedScene).instantiate()
	_run.seed_override = 42
	_run.return_scene = ""
	root.add_child(_run)
	await physics_frame
	await _clear(_run.enemies.duplicate())
	_run.explorer.invincible = true
	_check(_run.explorer.tool != null and _run.explorer.tool.kind == ToolData.Kind.SWORD, "de mãos livres, ele entra com a espada")
	# Olha para o lado mais livre da sala.
	var best := 0.0
	var turn := 0.0
	for index in range(16):
		var angle := TAU * float(index) / 16.0
		_run.follow_camera.rotation = Vector3(0.0, angle, 0.0)
		await process_frame
		var ahead := _run.follow_camera.look_direction()
		var eye := _run.follow_camera.eye_position()
		var wall := Shot.first_wall(_run.get_world_3d(), eye, eye + ahead * 20.0, Callable())
		var free := 20.0 if wall == Vector3.INF else eye.distance_to(wall)
		if free > best:
			best = free
			turn = angle
	_run.follow_camera.rotation = Vector3(-0.08, turn, 0.0)
	await physics_frame
	await physics_frame
	_check(best > 4.0, "há espaço para atirar (%.1f)" % best)
	var reach := minf(best - 1.2, 5.0)

	# Bastão: pega os dos lados.
	_hold("bastao_de_madeira")
	var sides := [_foe(0.2, 1.8), _foe(0.2, -1.8)]
	await physics_frame
	_check(_run.explorer.swing_hits() == 2, "o bastão varre os dois lados")
	await _clear(sides)

	# Arco: puxado tira tudo, meio puxado tira metade.
	var bow := _hold("arco_de_caca")
	_check(_run.held.uses_left() and not _run._fp_left_hand.visible, "o arco usa as duas mãos")
	GameState.arrow_id = "flecha_de_prata"
	var foe := _foe(reach)
	await physics_frame
	var before := GameState.tool_count("flecha_de_prata")
	_check(_run.ranged.shoot(bow, 1.0) != null and GameState.tool_count("flecha_de_prata") == before - 1, "o tiro gasta uma flecha")
	await _wait(0.8)
	_check(foe.health == 40 - bow.damage - 3, "a flecha acerta o que está na mira (%d)" % foe.health)
	_check(_run.ranged.arrow_damage(bow, GameState.arrow(), 0.4) < bow.damage + 3, "sem puxar tudo, tira menos")
	foe.health = 40
	GameState.arrow_id = "flecha_de_fogo"
	_run.ranged.shoot(bow, 1.0)
	await _wait(3.2)
	_check(foe.health <= 40 - bow.damage - Magic.BURN_TICKS, "a flecha de fogo deixa queimando (%d)" % foe.health)
	for arrow in GameState.arrows():
		GameState.tools.erase(arrow.id)
	var said := []
	_run.ranged.refused.connect(func(text: String) -> void: said.append(text))
	_run.ranged.press(bow)
	_check(said.size() == 1 and _run.ranged.shoot(bow, 1.0) == null, "sem flechas, avisa e não atira")
	await _clear([foe])

	# Fogo: explode e pega o vizinho.
	var pair := [_foe(reach), _foe(reach, 1.2)]
	await physics_frame
	var staff := _hold("cajado_de_fogo")
	_check(_run.ranged.cast(staff) and _run.ranged.mana < Magic.MAX_MANA, "a magia gasta mana")
	_check(not _run.ranged.cast(staff), "e espera a recarga")
	await _wait(3.4)
	_check(pair[0].health <= 40 - staff.damage - Magic.BURN_TICKS, "a bola de fogo acerta e queima (%d)" % pair[0].health)
	_check(pair[1].health < 40, "a explosão pega quem está perto")
	_run.ranged.mana = 1.0
	_run.ranged._cooldown = 0.0
	_check(not _run.ranged.cast(staff) and said.size() == 2, "sem mana, avisa e não lança")

	# Gelo: deixa lento.
	staff = _hold("cajado_de_gelo")
	pair[0].health = 40
	_run.ranged.cast(staff)
	await _wait(0.9)
	_check(pair[0].health < 40 and pair[0].pace < 1.0, "o gelo acerta e deixa lento (%d)" % pair[0].health)
	await _wait(Magic.CHILL_TIME + 0.2)
	_check(pair[0].pace == 1.0, "o gelo derrete")

	# Trovão: na hora, e pula.
	staff = _hold("cajado_do_trovao")
	pair[0].health = 40
	pair[1].health = 40
	_run.ranged.fire_spell(staff)
	_check(pair[0].health < 40 and pair[1].health < 40, "o raio pula de um para o outro (%d, %d)" % [pair[0].health, pair[1].health])

	# Lua: procura e cura.
	staff = _hold("cajado_da_lua")
	pair[0].health = 40
	_run.explorer.health = 1.0
	_run.ranged.fire_spell(staff)
	await _wait(2.5)
	_check(pair[0].health < 40 and _run.explorer.health > 1.0, "a lua acha o inimigo e cura quem lançou (%d, %.2f)" % [pair[0].health, _run.explorer.health])
	await _clear(pair)

	# O rei também leva magia.
	var minion := _foe(reach, 0.0, "minion")
	minion.health = 2
	minion.ignite(3)
	await _wait(1.6)
	_check(not is_instance_valid(minion) or not minion.is_alive(), "o fogo termina de derrubar")
	_run.queue_free()
	await process_frame
