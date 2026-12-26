extends SceneTree
## Testes do ritmo do turno: o aperto na hora certa que termina a tarefa, o E
## guardado durante uma tarefa, o combo de servir depressa e os sons.
## Rodar: godot --headless --path . -s tests/test_flow.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0
var _game: Node


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
	await process_frame
	# Os testes servem um grupo de quatro.
	for entry in GameState.building:
		if entry["piece"] == "mesa_2_lugares":
			entry["piece"] = "mesa_4_lugares"
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	for _index in range(3):
		await physics_frame
	_game.set_process(false)
	_game.set_physics_process(false)
	_game.planning = false
	_test_timing()
	_test_buffer()
	_test_streak()
	_test_streak_tip()
	_test_wrong_food()
	_test_same_dish()
	_test_closing()
	_test_sounds()
	_test_body_shadow()
	await _test_music()
	print("ritmo: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + what)


func _press_e() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	_game._unhandled_input(event)


func _clear_mugs() -> void:
	for mug in _game.ready_cups:
		mug.queue_free()
	_game.ready_cups.clear()


func _test_timing() -> void:
	_game.player.global_position = _game._role_spot("barril")
	_press_e()
	_check(_game.task_kind == "fill" and _game.task_time_left > 0.0, "E no barril começa a encher")
	_game._update_task(_game.FILL_TIME * (_game.TIMING_START + 0.05))
	_press_e()
	_check(_game.task_time_left <= 0.0 and _game.ready_cups.size() == 1, "E na hora certa termina na hora")
	_check(not _game.interact_buffered, "o aperto certo não fica guardado")
	_press_e()
	_game._update_task(_game.FILL_TIME * 0.1)
	_press_e()
	_check(_game.task_time_left > 0.0, "cedo demais não termina")
	_game._update_task(_game.FILL_TIME * 0.35)
	_press_e()
	_check(_game.task_time_left > 0.0 and _game.ready_cups.size() == 1, "só há uma chance por tarefa")
	_game.interact_buffered = false
	_game._update_task(10.0)
	_check(_game.ready_cups.size() == 2 and _game.task_kind == "", "sem acertar, a tarefa acaba no tempo dela")
	_clear_mugs()


func _test_buffer() -> void:
	_game.player.global_position = _game._role_spot("barril")
	_press_e()
	_game._update_task(_game.FILL_TIME * 0.9)
	_press_e()
	_check(_game.interact_buffered, "E durante a tarefa fica guardado")
	_game._update_task(10.0)
	_check(_game.ready_cups.size() == 1 and _game.task_kind == "fill" and _game.task_time_left > 0.0, "o E guardado começa a caneca seguinte")
	_check(not _game.interact_buffered, "o E guardado vale uma vez só")
	_game._update_task(10.0)
	_check(_game.ready_cups.size() == 2 and _game.task_time_left <= 0.0, "depois dele a fila acaba")
	_clear_mugs()


func _test_streak() -> void:
	var streak := ServingStreak.new()
	_check(streak.serve(1.0) and is_zero_approx(streak.bonus()), "o primeiro prato não dá bônus")
	streak.serve(ServingStreak.FAST_PATIENCE)
	_check(streak.count == 2 and is_equal_approx(streak.bonus(), 0.1), "o segundo dá 10%")
	for _index in range(20):
		streak.serve(0.9)
	_check(is_equal_approx(streak.bonus(), ServingStreak.MAX_BONUS), "o bônus tem teto")
	_check(not streak.serve(0.3) and streak.count == 0 and streak.best == 22, "um prato demorado zera, e o melhor fica")
	_check(not streak.lose(), "sem combo não há o que perder")


## Os mesmos dois pratos, com e sem combo, pelo caminho normal de servir.
func _test_streak_tip() -> void:
	_game.streak.reset()
	var first := _serve(1.0)
	_check(_game.streak.count == 1 and first > 0, "servir depressa começa o combo")
	_game.streak.count = 5
	var later := _serve(1.0)
	_check(_game.streak.count == 6 and later > first, "no combo a gorjeta é maior (%d > %d)" % [later, first])
	_serve(0.3)
	_check(_game.streak.count == 0, "servir devagar zera o combo")
	_game.streak.count = 3
	_game._count_lost(0)
	_check(_game.streak.count == 3, "sem ninguém perdido o combo fica")
	_game._count_lost(1)
	_check(_game.streak.count == 0, "um grupo que desiste zera o combo")
	_game._restart_shift()
	_check(_game.streak.best == 0, "o dia novo começa sem combo")
	_game.planning = false


## Serve um prato a um grupo de 4 com esta paciência e devolve a gorjeta.
func _serve(patience: float) -> int:
	var table: Table = null
	for candidate in _game.tables:
		if candidate.capacity >= 4:
			table = candidate
	var profile := GuestGroup.PROFILE_RELAXED
	var group := GuestGroup.new(99, profile, 4, GuestGroup.models_for(profile), _game.customer_animations)
	group.enter_queue(_game)
	group.sit_at(_game, table.position_3d())
	table.seat(group)
	table.take_order(Catalog.recipes()[0])
	table.order.update(table.order.prep_total)
	_game._pick_up_order(table)
	group.patience = group.max_patience * patience
	var before: int = _game.tips
	_game._interact_with_table(table)
	table.reset()
	return _game.tips - before


## Senta um grupo na mesa e anota este prato.
func _order_at(table: Table, dish: RecipeData, drink := Drink.NONE) -> Order:
	var profile := GuestGroup.PROFILE_RELAXED
	var group := GuestGroup.new(99, profile, 2, GuestGroup.models_for(profile), _game.customer_animations)
	group.enter_queue(_game)
	group.sit_at(_game, table.position_3d())
	table.seat(group)
	return table.take_order(dish, drink)


func _stand_at(table: Table) -> void:
	_game.player.global_position = table.position_3d() + Vector3(-1.8, 0.0, 0.0)


## A mesa recusa o prato de outra: ele fica na mão e a paciência cai.
func _test_wrong_food() -> void:
	var one: Table = _game.tables[0]
	var two: Table = _game.tables[1]
	_order_at(one, Catalog.recipe("prato_executivo"))
	_order_at(two, Catalog.recipe("ensopado_de_cogumelo"), Drink.TEA)
	one.order.update(one.order.prep_total)
	_game._pick_up_order(one)
	_stand_at(two)
	_check(_game._get_available_action().get("kind") == "wrong" and _game._get_available_action()["mesa"] == two, "dá para oferecer à mesa errada: %s" % [_game._get_available_action()])
	_game.streak.count = 3
	_game._perform_interaction()
	_check(is_equal_approx(two.group.patience_fraction(), 1.0 - _game.WRONG_FOOD_PATIENCE), "ela perde paciência")
	_check(two.state == Table.State.WAITING_FOR_FOOD and _game._hand_holding(one.order) >= 0 and _game.streak.count == 0, "recusa, o prato fica na mão e o combo acaba")
	_game._perform_interaction()
	_check(is_equal_approx(two.group.patience_fraction(), 1.0 - _game.WRONG_FOOD_PATIENCE), "um aperto repetido não conta duas vezes")
	_stand_at(one)
	_check(_game._get_available_action().get("kind") == "table", "na mesa certa, E entrega")
	_game._perform_interaction()
	_check(one.state == Table.State.EATING, "e ela come")
	_stand_at(two)
	_game.hands[0]["drink"] = Drink.BEER
	_check(_game._get_available_action().get("kind") == "wrong", "a bebida errada também se recusa")
	_game._refuse_time = 0.0
	for _index in range(3):
		_game._refuse_time = 0.0
		_game._perform_interaction()
	var lost: int = _game.lost_groups
	two.update(0.01)
	_check(two.state == Table.State.FREE and _game.lost_groups == lost + 1, "insistindo, o grupo vai embora")
	_game._empty_hand(0)
	_check(_game._get_available_action().get("kind") != "wrong", "sem nada na mão não há o que recusar")
	one.reset()


## O mesmo prato serve para qualquer mesa que o pediu, e a outra continua esperando.
func _test_same_dish() -> void:
	var one: Table = _game.tables[0]
	var two: Table = _game.tables[1]
	for table: Table in [one, two]:
		_order_at(table, Catalog.recipe("prato_executivo"))
	one.order.update(one.order.prep_total)
	_game._pick_up_order(one)
	_stand_at(two)
	_check(_game._get_available_action().get("kind") == "table", "o mesmo prato serve para a outra mesa")
	_game._perform_interaction()
	_check(two.state == Table.State.EATING and one.state == Table.State.WAITING_FOR_FOOD, "uma come e a outra espera")
	_check(one.order.state == Order.State.PREPARING and _game._hand_holding(one.order) < 0, "e a cozinha termina o que falta para ela")
	one.order.update(one.order.prep_total)
	_game._pick_up_order(one)
	_game._interact_with_table(one)
	_check(one.state == Table.State.EATING, "que também come")
	one.reset()
	two.reset()


## Com o tempo esgotado: a dica diz o que falta, e Enter fecha assim mesmo.
func _test_closing() -> void:
	_game._restart_shift()
	_game.planning = false
	_game._start_closing()
	_order_at(_game.tables[0], Catalog.recipe("prato_executivo"))
	_order_at(_game.tables[1], Catalog.recipe("prato_executivo"))
	_game.tables[1].order.update(100.0)
	_game._pick_up_order(_game.tables[1])
	_game._interact_with_table(_game.tables[1])
	_game._spawn_mess(Vector3(2.0, 0.0, 3.0), FloorMess.Kind.CRUMBS)
	_game.hands[0]["dishes"] = true
	var hint := str(_game._hint_parts())
	_check(hint.contains("2 mesas com gente") and hint.contains("1 sujeira") and hint.contains("louça") and hint.contains("fechar"), "a dica diz o que falta: " + hint)
	_game._update_hud()
	_check(_game.hud._bubbles.keys().any(func(key: String) -> bool: return key.begins_with("mess_")), "um balão mostra a sujeira")
	_check(not _game._service_done(), "e o dia espera")
	_game.cash = 100
	var scores: int = _game.shift_scores.size()
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ENTER
	event.pressed = true
	_game._unhandled_input(event)
	_check(_game._service_done() and _game.chores_left == 3, "Enter fecha com o que ficou por arrumar: %d" % _game.chores_left)
	_check(_game.cash == 100 - 3 * _game.CHORE_PRICE and _game.shift_scores.size() == scores + 2, "a arrumação se paga, e os dois grupos dão nota")
	_game._process(0.01)
	_check(_game.shift_finished and _game.day_notes[0].contains("arrumação") or _game.day_notes.size() > 1, "o resumo aparece e conta")
	_game._restart_shift()
	_game.planning = false


## Todo som pedido no código existe na pasta.
func _test_sounds() -> void:
	var names: Dictionary = {}
	var call_pattern := RegEx.create_from_string("Sfx\\.(play|play_at|play_any|music|start_chore)\\((.*)")
	var text_pattern := RegEx.create_from_string("\"([a-z_]+)\"")
	for path in ["res://scripts/restaurant_demo.gd", "res://scripts/ui/pause_menu.gd", "res://scripts/dungeon/dungeon_run.gd",
			"res://scripts/dungeon/explorer.gd", "res://scripts/dungeon/skeleton_enemy.gd"]:
		for line in FileAccess.get_file_as_string(path).split("\n"):
			var call := call_pattern.search(line)
			if call == null:
				continue
			for found in text_pattern.search_all(call.get_string(2)):
				if found.get_string(1) not in ["fainted", "stairs"]:
					names[found.get_string(1) + ("_1" if call.get_string(1) == "play_any" else "")] = true
	for extra in ["clique", "burburinho", "passo_madeira_3", "passo_terra_3", "rocha_2"]:
		names[extra] = true
	_check(names.size() > 30, "achou os sons no código (%d)" % names.size())
	for sound: String in names:
		_check(load(Sfx.DIR + sound + ".wav") is AudioStream, "existe o som " + sound)


## Em primeira pessoa o corpo só faz sombra (inteiro, também depois de trocar de
## roupa) e aparece na vista de cima; as mãos não fazem sombra.
func _test_body_shadow() -> void:
	_game._dress_waiter()
	_check(_body_is(GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY), "o corpo do garçom faz sombra sem aparecer")
	_game.follow_camera.visible = false
	_check(_body_is(GeometryInstance3D.SHADOW_CASTING_SETTING_ON), "o corpo aparece na vista de cima")
	_game.follow_camera.visible = true
	_check(_body_is(GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY), "o corpo some de novo ao voltar a andar")
	for hand: FirstPersonHand in _game.waiter_hands._hands:
		for mesh in hand.find_children("*", "MeshInstance3D", true, false):
			_check(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "a mão não faz sombra")


func _body_is(shadow: int) -> bool:
	var seen := 0
	for node in _game.waiter_model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.visible:
			seen += 1
			# A sombra do sol pula as camadas que a câmera não desenha.
			if mesh.cast_shadow != shadow or mesh.layers & FollowCamera.BODY_LAYER:
				return false
	return seen > 0


func _test_music() -> void:
	_game.shift_time_left = 0.1
	_game._update_sound()
	await process_frame
	var box := root.get_node_or_null("Sfx") as Sfx
	_check(box != null and box._music.playing, "a música toca")
	_check(box._music_speed > 1.2, "a música corre no fim do turno")
	var stream := box._music.stream as AudioStreamWAV
	_check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.loop_end > stream.mix_rate * 30, "a música se repete inteira")
	Sfx.set_volumes(0.0, 0.5)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(Sfx.MUSIC_BUS)), "volume zero deixa a música muda")
	Sfx.set_volumes(1.0, 1.0)
	_check(is_zero_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(Sfx.MUSIC_BUS))), "volume cheio não muda o som")
