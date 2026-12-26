extends SceneTree
## Testes da armadura: vestir muda os corações e a redução de dano, o set
## completo dá o bônus, as peças só se vestem depois de achadas, o que cai na
## masmorra vai para a coleção (mesmo desmaiando) e tudo fica no save. Também
## confere o explorador (dano reduzido, escudo de frente) e o manequim da
## taverna e a tela de inventário (Tab).
## Rodar: godot --headless --path . -s tests/test_armor.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
	await process_frame
	_test_catalog()
	_test_stats()
	_test_save()
	await _test_explorer()
	await _test_drops()
	await _test_mannequin()
	await _test_inventory_tavern()
	await _test_inventory_dungeon()
	print("armadura: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.001


func _give(ids: Array[String]) -> void:
	GameState.bring_home({}, false, [], ids)


func _test_catalog() -> void:
	_check(Catalog.armors().size() == Catalog.ARMOR_PATHS.size(), "todas as peças carregam")
	for set_id in Catalog.ARMOR_SETS:
		var pieces := Catalog.armor_set_pieces(set_id)
		_check(pieces.size() == 4, "%s tem as quatro peças" % set_id)
		var slots := {}
		for piece in pieces:
			slots[piece.slot] = true
		_check(slots.size() == 4, "%s tem uma peça por espaço" % set_id)


func _test_stats() -> void:
	GameState.new_game()
	var base := GameState.armor_stats()
	_check(int(base["hearts"]) == GameState.BASE_HEARTS, "sem armadura, os corações de base")
	_check(_near(float(base["reduction"]), 0.0), "sem armadura, sem redução")
	_check(not GameState.equip_armor("ferro_elmo"), "não dá para vestir o que não foi achado")

	_give(["ferro_elmo", "ferro_peitoral", "ferro_escudo", "ferro_botas", "couro_elmo"])
	_check(GameState.equip_armor("ferro_elmo"), "a peça achada se veste")
	_check(int(GameState.armor_stats()["hearts"]) == GameState.BASE_HEARTS + Catalog.armor("ferro_elmo").hearts, "o elmo dá corações")
	GameState.equip_armor("ferro_peitoral")
	_check(_near(float(GameState.armor_stats()["reduction"]), Catalog.armor("ferro_peitoral").reduction), "o peitoral reduz o dano")
	_check(GameState.full_set() == "", "duas peças ainda não são um set")
	GameState.equip_armor("ferro_escudo")
	GameState.equip_armor("ferro_botas")
	var full := GameState.armor_stats()
	_check(GameState.full_set() == "ferro_da_guarda", "as quatro peças do Ferro fazem o set")
	_check(int(full["hearts"]) == GameState.BASE_HEARTS + 2 + 2, "o set do Ferro dá +2 corações além do elmo")
	_check(float(full["block"]) > 0.0, "o escudo deixa bloquear")
	_check(float(full["dash_cooldown"]) > 0.0, "as botas encurtam o dash")
	_give(["rei_elmo", "rei_peitoral", "rei_escudo", "rei_botas"])
	for id in ["rei_elmo", "rei_peitoral", "rei_escudo", "rei_botas"]:
		GameState.equip_armor(id)
	var royal := GameState.armor_stats()
	_check(GameState.full_set() == "reliquias_do_rei" and int(royal["hearts"]) == 9 and int(royal["damage"]) == 1, "as Relíquias do Rei dão 9 corações e +1 de dano")
	_check(_near(float(royal["reduction"]), 0.5) and _near(float(royal["block"]), 0.85) and _near(float(royal["dash_cooldown"]), 0.15), "e 50% menos dano, bloqueio de 85% e dash mais rápido")
	GameState.equip_armor("couro_elmo")
	_check(GameState.full_set() == "", "trocar uma peça desfaz o set")
	_check(GameState.equipped_piece("head").id == "couro_elmo", "a peça nova fica no lugar da antiga")
	GameState.unequip_armor("shield")
	_check(_near(float(GameState.armor_stats()["block"]), 0.0), "sem escudo, sem bloqueio")

	GameState.debug_mode = true
	_check(GameState.owns_armor("barbaro_elmo"), "no modo debug toda peça conta como achada")
	GameState.debug_mode = false


func _test_save() -> void:
	GameState.new_game()
	_give(["couro_elmo", "couro_peitoral", "couro_escudo", "couro_botas"])
	for id in ["couro_elmo", "couro_peitoral", "couro_escudo", "couro_botas"]:
		GameState.equip_armor(id)
	GameState.armor_owned.clear()
	GameState.armor_equipped.clear()
	GameState.load_game()
	_check(GameState.armor_owned.size() == 4, "as peças achadas ficam no save")
	_check(GameState.full_set() == "couro_do_batedor", "o que está vestido fica no save")
	_check(_near(float(GameState.armor_stats()["torch"]), 30.0), "o set do Batedor dá 30 s de tocha")


func _new_run(seed_value: int) -> DungeonRun:
	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = seed_value
	run.return_scene = ""
	root.add_child(run)
	return run


func _test_explorer() -> void:
	GameState.new_game()
	_give(["ferro_elmo", "ferro_peitoral", "ferro_escudo", "ferro_botas"])
	for id in ["ferro_elmo", "ferro_peitoral", "ferro_escudo", "ferro_botas"]:
		GameState.equip_armor(id)
	var run := _new_run(42)
	for i in range(3):
		await physics_frame
	var explorer := run.explorer
	_check(_near(explorer.max_health, 10.0), "o explorador começa com os corações da armadura")
	_check(_near(explorer.health, 10.0), "e com a vida cheia")
	_check(explorer.has_shield(), "o explorador está com escudo")
	var reduction := float(explorer.stats["reduction"])
	var block := float(explorer.stats["block"])
	_check(_near(explorer.damage_taken(2.0), 2.0 * (1.0 - reduction)), "a armadura reduz o dano")
	_check(_near(explorer.damage_taken(2.0, true), 2.0 * (1.0 - reduction) * (1.0 - block)), "o escudo segura mais")
	_check(explorer.dash_cooldown() < Explorer.DASH_COOLDOWN, "as botas encurtam a recarga do dash")
	_check(_near(run.torch_time, DungeonRun.TORCH_TIME), "o Ferro não muda a tocha")
	# Um golpe de frente com o escudo erguido e outro pelas costas.
	explorer.blocking = true
	var before := explorer.health
	explorer.take_hit(2.0, -explorer.facing())
	_check(_near(before - explorer.health, explorer.damage_taken(2.0, true)), "bloqueando de frente, o escudo segura")
	await create_timer(Explorer.INVULNERABLE_TIME + 0.05).timeout
	explorer.blocking = true
	before = explorer.health
	explorer.take_hit(2.0, explorer.facing())
	_check(_near(before - explorer.health, explorer.damage_taken(2.0)), "pelas costas, o escudo não ajuda")
	run.queue_free()
	await process_frame

	# Sem armadura, o explorador é o de sempre.
	GameState.new_game()
	run = _new_run(42)
	await physics_frame
	_check(_near(run.explorer.max_health, float(Explorer.MAX_HEALTH)), "sem armadura, os corações de base")
	_check(not run.explorer.has_shield(), "sem escudo, não bloqueia")
	run.queue_free()
	await process_frame


func _test_drops() -> void:
	GameState.new_game()
	var run := _new_run(9)
	await physics_frame
	var pickup := run.drop_armor(run.explorer.global_position)
	_check(pickup != null and pickup.is_armor(), "uma peça de armadura cai")
	var armor_id := pickup.armor_id()
	_check(not GameState.armor_owned.has(armor_id), "a peça que cai é uma que ainda falta")
	run.collect(pickup)
	_check(run.found_armor.has(armor_id), "a peça vai para a mochila")
	var second := run.drop_armor(run.explorer.global_position)
	_check(second != null and second.armor_id() != armor_id, "não cai de novo a mesma peça")
	run.collect(second)
	run.finish("fainted")
	_check(GameState.armor_owned.has(armor_id) and GameState.armor_owned.has(second.armor_id()), "desmaiando, as peças achadas não se perdem")
	run.queue_free()
	await process_frame

	# As Relíquias só caem do rei, uma que falta por vez.
	GameState.new_game()
	for piece in GameState.missing_armor():
		_check(piece.set_id != "reliquias_do_rei", "as Relíquias não caem dos baús nem dos outros mobs")
	_check(GameState.missing_armor(true).size() == 4, "o rei tem as quatro Relíquias para dar")

	# Com tudo achado, nada mais cai.
	GameState.new_game()
	var everything: Array[String] = []
	for piece in Catalog.armors():
		everything.append(piece.id)
	_give(everything)
	run = _new_run(9)
	await physics_frame
	_check(run.drop_armor(run.explorer.global_position) == null, "com a coleção completa, não cai armadura")
	GameState.expedition_note = ""
	run.queue_free()
	await process_frame


func _test_mannequin() -> void:
	GameState.new_game()
	_give(["ferro_elmo"])
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await physics_frame
	scene.player.global_position = scene._role_spot("manequim")
	_check(scene._get_available_action().get("kind") == "armor", "perto do manequim, E abre a armadura")
	_check(not _wears(scene.waiter_model, "Knight_Helmet"), "o garçom começa sem elmo")
	GameState.equip_armor("ferro_elmo")
	scene.armor_panel.changed.emit()
	_check(_wears(scene.waiter_model, "Knight_Helmet"), "vestido no manequim, o elmo aparece no garçom")
	scene.queue_free()
	await process_frame


## Se o boneco mostra uma peça com esse nome (as originais do modelo ficam
## escondidas; as da armadura são cópias visíveis).
func _wears(model: Node, mesh_name: String) -> bool:
	for node in model.find_children("Vestido_" + mesh_name, "MeshInstance3D", true, false):
		if (node as MeshInstance3D).is_visible_in_tree():
			return true
	return false


func _press_tab() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_TAB
	event.pressed = true
	root.push_input(event)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	root.push_input(release)


## Os textos de todos os rótulos e dicas debaixo de um nó.
func _texts(node: Node) -> String:
	var parts: PackedStringArray = []
	for child in node.find_children("*", "Control", true, false):
		if child is Label:
			parts.append((child as Label).text)
		if (child as Control).tooltip_text != "":
			parts.append((child as Control).tooltip_text)
	return "\n".join(parts)


func _test_inventory_tavern() -> void:
	GameState.new_game()
	_give(["ferro_elmo", "couro_botas"])
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await physics_frame
	var tab_in_queue := false
	for event in InputMap.action_get_events("select_next_group"):
		tab_in_queue = tab_in_queue or (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_TAB)
	_check(not tab_in_queue, "o Tab não escolhe mais o grupo da fila")
	var panel: InventoryPanel = scene.inventory_panel
	_press_tab()
	_check(panel.is_open(), "Tab abre o inventário na taverna")
	_check(paused, "com o inventário aberto, o jogo pausa")
	_check(_texts(panel).contains("6 corações"), "o inventário mostra os corações de base")
	panel._equip("ferro_elmo")
	await process_frame
	_check(GameState.is_equipped("ferro_elmo"), "um clique na peça veste")
	_check(_texts(panel).contains("8 corações"), "vestir pela tela muda os status")
	_check(_wears(scene.waiter_model, "Knight_Helmet"), "vestir pela tela troca a roupa do garçom")
	_check(_texts(panel._pages["Despensa"]).contains("× %d" % GameState.stock("carne")), "a despensa mostra o que tem guardado")
	panel._unequip("head")
	await process_frame
	_check(not GameState.is_equipped("ferro_elmo"), "um clique no espaço tira a peça")
	_press_tab()
	_check(not panel.is_open(), "Tab fecha o inventário")
	_check(not paused, "fechando, o jogo continua")
	# Com outro painel aberto, o Tab não abre o inventário por cima.
	scene.armor_panel.open()
	_press_tab()
	_check(not panel.is_open(), "com o manequim aberto, o Tab não abre o inventário")
	scene.armor_panel.close()
	scene.queue_free()
	await process_frame


func _test_inventory_dungeon() -> void:
	GameState.new_game()
	_give(["ferro_elmo", "ferro_peitoral"])
	var run := _new_run(42)
	await physics_frame
	run.backpack["cogumelo_das_cavernas"] = 4
	run.backpack["carne"] = 2
	run.found_armor.append("barbaro_botas")
	var panel := run.inventory_panel
	_press_tab()
	_check(panel.is_open() and paused, "Tab abre o inventário na masmorra e pausa")
	var bag := _texts(panel._pages["Mochila"])
	_check(bag.contains("× 4") and bag.contains("× 2"), "a mochila mostra o que foi pego")
	_check(bag.contains("Botas de Pele"), "a mochila mostra a armadura achada")
	_check(_near(run.explorer.health, 6.0), "o explorador começa com 6 corações")
	panel._equip("ferro_elmo")
	await process_frame
	_check(_near(run.explorer.max_health, 8.0), "vestir na masmorra aumenta o máximo")
	_check(_near(run.explorer.health, 6.0), "vestir corações não cura")
	run.explorer.health = 8.0
	panel._unequip("head")
	await process_frame
	_check(_near(run.explorer.health, 6.0), "tirando o elmo, a vida não passa do novo máximo")
	_check(_near(run.explorer.max_health, 6.0), "e o máximo volta ao de base")
	panel._equip("ferro_peitoral")
	await process_frame
	_check(run.explorer.damage_taken(2.0) < 2.0, "o peitoral vestido na masmorra já reduz o dano")
	_press_tab()
	_check(not panel.is_open() and not paused, "Tab fecha e o jogo continua")
	run.queue_free()
	await process_frame
