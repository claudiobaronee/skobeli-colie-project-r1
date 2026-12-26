extends SceneTree
## Testes do game feel: o botão apertado cedo, a tolerância do golpe, a parada
## do tempo, o tremor pela força, o achatar que volta à forma e as partículas.
## Rodar: godot --headless --path . -s tests/test_feel.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0
var _feel := GameFeel.config


func _initialize() -> void:
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
	await process_frame
	await _test_hit_stop()
	await _test_squash()
	await _test_run()
	await _test_tavern()
	print("game feel: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _frames(count: int) -> void:
	for _index in range(count):
		await physics_frame


func _press(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


## Duas paradas juntas valem a mais longa, e o tempo sempre volta.
func _test_hit_stop() -> void:
	GameFeel.hit_stop(root, 0.05)
	await _wait(0.03)
	_check(is_equal_approx(Engine.time_scale, _feel.hitstop_speed), "o tempo para")
	GameFeel.hit_stop(root, 0.12)
	await _wait(0.06)
	_check(Engine.time_scale < 1.0, "a segunda estende a primeira")
	paused = true
	await _wait(0.12)
	_check(is_equal_approx(Engine.time_scale, 1.0), "e o tempo volta, mesmo com o jogo pausado")
	paused = false
	GameFeel.hit_stop(root, 0.1)
	_check(is_equal_approx(Engine.time_scale, 1.0), "logo depois de uma parada não vem outra")
	await _wait(_feel.hitstop_rest)


func _test_squash() -> void:
	var model := Node3D.new()
	model.scale = Vector3.ONE * 0.55
	root.add_child(model)
	GameFeel.squash(model, 0.3)
	_check(model.scale.y < 0.5 and model.scale.x > 0.55, "achata")
	await _wait(0.05)
	GameFeel.squash(model, 0.3)
	await _wait(_feel.squash_time + 0.1)
	_check(model.scale.is_equal_approx(Vector3.ONE * 0.55), "e volta à forma: %s" % model.scale)
	model.queue_free()


func _test_run() -> void:
	var run := load("res://dungeon.tscn").instantiate() as DungeonRun
	run.seed_override = 7
	run.return_scene = ""
	root.add_child(run)
	await physics_frame
	for enemy in run.enemies:
		enemy.queue_free()
	run.enemies.clear()
	await _frames(3)
	var hero := run.explorer
	var camera := run.follow_camera

	# O golpe apertado cedo sai assim que a recarga acaba; cedo demais, não.
	var swings := [0]
	hero.struck.connect(func(_what: String) -> void: swings[0] += 1)
	run._unhandled_input(_press(&"attack"))
	_check(hero._attack_cooldown > 0.0, "o primeiro golpe sai")
	run._unhandled_input(_press(&"attack"))
	await _frames(60)
	_check(swings[0] == 1, "um clique cedo demais se perde: %d" % swings[0])
	hero._attack_cooldown = _feel.input_buffer * 0.5
	run._unhandled_input(_press(&"attack"))
	await _frames(60)
	_check(swings[0] == 2, "um clique um pouco cedo golpeia: %d" % swings[0])
	hero._dash_cooldown = _feel.input_buffer * 0.5
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	run._unhandled_input(key)
	_check(hero._dash_left <= 0.0, "o dash ainda não pode")
	await _frames(8)
	_check(hero._dash_left > 0.0, "e sai sozinho quando pode")
	await _frames(20)
	_check(camera._dip > 0.0, "a vista desce no pouso")
	await _frames(60)
	_check(camera._dip < 0.002, "e volta")

	# A tolerância: saiu do alcance agora há pouco, ainda leva; há mais tempo, não.
	var ahead := hero.facing()
	for late: bool in [false, true]:
		var enemy := run.spawn_enemy("warrior", hero.global_position + ahead * 1.6)
		enemy.set_physics_process(false)
		await physics_frame
		var life := enemy.health
		hero._attack_cooldown = 0.0
		hero.attack()
		var away_at := 0.02 if late else 0.15
		while hero._hit_in > hero.ATTACK_HIT_DELAY - away_at:
			await physics_frame
		enemy.global_position = hero.global_position + ahead * 3.2
		await _frames(20)
		_check((enemy.health < life) != late, "tolerância do golpe (saiu cedo: %s): %d de %d" % [late, enemy.health, life])
		enemy.queue_free()
		run.enemies.clear()
		await _wait(0.3)

	# O tremor cresce com a força; o golpe crítico para o tempo e o comum não.
	var tank := run.spawn_enemy("warrior", hero.global_position + ahead * 1.6)
	tank.set_physics_process(false)
	await physics_frame
	tank.max_health = 100
	tank.health = 100
	camera._trauma = 0.0
	tank.take_hit(1, ahead)
	var weak := camera._trauma
	_check(is_equal_approx(Engine.time_scale, 1.0), "golpe comum não para o tempo")
	var shape := tank.find_children("*", "CollisionShape3D", false, false)[0] as CollisionShape3D
	_check(tank._model.scale.y < SkeletonEnemy.MODEL_SCALE and shape.global_transform.basis.get_scale().is_equal_approx(Vector3.ONE), "o modelo achata e a colisão não")
	camera._trauma = 0.0
	tank.take_hit(8, ahead)
	_check(camera._trauma > weak + 0.2, "golpe forte treme mais: %.2f e %.2f" % [weak, camera._trauma])
	tank.take_hit(60, ahead)
	_check(Engine.time_scale < 1.0, "golpe crítico para o tempo")
	await _wait(0.5)
	_check(is_equal_approx(Engine.time_scale, 1.0), "e o tempo volta")
	tank.take_hit(100, ahead)
	_check(Engine.time_scale < 1.0, "matar também")
	await _wait(0.5)
	camera._trauma = 1.0
	Engine.time_scale = 0.0
	await _wait(1.0 / _feel.shake_decay + 0.15)
	_check(camera._trauma <= 0.0, "o tremor acaba mesmo com o tempo parado")
	Engine.time_scale = 1.0

	# Levar um golpe: treme pela parte da vida que saiu.
	hero._invulnerable = 0.0
	hero.invincible = false
	hero.take_hit(0.5, Vector3.RIGHT)
	weak = camera._trauma
	camera._trauma = 0.0
	hero._invulnerable = 0.0
	hero.take_hit(3.0, Vector3.RIGHT)
	_check(camera._trauma > weak and Engine.time_scale < 1.0, "um golpe pesado treme mais e para o tempo")
	run.queue_free()
	await _wait(0.4)
	_check(is_equal_approx(Engine.time_scale, 1.0), "trocar de cena no meio não prende o tempo")


func _test_tavern() -> void:
	GameState.new_game()
	var game: Node3D = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _frames(5)
	for panel in game.find_children("*", "TavernPanel", true, false):
		if panel.has_method("close"):
			panel.close()
	game.dash_cooldown = _feel.input_buffer * 0.5
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	game._unhandled_input(key)
	_check(game.dash_time_left <= 0.0, "na taverna, o dash espera a recarga")
	await _frames(8)
	_check(game.dash_time_left > 0.0, "e sai sozinho")
	await _frames(14)
	_check(game.follow_camera._dip > 0.0, "e pousa")
	game.queue_free()
	await process_frame
