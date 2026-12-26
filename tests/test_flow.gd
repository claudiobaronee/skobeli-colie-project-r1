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
	_test_sounds()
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
