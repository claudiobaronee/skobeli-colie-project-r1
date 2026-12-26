extends SceneTree
## Testes da masmorra: a planta do andar (mesma semente, mesmo andar; toda
## sala alcançável), a volta com a mochila (inteira pela escada ou pela
## tocha, metade ao desmaiar), quantas idas quiser por dia, e a cena de verdade: espada
## acertando esqueleto, saque caindo e indo para a mochila.
## Rodar: godot --headless --path . -s tests/test_dungeon.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	Story.quiet = true
	# Aqui se contam passos da física; a parada do tempo tem o teste dela (test_feel).
	GameFeel.config.hitstop_critical = 0.0
	GameFeel.config.hitstop_heavy = 0.0
	await process_frame
	_test_layout()
	_test_bring_home()
	_test_enemy_stats()
	await _test_run()
	await _test_debug_keys()
	await _test_dodge()
	await _test_rogue()
	await _test_tavern_cave()
	await _test_catacombs()
	await _test_bandits()
	await _test_nest()
	await _test_library()
	await _test_throne()
	await _test_mining()
	await _test_hold_attack()
	_test_caves()
	await _test_caves_in_scene()
	await _test_eras()
	print("masmorra: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


## Segurar o clique golpeia sem parar; com a tocha na mão, não. J não ataca.
func _test_hold_attack() -> void:
	var run := load("res://dungeon.tscn").instantiate() as DungeonRun
	run.seed_override = 7
	run.return_scene = ""
	root.add_child(run)
	await physics_frame
	for enemy in run.enemies:
		enemy.queue_free()
	var swings := [0]
	run.explorer.struck.connect(func(_what: String) -> void: swings[0] += 1)
	var j := InputEventKey.new()
	j.physical_keycode = KEY_J
	j.pressed = true
	_check(not j.is_action_pressed("attack"), "J não ataca mais")
	_check(not GameSettings.rebindable_actions().has(&"attack"), "o golpe não entra na troca de teclas")
	Input.action_press("attack")
	for _index in range(30):
		await physics_frame
	_check(swings[0] == 0, "botão que já vinha apertado não golpeia")
	var press := InputEventAction.new()
	press.action = "attack"
	press.pressed = true
	run._unhandled_input(press)
	for _index in range(120):
		await physics_frame
	_check(swings[0] >= 3 and swings[0] <= 5, "segurando 2 s, os golpes seguem no ritmo normal (%d)" % swings[0])
	Input.action_release("attack")
	for _index in range(30):
		await physics_frame
	var after: int = swings[0]
	for _index in range(60):
		await physics_frame
	_check(swings[0] == after, "soltou, parou")
	run._unhandled_input(press)
	for _index in range(60):
		await physics_frame
	_check(swings[0] == after + 1, "um clique dá um golpe")
	for tool in Catalog.tools():
		if tool.kind == ToolData.Kind.TORCH:
			run.explorer.tool = tool
	Input.action_press("attack")
	run._holding_attack = true
	for _index in range(60):
		await physics_frame
	_check(swings[0] == after + 1 and run.placed_torches.is_empty(), "segurar não gasta as tochas")
	Input.action_release("attack")
	run.queue_free()
	await process_frame


func _test_layout() -> void:
	var first := DungeonLayout.generate(42)
	var again := DungeonLayout.generate(42)
	_check(first.signature() == again.signature(), "a mesma semente gera o mesmo andar")
	_check(first.floor_tiles.size() == again.floor_tiles.size(), "a mesma semente gera o mesmo chão")
	var different := 0
	for seed_value in range(1, 60):
		var layout := DungeonLayout.generate(seed_value)
		var count := layout.rooms.size()
		_check(count >= DungeonLayout.MIN_ROOMS and count <= DungeonLayout.MAX_ROOMS, "semente %d: número de salas" % seed_value)
		_check(layout.reachable_rooms() == 1, "semente %d: sem cavar, só se alcança a sala de entrada" % seed_value)
		_check(layout.reachable_rooms(true) == count, "semente %d: cavando, toda sala se alcança" % seed_value)
		_check(layout.treasure != layout.entrance, "semente %d: o baú não fica na entrada" % seed_value)
		_check(layout.rooms[layout.entrance]["kind"] == "entrance", "semente %d: a entrada está marcada" % seed_value)
		_check((layout.rooms[layout.entrance]["cell"] as Vector2i).x == 0, "semente %d: a entrada fica na coluna da esquerda" % seed_value)
		# Entre duas salas sempre há rocha: nenhuma sala encosta noutra.
		var apart := true
		for a in range(count):
			for b in range(a + 1, count):
				var grown := (layout.rooms[a]["rect"] as Rect2i).grow(1)
				apart = apart and not grown.intersects(layout.rooms[b]["rect"])
		_check(apart, "semente %d: as salas ficam separadas por rocha" % seed_value)
		if layout.signature() != first.signature():
			different += 1
	_check(different > 50, "sementes diferentes dão andares diferentes")
	_test_layout_rock()


## A tabela de EnemyStats, com a dificuldade 2 da Cripta rasa: o rogue tem
## menos vida que o minion, mas bate mais forte, e mais ainda pelas costas.
func _test_enemy_stats() -> void:
	var crypt := float(DungeonLevels.get_level(1)["difficulty"])
	_check(EnemyStats.health_at("minion", crypt) == 6 and EnemyStats.damage_at("minion", crypt) == 2, "na Cripta, o minion tem 6 de vida e 2 de dano")
	_check(EnemyStats.health_at("rogue", crypt) == 4, "na Cripta, o rogue tem 4 de vida")
	_check(EnemyStats.damage_at("rogue", crypt) == 3, "na Cripta, o rogue tira 3 de frente")
	_check(EnemyStats.backstab_at("rogue", crypt) == 4, "na Cripta, o rogue tira 4 pelas costas")
	_check(EnemyStats.backstab_at("minion", crypt) == EnemyStats.damage_at("minion", crypt), "sem backstab, pelas costas é o dano normal")
	for kind in ["minion", "rogue", "warrior", "mage"]:
		var enemy := SkeletonEnemy.new().setup(kind, null)
		enemy.set_difficulty(crypt)
		_check(enemy.max_health == EnemyStats.health_at(kind, crypt) and enemy.damage == EnemyStats.damage_at(kind, crypt), "o %s usa a tabela de EnemyStats" % kind)
		enemy.free()


func _test_bring_home() -> void:
	GameState.new_game()
	var day := GameState.day
	var first_seed := GameState.dungeon_seed()
	_check(first_seed == GameState.dungeon_seed(), "a semente da descida não muda")
	var kept := GameState.bring_home({"cogumelo_das_cavernas": 5, "carne": 3}, false)
	_check(GameState.stock("cogumelo_das_cavernas") == 5, "pela escada, a mochila inteira vai para a despensa")
	_check(GameState.stock("carne") == GameState.START_PANTRY["carne"] + 3, "ingredientes comuns somam ao que já havia")
	_check(int(kept.get("cogumelo_das_cavernas", 0)) == 5, "bring_home devolve o que entrou")
	var second_seed := GameState.dungeon_seed()
	_check(second_seed != first_seed, "no mesmo dia se desce de novo, a outro andar")
	GameState.finish_day(0, 0)
	_check(GameState.day == day + 1 and GameState.dungeon_seed() not in [first_seed, second_seed], "cada dia tem os seus andares")

	GameState.new_game()
	GameState.bring_home({"cogumelo_das_cavernas": 5, "carne": 3, "legumes": 1}, true)
	_check(GameState.stock("cogumelo_das_cavernas") == 2, "ao desmaiar, fica metade (5 vira 2)")
	_check(GameState.stock("carne") == GameState.START_PANTRY["carne"] + 1, "ao desmaiar, fica metade (3 vira 1)")
	_check(GameState.stock("legumes") == GameState.START_PANTRY["legumes"], "ao desmaiar, 1 vira 0")

	GameState.new_game()
	_check(not GameState.knows("ensopado_de_cogumelo"), "o ensopado começa trancado")
	var recipes: Array[String] = ["ensopado_de_cogumelo"]
	GameState.bring_home({}, true, recipes)
	_check(GameState.knows("ensopado_de_cogumelo"), "o pergaminho ensina a receita, mesmo desmaiando")
	var seed_now := GameState.dungeon_seed()
	GameState.load_game()
	_check(GameState.knows("ensopado_de_cogumelo") and GameState.dungeon_seed() == seed_now, "receita e contagem de idas ficam no save")


func _test_run() -> void:
	GameState.new_game()
	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 42
	run.return_scene = ""
	root.add_child(run)
	for i in range(3):
		await physics_frame
	_check(not run.enemies.is_empty(), "há esqueletos no andar")
	_check(run.explorer.health == Explorer.MAX_HEALTH, "o explorador começa com a vida cheia")

	# Um esqueleto logo à frente leva o golpe e é empurrado.
	var enemy := run.spawn_enemy("minion", run.explorer.global_position + run.explorer.facing() * 1.3)
	await physics_frame
	var before := enemy.health
	var start := enemy.global_position
	_check(run.explorer.swing_hits() >= 1, "a espada acerta o esqueleto à frente")
	_check(enemy.health == before - Explorer.ATTACK_DAMAGE, "o golpe tira vida")
	for i in range(6):
		await physics_frame
	_check(enemy.global_position.distance_to(start) > 0.1, "o golpe empurra o esqueleto")
	# Atrás dele não acerta.
	var behind := run.spawn_enemy("minion", run.explorer.global_position - run.explorer.facing() * 1.3)
	await physics_frame
	var behind_health := behind.health
	run.explorer.swing_hits()
	_check(behind.health == behind_health, "o golpe não acerta quem está atrás")

	# Morto, ele deixa cair algo, que vai para a mochila.
	var loot_before := run.loot.size()
	enemy.take_hit(99, Vector3.RIGHT)
	_check(not enemy.is_alive(), "o esqueleto morre sem vida")
	_check(run.loot.size() > loot_before, "o esqueleto deixa cair saque")
	_check(run.find_child("DustCloud", true, false) != null, "o esqueleto some numa nuvem de poeira")
	await process_frame
	_check(not is_instance_valid(enemy), "e não fica corpo no chão")
	var pickup: LootPickup = run.loot[run.loot.size() - 1]
	await create_timer(LootPickup.POP_TIME + 0.2).timeout
	# Caiu perto do explorador: ele já pode ter pegado sozinho.
	if is_instance_valid(pickup):
		_check(pickup.landed, "o saque cai no chão")
		run.collect(pickup)
	var carried := 0
	for item in run.backpack:
		carried += int(run.backpack[item])
	_check(carried > 0, "o saque vai para a mochila")

	# Sem esqueletos por perto, espera passar algum golpe que ele tenha levado.
	behind.take_hit(99, Vector3.LEFT)
	await create_timer(Explorer.INVULNERABLE_TIME + 0.1).timeout
	# O esqueleto golpeia o explorador; o dash deixa intocável.
	var hit_health := run.explorer.health
	run.explorer.take_hit(1, Vector3.LEFT)
	_check(run.explorer.health == hit_health - 1, "o explorador perde vida com um golpe")
	run.explorer.take_hit(1, Vector3.LEFT)
	_check(run.explorer.health == hit_health - 1, "logo depois de um golpe ele fica intocável")

	# O baú dá cogumelos e o pergaminho do ensopado.
	run.open_chest()
	var has_scroll := false
	for item in run.loot:
		has_scroll = has_scroll or item.is_recipe()
	_check(has_scroll, "o baú tem o pergaminho do ensopado")

	# Voltar pela escada leva a mochila para a despensa.
	var mushrooms_carried := int(run.backpack.get("cogumelo_das_cavernas", 0))
	var pantry_before := GameState.stock("cogumelo_das_cavernas")
	var trips := GameState.dungeon_trips
	run.finish("stairs")
	_check(run.finished and GameState.dungeon_trips == trips + 1, "a expedição acaba e conta como uma ida")
	_check(GameState.stock("cogumelo_das_cavernas") == pantry_before + mushrooms_carried, "a escada leva a mochila inteira")
	_check(not GameState.expedition_note.is_empty(), "a taverna recebe o aviso do que voltou")
	run.queue_free()
	await process_frame

	# A tocha de reserva: um esqueleto a carrega; acesa, renova a luz e deixa
	# a descida mais difícil.
	GameState.new_game()
	run = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 7
	run.return_scene = ""
	root.add_child(run)
	await physics_frame
	var carrier := run.torch_carrier
	_check(carrier != null and run.enemies.has(carrier), "um esqueleto do andar carrega a tocha")
	var other: SkeletonEnemy = null
	for candidate in run.enemies:
		if candidate != carrier:
			other = candidate
	if carrier != null:
		carrier.take_hit(999, Vector3.LEFT)
	var torch_pickup: LootPickup = null
	for item in run.loot:
		if item.is_torch():
			torch_pickup = item
	_check(torch_pickup != null and run.torch_carrier == null, "a tocha cai do esqueleto que a carregava")
	if torch_pickup != null:
		run.collect(torch_pickup)
	_check(run.spare_torch and not run.backpack.has(LootPickup.TORCH_ITEM), "a tocha fica de reserva, fora da mochila")
	run.torch_left = 10.0
	_check(run.light_spare_torch(), "a tecla acende a tocha de reserva")
	var base := float(DungeonLevels.get_level(1)["difficulty"])
	_check(is_equal_approx(run.difficulty, base + 0.5) and is_equal_approx(run.torch_left, run.torch_time), "a luz volta ao máximo e a dificuldade sobe 0,5")
	if other != null:
		_check(other.max_health == ceili(other.base_health * (base + 0.5)), "os esqueletos de pé ganham vida")
		_check(other.damage == maxi(floori(other.base_damage * (base + 0.5)), 1), "e batem mais forte")
	_check(not run.light_spare_torch(), "só uma tocha por descida")
	run.queue_free()
	await process_frame

	# A tocha apaga: volta com tudo.
	GameState.new_game()
	run = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 7
	run.return_scene = ""
	root.add_child(run)
	await physics_frame
	_check(is_equal_approx(run.difficulty, 2.0), "a próxima descida volta à dificuldade do nível (2 na Cripta)")
	run.backpack = {"cogumelo_das_cavernas": 3}
	run.torch_left = 0.01
	for i in range(3):
		await physics_frame
	_check(run.end_reason == "torch", "a expedição acaba quando a tocha apaga")
	_check(GameState.stock("cogumelo_das_cavernas") == 3, "com a tocha apagada, volta a mochila inteira")
	run.queue_free()
	await process_frame

	# A vida acaba: desmaia e perde metade.
	GameState.new_game()
	run = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 7
	run.return_scene = ""
	root.add_child(run)
	await physics_frame
	run.backpack = {"cogumelo_das_cavernas": 4}
	for i in range(Explorer.MAX_HEALTH):
		run.explorer.take_hit(1, Vector3.LEFT)
		await create_timer(Explorer.INVULNERABLE_TIME + 0.05).timeout
	_check(run.explorer.dead, "sem vida, o explorador cai")
	await create_timer(1.8).timeout
	_check(run.end_reason == "fainted", "cair conta como desmaio")
	_check(GameState.stock("cogumelo_das_cavernas") == 2, "ao desmaiar, volta metade da mochila")
	GameState.expedition_note = ""
	run.queue_free()
	await process_frame


func _test_tavern_cave() -> void:
	GameState.new_game()
	var scene: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await physics_frame
	var cave := DungeonTavern.cave_center(scene.ENTRANCE_Z)
	_check(absf(scene.DUNGEON_CAVE_SPOT.z - cave.z) < 0.01 and scene.DUNGEON_CAVE_SPOT.x > cave.x, "o garçom desce na frente da boca de caverna")
	_check(scene.tavern_scene.find_child("DungeonCave", false, false) != null, "a boca de caverna fica no salão de fora")
	await create_timer(BuildSite.DOOR_SWING_TIME + 0.2).timeout
	_check(scene.site._door_leaf() != null and scene.site.is_door_open(), "a porta fica aberta no começo do dia")
	if scene.site._door_leaf() != null:
		var leaf_mesh := scene.site._door_leaf().get_child(0) as MeshInstance3D
		var leaf_center: Vector3 = leaf_mesh.global_transform * leaf_mesh.get_aabb().get_center()
		_check(leaf_center.x < -0.5, "a folha abre para fora da taverna (x = %.2f)" % leaf_center.x)
	# O garçom sai pela porta e anda lá fora até a caverna.
	scene.player.global_position = Vector3(-6.0, 0.0, scene.ENTRANCE_Z)
	scene._keep_player_in_room(scene.player.global_position)
	_check(scene.player.global_position.x < -5.0, "o garçom anda no salão de fora")
	scene.player.global_position = Vector3(-30.0, 0.0, scene.ENTRANCE_Z)
	scene._keep_player_in_room(scene.player.global_position)
	_check(scene.player.global_position.x > -DungeonTavern.HALL_MARGIN, "e para antes da parede da caverna")
	scene.player.global_position = scene.DUNGEON_CAVE_SPOT + Vector3(0.5, 0.0, 0.0)
	_check(scene._get_available_action().get("kind") == "dungeon", "perto da caverna, E desce à masmorra")
	GameState.bring_home({}, false)
	_check(scene._get_available_action().get("kind") == "dungeon", "depois de voltar, dá para descer de novo no mesmo dia")
	scene.queue_free()
	await process_frame


## O rogue: todos agacham atrás de uma pedra grande, só notam o explorador
## de perto, e o golpe pelas costas tira mais. As pedras grandes têm colisão.
## A esquiva: quem tem chance pula para o lado (ou para trás) quando o
## golpe começa, o golpe passa sem pegar, e por um tempo não esquiva de novo.
## Atacando ou zonzo de um golpe, não esquiva; o minion nunca esquiva.
func _test_dodge() -> void:
	_check(EnemyStats.dodge_chance("rogue") == 0.35 and EnemyStats.dodge_chance("spider") == 0.25, "rogue e aranha têm chance de esquivar")
	for kind in ["minion", "warrior", "spider_mother"]:
		_check(EnemyStats.dodge_chance(kind) == 0.0, "o %s não esquiva" % kind)
	GameState.new_game()
	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 42
	run.return_scene = ""
	root.add_child(run)
	for i in range(3):
		await physics_frame
	var explorer := run.explorer
	var minion := run.spawn_enemy("minion", explorer.global_position + explorer.facing() * 1.3)
	await physics_frame
	minion._alert()
	_check(not minion.try_dodge(explorer.global_position), "o minion não esquiva")
	minion.take_hit(999, Vector3.LEFT)

	var spider := run.spawn_enemy("spider", explorer.global_position + explorer.facing() * 1.3)
	spider.dodge_chance = 1.0
	await physics_frame
	spider.state = SkeletonEnemy.State.IDLE
	_check(not spider.try_dodge(explorer.global_position), "parado, sem ver o explorador, não esquiva")
	spider._alert()
	spider._start_attack()
	_check(not spider.try_dodge(explorer.global_position), "no meio do próprio golpe, não esquiva")
	spider.state = SkeletonEnemy.State.CHASE
	spider._hit_pending = false
	_check(explorer.in_swing(spider), "a aranha está no arco da espada")
	var start := spider.global_position
	var health := spider.health
	_check(spider.try_dodge(explorer.global_position), "correndo atrás do explorador, esquiva")
	_check(spider.is_dodging(), "e fica esquivando")
	_check(explorer.swing_hits() == 0 and spider.health == health, "o golpe passa pela esquiva sem tirar vida")
	for i in range(int(SkeletonEnemy.DODGE_TIME * 60.0) + 4):
		await physics_frame
	_check(spider.global_position.distance_to(start) > 1.0, "a esquiva tira a aranha do lugar")
	_check(not spider.is_dodging(), "a esquiva acaba")
	spider.state = SkeletonEnemy.State.CHASE
	_check(not spider.try_dodge(explorer.global_position), "logo depois de esquivar, não esquiva de novo")
	spider._dodge_cooldown = 0.0
	spider.take_hit(1, Vector3.LEFT)
	_check(not spider.try_dodge(explorer.global_position), "zonza de um golpe, não esquiva")
	run.queue_free()
	await process_frame


func _test_rogue() -> void:
	DungeonLevels.chosen = 1
	var rogues := 0
	for seed_value in [3, 7, 11, 42, 99]:
		GameState.new_game()
		var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
		run.seed_override = seed_value
		run.return_scene = ""
		root.add_child(run)
		await physics_frame
		for enemy in run.enemies:
			if enemy.kind != "rogue":
				continue
			rogues += 1
			# Nas cavernas não há pedra: ele só espera invisível.
			var in_room := layout_room(run, enemy.global_position) >= 0
			_check(enemy.hidden and (enemy.cover != null or not in_room), "semente %d: todo rogue começa escondido atrás de uma pedra" % seed_value)
			_check(enemy.invisible and not enemy._model.visible, "semente %d: todo rogue começa invisível" % seed_value)
			_check(enemy.notice_radius >= DungeonLayout.ROOM_MIN * DungeonLayout.TILE * 0.5, "semente %d: o raio de ameaça é metade da sala" % seed_value)
			if enemy.cover != null:
				_check(enemy.cover.global_position.distance_to(enemy.global_position) < DungeonFloor.HIDE_GAP + 0.3, "semente %d: a pedra fica junto do rogue" % seed_value)
				_check(enemy.cover.collision_layer & DungeonTavern.WALL_LAYER != 0, "semente %d: a pedra tem colisão e tapa a visão" % seed_value)
			var tile := DungeonLayout.world_to_tile(enemy.global_position)
			_check(run.layout.is_floor(tile), "semente %d: o rogue agacha no chão da sala" % seed_value)
		for node in run.dungeon_floor.find_children("RockCollider*", "StaticBody3D", false, false):
			_check((node as StaticBody3D).collision_layer & 1 != 0, "semente %d: as pedras grandes dos cantos barram o caminho" % seed_value)
		run.queue_free()
		await process_frame
	_check(rogues > 0, "as sementes testadas têm rogues")

	# Escondido, só nota de perto; o backstab tira mais e passa pelo escudo.
	GameState.new_game()
	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 42
	run.return_scene = ""
	root.add_child(run)
	await physics_frame
	for enemy in run.enemies:
		enemy.take_hit(999, Vector3.LEFT)
	var explorer := run.explorer
	var rogue := run.spawn_enemy("rogue", explorer.global_position + explorer.facing() * 5.0)
	rogue.hide_behind(null, explorer.global_position)
	for i in range(4):
		await physics_frame
	_check(rogue.hidden and rogue.state == SkeletonEnemy.State.IDLE, "escondido, o rogue não nota o explorador a 5 m")
	rogue.global_position = explorer.global_position + explorer.facing() * 2.0
	for i in range(3):
		await physics_frame
	_check(not rogue.hidden and rogue.state != SkeletonEnemy.State.IDLE, "a menos de 3 m, ele sai do esconderijo")
	_check(rogue.invisible and rogue.state != SkeletonEnemy.State.ATTACK, "de frente para o explorador, ele continua invisível e não golpeia")
	_check(rogue.strike_damage() == 3, "de frente, o rogue tira 3 na Cripta")
	explorer.rotation.y += PI
	_check(rogue.strike_damage() == 4, "pelas costas, o rogue tira 4 na Cripta")
	# A câmera devolve o giro do explorador: põe o rogue atrás dele.
	await physics_frame
	rogue.global_position = explorer.global_position - explorer.facing() * 1.2
	var revealed := false
	for i in range(30):
		await physics_frame
		if rogue.state == SkeletonEnemy.State.ATTACK:
			revealed = not rogue.invisible and rogue._model.visible
			break
	_check(revealed, "pelas costas ele golpeia e aparece no começo do golpe")
	var struck := run.spawn_enemy("rogue", explorer.global_position + Vector3(8.0, 0.0, 0.0))
	await physics_frame
	struck.take_hit(1, Vector3.LEFT)
	_check(not struck.invisible, "levando um golpe, o rogue aparece")
	var minion := run.spawn_enemy("minion", explorer.global_position - explorer.facing() * 1.2)
	_check(minion.strike_damage() == minion.damage, "o minion tira o mesmo pelas costas")
	run.queue_free()
	await process_frame


## Nível 2, Catacumbas alagadas: liberado pelo pergaminho do ensopado,
## escolhido na boca da caverna, com poças que atrasam, magos que lançam
## gelo e o peixe cego.
func _test_catacombs() -> void:
	GameState.new_game()
	_check(DungeonLevels.unlocked_count() == 1 and not DungeonLevels.is_unlocked(2), "jogo novo só tem a Cripta rasa")
	GameState.known_recipes.append("ensopado_de_cogumelo")
	_check(DungeonLevels.is_unlocked(2), "o pergaminho do ensopado libera as Catacumbas")
	var tavern: Node = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(tavern)
	await process_frame
	tavern._enter_dungeon()
	_check(tavern.level_panel.is_open(), "com dois níveis, a caverna abre a escolha")
	var button := tavern.level_panel.find_child("Descer_2", true, false) as Button
	_check(button != null and not button.disabled, "as Catacumbas podem ser escolhidas")
	tavern.level_panel.close()
	tavern.queue_free()
	await process_frame

	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 11
	run.level_override = 2
	run.return_scene = ""
	root.add_child(run)
	for i in range(3):
		await physics_frame
	_check(is_equal_approx(run.difficulty, 2.5), "as Catacumbas começam na dificuldade 2,5")
	var only_mages := not run.enemies.is_empty()
	for enemy in run.enemies:
		only_mages = only_mages and enemy.kind == "mage"
	_check(only_mages, "as Catacumbas só têm magos esqueletos")
	_check(run.enemies[0].max_health == 5 and run.enemies[0].damage == 2, "a dificuldade dobrada deixa o mago com 5 de vida e 2 de dano")
	var pool_mesh := run.dungeon_floor.find_child("Water", false, false).get_child(0) as MeshInstance3D
	_check(pool_mesh.position.y > 0.025, "a água fica por cima do ladrilho do chão")
	_check(not run.dungeon_floor.water.is_empty(), "o chão das Catacumbas tem poças")
	# Na poça o explorador fica 0,2 mais lento.
	var pool: Vector3 = run.dungeon_floor.water[0]["center"]
	_check(run.dungeon_floor.in_water(pool), "o meio da poça conta como água")
	run.explorer.global_position = pool + Vector3(0.0, 0.1, 0.0)
	await physics_frame
	await physics_frame
	_check(is_equal_approx(run.explorer.slow, DungeonRun.WATER_SLOW), "a poça deixa o explorador mais lento")
	run.explorer.global_position = run.dungeon_floor.arrival_spot
	await physics_frame
	await physics_frame
	_check(is_zero_approx(run.explorer.slow), "fora da poça, velocidade normal")
	# A bola de gelo voa até o explorador e tira vida.
	var mage := run.spawn_enemy("mage", run.explorer.global_position + Vector3(0.0, 0.0, 6.0))
	var health := run.explorer.health
	run._on_enemy_cast(mage, run.explorer.global_position + Vector3(1.2, 0.0, 0.0), Vector3.LEFT)
	await create_timer(0.6).timeout
	_check(run.explorer.health < health, "a bola de gelo tira vida do explorador")
	# O baú tem peixe cego e o pergaminho do peixe na brasa.
	run.open_chest()
	var has_fish := false
	var has_scroll := false
	for item in run.loot:
		has_fish = has_fish or item.item == DungeonRun.FISH
		has_scroll = has_scroll or (item.is_recipe() and item.recipe_id() == DungeonRun.GRILLED_FISH)
	_check(has_fish and has_scroll, "o baú das Catacumbas tem peixe cego e o pergaminho do peixe na brasa")
	_check(Catalog.recipe(DungeonRun.GRILLED_FISH) != null and Catalog.ingredient(DungeonRun.MOSS) != null, "a receita e os ingredientes novos estão no catálogo")
	run.queue_free()
	await process_frame
	DungeonLevels.chosen = 1


## Nível 3, Covil dos saqueadores: liberado pelo pergaminho do peixe na
## brasa, dificuldade 3 (50% acima da Cripta), rangers com os números do
## rogue, bárbaros, e o baú guardado por dois rangers e um bárbaro.
func _test_bandits() -> void:
	GameState.new_game()
	GameState.known_recipes.append("ensopado_de_cogumelo")
	_check(not DungeonLevels.is_unlocked(3), "o Covil começa fechado")
	GameState.known_recipes.append("peixe_cego_na_brasa")
	_check(DungeonLevels.is_unlocked(3) and not DungeonLevels.is_unlocked(4), "o pergaminho do peixe na brasa libera o Covil, e só ele")
	var den := float(DungeonLevels.get_level(3)["difficulty"])
	_check(is_equal_approx(den, float(DungeonLevels.get_level(1)["difficulty"]) * 1.5), "o Covil é 50% mais difícil que a Cripta")
	_check(EnemyStats.health_at("ranger", den) == 6 and EnemyStats.damage_at("ranger", den) == 4, "no Covil, o ranger tem 6 de vida e 4 de dano")
	_check(EnemyStats.health_at("barbarian", den) == 15 and EnemyStats.damage_at("barbarian", den) == 6, "no Covil, o bárbaro tem 15 de vida e 6 de dano")

	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 11
	run.level_override = 3
	run.return_scene = ""
	root.add_child(run)
	for i in range(3):
		await physics_frame
	_check(is_equal_approx(run.difficulty, 3.0), "o Covil começa na dificuldade 3")
	_check(run.dungeon_floor.find_child("ExitHole", false, false) != null, "a escada sobe por um buraco escuro no teto")
	var overhead := run.layout.room_center(run.layout.entrance) + Vector3(1.0, 0.0, 1.0)
	_check(absf(run.dungeon_floor.rock_mass.ceiling_at(overhead) - RockMass.ROOM_CEILING) < 0.3, "o teto da sala é a rocha, na altura das paredes")
	var kinds := {}
	var guards: Array[String] = []
	for enemy in run.enemies:
		kinds[enemy.kind] = true
		if enemy.global_position.distance_to(run.dungeon_floor.chest_spot) < 3.0 and enemy.kind != "ranger":
			guards.append(enemy.kind)
	_check(not kinds.has("rogue") and not kinds.has("warrior") and not kinds.has("mage") and not kinds.has("minion"), "no Covil não há esqueletos, só rangers e bárbaros")
	_check(kinds.has("ranger"), "o Covil tem rangers")
	_check(guards.count("barbarian") == 2, "dois bárbaros guardam o baú")
	var treasure_rangers := 0
	for enemy in run.enemies:
		if enemy.kind == "ranger" and layout_room(run, enemy.global_position) == run.layout.treasure:
			treasure_rangers += 1
	_check(treasure_rangers >= 3, "três rangers ficam na sala do baú")
	var ranger := run.spawn_enemy("ranger", run.explorer.global_position + Vector3(0.0, 0.0, 6.0))
	_check(ranger.ranged and ranger.arrow and not ranger.invisible and ranger.max_health == 6 and ranger.damage == 4, "o ranger é um arqueiro visível, com 6 de vida e 4 de dano")
	_check(ranger.find_child("Bow", true, false) != null and ranger.find_child("Sword", true, false) == null, "o ranger leva arco, não espada")
	# A flecha voa rápido até o explorador e tira vida.
	var health := run.explorer.health
	run._on_enemy_cast(ranger, run.explorer.global_position + Vector3(3.0, 0.0, 0.0), Vector3.LEFT)
	var shot := run.find_child("Arrow", false, false) as IceBolt
	_check(shot != null and shot.speed > IceBolt.SPEED * 2.0, "a flecha é bem mais rápida que a bola de gelo")
	await create_timer(0.4).timeout
	_check(run.explorer.health < health, "a flecha tira vida do explorador")
	run.open_chest()
	var has_meat := false
	var has_scroll := false
	for item in run.loot:
		has_meat = has_meat or item.item == DungeonRun.GAME_MEAT
		has_scroll = has_scroll or (item.is_recipe() and item.recipe_id() == DungeonRun.GAME_ROAST)
	_check(has_meat and has_scroll, "o baú do Covil tem carne de caça e o pergaminho do assado")
	run.queue_free()
	await process_frame


## Nível 4, Ninho das aranhas: liberado pelo pergaminho do assado, só
## aranhas, a aranha-mãe no baú e teias que atrasam.
func _test_nest() -> void:
	GameState.new_game()
	GameState.known_recipes.append_array(["ensopado_de_cogumelo", "peixe_cego_na_brasa", "assado_de_caca"])
	_check(DungeonLevels.is_unlocked(4), "o pergaminho do assado libera o Ninho")
	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 11
	run.level_override = 4
	run.return_scene = ""
	root.add_child(run)
	for i in range(3):
		await physics_frame
	_check(is_equal_approx(run.difficulty, 3.5), "o Ninho começa na dificuldade 3,5")
	var only_spiders := not run.enemies.is_empty()
	var mothers := 0
	for enemy in run.enemies:
		only_spiders = only_spiders and (enemy.kind == "spider" or enemy.kind == "spider_mother")
		if enemy.kind == "spider_mother":
			mothers += 1
	_check(only_spiders and mothers == 2, "o Ninho só tem aranhas, e duas aranhas-mãe guardam o baú")
	var spider := run.spawn_enemy("spider", run.explorer.global_position + Vector3(0.0, 0.0, 8.0))
	_check(spider.max_health == 11 and spider.damage == 5, "no Ninho, a aranha tem 11 de vida e 5 de dano")
	_check(spider.speed > EnemyStats.of("minion")["speed"], "a aranha corre mais que o minion")
	var mother := run.spawn_enemy("spider_mother", run.explorer.global_position + Vector3(4.0, 0.0, 8.0))
	_check(mother.max_health == 32 and mother.damage == 10, "a aranha-mãe tem 32 de vida e 10 de dano")
	await physics_frame
	_check(spider.find_child("Eyes", true, false) != null, "a aranha tem olhos que brilham")
	var player := spider.find_children("*", "AnimationPlayer", true, false)
	_check(not player.is_empty() and (player[0] as AnimationPlayer).has_animation("attack"), "a aranha tem a animação de ataque")
	_check(not run.dungeon_floor.webs.is_empty(), "o chão do Ninho tem teias")
	var web: Vector3 = run.dungeon_floor.webs[0]["center"]
	_check(run.dungeon_floor.in_web(web), "o meio da teia conta como teia")
	run.explorer.global_position = web + Vector3(0.0, 0.1, 0.0)
	await physics_frame
	await physics_frame
	_check(is_equal_approx(run.explorer.slow, DungeonRun.WEB_SLOW), "a teia deixa o explorador mais lento")
	run.open_chest()
	var has_egg := false
	var has_scroll := false
	for item in run.loot:
		has_egg = has_egg or item.item == DungeonRun.SPIDER_EGG
		has_scroll = has_scroll or (item.is_recipe() and item.recipe_id() == DungeonRun.NEST_OMELETTE)
	_check(has_egg and has_scroll, "o baú do Ninho tem ovo de aranha e o pergaminho da omelete")
	_check(Catalog.recipe(DungeonRun.NEST_OMELETTE) != null and Catalog.ingredient(DungeonRun.SPIDER_EGG) != null, "a receita e o ovo estão no catálogo")
	run.queue_free()
	await process_frame
	DungeonLevels.chosen = 1


## Nível 5, Biblioteca afundada: liberado pela omelete, cultistas e o
## invocador (com o limite por sala), estantes que seguram tiros e o baú com
## os dois pergaminhos.
func _test_library() -> void:
	GameState.new_game()
	_check(not DungeonLevels.is_unlocked(5), "a Biblioteca começa fechada")
	GameState.known_recipes.append("omelete_do_ninho")
	_check(DungeonLevels.is_unlocked(5), "o pergaminho da omelete libera a Biblioteca")
	for expected: Array in [["cultist", 12, 6], ["cult_mage", 8, 4], ["summoner", 16, 4], ["summoned", 4, 3]]:
		_check(EnemyStats.health_at(expected[0], 4.0) == expected[1] and EnemyStats.damage_at(expected[0], 4.0) == expected[2], "%s: %d de vida e %d de dano" % expected)
	for seed_value in [11, 12, 13]:
		var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
		run.seed_override = seed_value
		run.level_override = 5
		run.return_scene = ""
		root.add_child(run)
		await physics_frame
		var rooms := {}
		var guards: Array[String] = []
		for enemy in run.enemies:
			var room := layout_room(run, enemy.position)
			_check(["cultist", "cult_mage", "summoner"].has(enemy.kind), "a Biblioteca só tem cultistas e invocadores")
			_check(not run.dungeon_floor.on_shelf(enemy.position, 0.3), "ninguém nasce dentro de uma estante")
			if enemy.kind == "summoner" and room >= 0:
				rooms[room] = int(rooms.get(room, 0)) + 1
				_check(rooms[room] == 1, "no máximo um invocador por sala")
			if room == run.layout.treasure:
				guards.append(enemy.kind)
		_check(guards.count("cultist") == 2 and guards.count("cult_mage") == 2 and guards.count("summoner") == 1, "o baú tem 2 cultistas, 2 magos e 1 invocador")
		_check(not run.dungeon_floor.shelves.is_empty() and not run.dungeon_floor.water.is_empty(), "há estantes caídas e poças")
		if seed_value == 11:
			await _test_summoning(run)
		run.queue_free()
		await process_frame


## Nível 6, Salão do Rei Esqueleto: liberado pelo chá, a guarda nas salas, o
## rei alto no trono, as duas fases, o golpe em área, a tocha parada na luta e
## o baú trancado até ele cair.
func _test_throne() -> void:
	GameState.new_game()
	GameState.known_recipes.append("torta_de_ervas")
	_check(not DungeonLevels.is_unlocked(6), "a torta não libera o Salão do Rei")
	GameState.known_recipes.append("cha_de_ervas")
	_check(DungeonLevels.is_unlocked(6), "o pergaminho do chá libera o Salão do Rei")
	for expected: Array in [["royal_guard", 20, 7], ["royal_mage", 15, 5], ["skeleton_king", 100, 8]]:
		_check(EnemyStats.health_at(expected[0], 5.0) == expected[1] and EnemyStats.damage_at(expected[0], 5.0) == expected[2], "%s: %d de vida e %d de dano" % expected)
	for seed_value in [11, 12, 13]:
		var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
		run.seed_override = seed_value
		run.level_override = 6
		run.return_scene = ""
		root.add_child(run)
		await physics_frame
		for enemy in run.enemies:
			if layout_room(run, enemy.position) == run.layout.treasure:
				_check(enemy == run.king, "na sala do trono só há o rei")
			else:
				_check(["royal_guard", "royal_mage"].has(enemy.kind), "nas outras salas, a guarda do rei")
		_check(run.king != null and run.king.slam_damage == 10, "o rei está no trono, e o golpe em área tira 10")
		_check(run.torch_carrier != run.king, "a tocha de reserva não fica com o rei")
		_check(layout_room(run, run.dungeon_floor.chest_spot) == run.layout.treasure, "o baú fica dentro da sala do trono")
		var hall := run.layout.room_center(run.layout.treasure) + Vector3(1.0, 0.0, 1.0)
		_check(run.dungeon_floor.rock_mass.ceiling_at(hall) > DungeonFloor.THRONE_CEILING - 0.3, "a sala do trono tem teto alto")
		if seed_value == 11:
			await _test_king(run)
		run.queue_free()
		await process_frame


func _test_king(run: DungeonRun) -> void:
	var king := run.king
	var explorer := run.explorer
	var forward := run.dungeon_floor.throne_forward
	var center := run.layout.room_center(run.layout.treasure)
	var top := 0.0
	for node in king.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.visible and mesh.skin == null and not mesh.get_parent().name.begins_with("Sword"):
			top = maxf(top, (mesh.global_transform * mesh.get_aabb()).end.y)
	for enemy in run.enemies.duplicate():
		if enemy != king:
			run.enemies.erase(enemy)
			enemy.free()
	run.torch_carrier = null
	await create_timer(0.3).timeout
	_check(king.act == SkeletonKing.Act.SEATED and not run.in_king_fight(), "sem ninguém na sala, o rei fica sentado")
	run.open_chest()
	_check(not run.chest_opened, "com o rei vivo, o baú não abre")
	# Entra na sala: ele se levanta, a barra aparece e a tocha para.
	explorer.global_position = center + forward * 4.0 + Vector3(0.0, 0.05, 0.0)
	await create_timer(0.2).timeout
	_check(king.awake() and run.in_king_fight(), "com o explorador na sala, o rei se levanta")
	_check((run.hud.find_child("BossBar", true, false) as Control).visible, "a barra de vida do rei aparece")
	var torch := run.torch_left
	await create_timer(SkeletonKing.RISE_LENGTH + 0.1).timeout
	_check(is_equal_approx(run.torch_left, torch), "a tocha não gasta durante a luta")
	_check(king.act != SkeletonKing.Act.RISING and not run.dungeon_floor.on_shelf(king.position, 0.3), "ele fica de pé fora do trono")
	king.set_physics_process(false)
	king.position = center
	king._play("idle")
	await create_timer(0.3).timeout
	for node in king.find_child("Crown", true, false).get_children():
		top = maxf(top, ((node as MeshInstance3D).global_transform * (node as MeshInstance3D).get_aabb()).end.y)
	print("  altura do rei com a coroa: %.2f m" % top)
	_check(top > 2.6 and top < 3.1, "o rei tem uns 2,8 m")
	king.set_physics_process(true)
	# Um golpe não o empurra nem interrompe.
	king.act = SkeletonKing.Act.WALK
	explorer.global_position = king.position + forward * 2.0 + Vector3(0.0, 0.05, 0.0)
	explorer.set_physics_process(false)
	king.rotation.y = atan2(forward.x, forward.z)
	king._slam_wait = 99.0
	king._cooldown = 0.0
	await physics_frame
	await physics_frame
	_check(king.act == SkeletonKing.Act.SWING, "de perto, ele golpeia com a espada")
	king.take_hit(3, -forward)
	_check(king.health == king.max_health - 3 and king.act == SkeletonKing.Act.SWING, "o golpe tira vida sem interromper")
	explorer.health = 100.0
	explorer._invulnerable = 0.0
	await create_timer(SkeletonKing.SWING_WINDUP + 0.15).timeout
	_check(is_equal_approx(explorer.health, 92.0), "a espada do rei tira 8")
	# O golpe em área: dentro do círculo pega, fora não.
	for inside: bool in [true, false]:
		king.act = SkeletonKing.Act.WALK
		king._cooldown = 99.0
		king._slam_wait = 0.0
		# Atrás dele: o círculo pega em volta toda.
		explorer.global_position = king.position - king._forward() * 1.8 + Vector3(0.0, 0.05, 0.0)
		explorer._invulnerable = 0.0
		explorer.health = 100.0
		await physics_frame
		await physics_frame
		_check(king.act == SkeletonKing.Act.SLAM and run.find_child("SlamWarning", true, false) != null, "um círculo avisa o golpe em área")
		if not inside:
			explorer.global_position = king.position + king._forward() * (SkeletonKing.SLAM_RADIUS + 0.4) + Vector3(0.0, 0.05, 0.0)
		await create_timer(SkeletonKing.SLAM_WINDUP - 0.2).timeout
		_check(is_equal_approx(explorer.health, 100.0), "durante o aviso, ninguém leva dano")
		await create_timer(0.35).timeout
		_check(is_equal_approx(explorer.health, 90.0 if inside else 100.0), "o golpe em área %s" % ("tira 10" if inside else "não pega fora do círculo"))
	# Metade da vida: a segunda fase.
	king.take_hit(king.health - king.max_health / 2 - 1, forward)
	_check(king.phase == 1, "acima da metade, primeira fase")
	king.take_hit(1, forward)
	_check(king.phase == 2 and king.act == SkeletonKing.Act.ROAR, "com metade da vida, grita e passa à segunda fase")
	king._start_slam()
	_check(is_equal_approx(king._slam_wait, SkeletonKing.SLAM_EVERY[1]) and SkeletonKing.SLAM_EVERY[1] < SkeletonKing.SLAM_EVERY[0], "na segunda fase, o golpe em área vem mais vezes")
	# O explorador atrás do trono: o rei o contorna e chega.
	king.act = SkeletonKing.Act.WALK
	king._slam_wait = 99.0
	king._cooldown = 99.0
	king.position = run.dungeon_floor.throne_spot + forward * 1.4
	explorer.global_position = run.dungeon_floor.throne_spot - forward * 1.3 + Vector3(forward.z, 0.0, -forward.x) * 0.9 + Vector3(0.0, 0.05, 0.0)
	var waited := 0.0
	while Vector2(king.position.x - explorer.position.x, king.position.z - explorer.position.z).length() > SkeletonKing.SWING_REACH and waited < 6.0:
		await create_timer(0.1).timeout
		waited += 0.1
	_check(waited < 6.0, "o rei contorna o trono")
	# Fora da sala ele não persegue, e a tocha volta a gastar.
	explorer.global_position = run.dungeon_floor.arrival_spot
	torch = run.torch_left
	await create_timer(1.0).timeout
	_check(king.arena.has_point(Vector2(king.position.x, king.position.z)) and run.torch_left < torch, "o rei não sai da sala, e a tocha volta a gastar")
	king.take_hit(999, forward)
	var relics := 0
	for pickup in run.loot:
		if pickup.is_armor():
			relics += 1
			_check(Catalog.armor(pickup.armor_id()).set_id == "reliquias_do_rei", "o rei deixa uma das Relíquias")
	_check(relics == 1 and not run.king_alive(), "uma Relíquia por vitória")
	run.open_chest()
	var items: Array[String] = []
	for pickup in run.loot:
		items.append(pickup.item)
	_check(run.chest_opened and items.count(DungeonRun.TRUFFLE) >= 4 and items.has("receita:" + DungeonRun.KING_BANQUET), "com o rei caído, o baú dá as trufas e o pergaminho do banquete")
	var banquet := Catalog.recipe(DungeonRun.KING_BANQUET)
	_check(banquet != null and banquet.icon != null and Catalog.ingredient(DungeonRun.TRUFFLE) != null, "o banquete e a trufa estão no catálogo")
	for recipe in Catalog.recipes():
		_check(recipe == banquet or recipe.price < banquet.price, "o banquete é o prato mais caro")
	await process_frame
	explorer.set_physics_process(true)


func _test_summoning(run: DungeonRun) -> void:
	for enemy in run.enemies.duplicate():
		run.enemies.erase(enemy)
		enemy.free()
	run.torch_carrier = null
	run.explorer.invincible = true
	var center := run.layout.room_center(run.layout.entrance)
	run.explorer.global_position = center + Vector3(0.0, 0.1, 2.5)
	var summoner := run.spawn_enemy("summoner", center + Vector3(0.0, 0.0, -2.5))
	# Ele vê o explorador e faz o gesto até surgir um esqueleto.
	var waited := 0.0
	while run.enemies.size() < 2 and waited < 8.0:
		await create_timer(0.1).timeout
		waited += 0.1
	_check(run.enemies.size() == 2 and run.enemies[1].state == SkeletonEnemy.State.RISE, "o invocador faz um esqueleto surgir do chão")
	await create_timer(SkeletonEnemy.RISE_TIME + 0.2).timeout
	_check(run.enemies[1].state != SkeletonEnemy.State.RISE, "o esqueleto acaba de sair e persegue")
	summoner.set_physics_process(false)
	for i in range(5):
		run._on_summoned(summoner)
	_check(run.enemies.size() == 1 + EnemyStats.SUMMON_MAX_ALIVE, "no máximo três invocados vivos na sala")
	var loot := run.loot.size()
	for i in range(10):
		if run.enemies.size() > 1:
			run.enemies[1].take_hit(99, Vector3.FORWARD)
		run._on_summoned(summoner)
	_check(run.summon_totals.values() == [EnemyStats.SUMMON_MAX_TOTAL], "no máximo seis invocados por sala")
	_check(run.loot.size() == loot, "os invocados não deixam saque")
	run.summon_totals.clear()
	run._on_summoned(summoner)
	summoner.take_hit(99, Vector3.FORWARD)
	_check(run.enemies.is_empty(), "os invocados somem com o invocador")
	# A estante caída segura o tiro.
	var shelf: Dictionary = run.dungeon_floor.shelves[0]
	var across := Vector3.BACK.rotated(Vector3.UP, float(shelf["yaw"]))
	var mage := run.spawn_enemy("cult_mage", shelf["center"] + across * 1.5)
	mage.set_physics_process(false)
	run._on_enemy_cast(mage, shelf["center"] + across * 0.8, -across)
	var bolt := run.get_child(-1) as IceBolt
	_check(bolt != null and bolt.color == DungeonRun.CULT_BOLT, "a magia do cultista é vermelha")
	await create_timer(0.4).timeout
	_check(not is_instance_valid(bolt), "a estante segura o tiro")
	# Do outro lado da estante, o cultista a contorna.
	# Numa estante com espaço dos dois lados.
	for other: Dictionary in run.dungeon_floor.shelves:
		var normal := Vector3.BACK.rotated(Vector3.UP, float(other["yaw"]))
		var roomy := true
		for side in [-1.6, 0.0, 1.6]:
			for along in [-2.2, 0.0, 2.2]:
				var probe := PhysicsPointQueryParameters3D.new()
				probe.position = other["center"] + normal * side + normal.cross(Vector3.UP) * along + Vector3(0.0, 0.6, 0.0)
				if side == 0.0 and along == 0.0:
					continue
				roomy = roomy and not run.dungeon_floor.rock_mass.is_solid(probe.position) and run.get_world_3d().direct_space_state.intersect_point(probe).is_empty()
		if roomy:
			shelf = other
			across = normal
			break
	var cultist := run.spawn_enemy("cultist", shelf["center"] + across * 0.9)
	run.explorer.global_position = shelf["center"] - across * 1.6 + Vector3(0.0, 0.1, 0.0)
	cultist._alert()
	waited = 0.0
	while cultist.global_position.distance_to(run.explorer.global_position) > 1.6 and waited < 5.0:
		await create_timer(0.1).timeout
		waited += 0.1
	_check(waited < 5.0, "o cultista contorna a estante")
	run.open_chest()
	var items: Array[String] = []
	for pickup in run.loot:
		items.append(pickup.item)
	_check(items.count(DungeonRun.HERBS) >= 4 and items.has("receita:" + DungeonRun.HERB_PIE) and items.has("receita:" + DungeonRun.HERB_TEA), "o baú tem as ervas e os dois pergaminhos")


## A sala (índice em layout.rooms) onde fica um ponto, ou -1.
func layout_room(run: DungeonRun, point: Vector3) -> int:
	var tile := DungeonLayout.world_to_tile(point)
	for index in range(run.layout.rooms.size()):
		var rect: Rect2i = run.layout.rooms[index]["rect"]
		if rect.has_point(tile):
			return index
	return -1


## A rocha maciça: todo ladrilho do bloco que não é sala nem bolsão é rocha;
## cada nível tem os minérios da sua era; os bolsões só se alcançam cavando; e cavando
## tudo, o andar inteiro abre.
func _test_layout_rock() -> void:
	var ores := {}
	for level in range(1, 7):
		ores[level] = {}
	for seed_value in range(1, 61):
		var level := seed_value % 6 + 1
		var layout := DungeonLayout.generate(seed_value, level)
		var span := DungeonLayout.GRID * DungeonLayout.CELL
		var solid := true
		for x in range(span.x):
			for y in range(span.y):
				var tile := Vector2i(x, y)
				solid = solid and (layout.is_open(tile) != layout.is_rock(tile))
		_check(solid, "semente %d: fora das salas e bolsões, tudo é rocha" % seed_value)
		_check(not layout.is_open(Vector2i(-1, 0)) and not layout.is_rock(Vector2i(-1, 0)), "semente %d: fora do bloco não se cava" % seed_value)
		for tile in layout.rock:
			if String(layout.rock[tile]) != "":
				ores[level][layout.rock[tile]] = true
		var open := layout.reachable_tiles()
		var mined := layout.reachable_tiles(true)
		_check(not layout.pockets.is_empty(), "semente %d: há bolsões escondidos" % seed_value)
		for index in range(layout.pockets.size()):
			var center := DungeonLayout.world_to_tile(layout.pocket_center(index))
			_check(not open.has(center) and mined.has(center), "semente %d: o bolsão %d só se alcança cavando" % [seed_value, index])
		var rock_count := layout.rock.size()
		for tile in layout.rock.keys():
			layout.mine(tile)
		_check(layout.reachable_tiles().size() == layout.floor_tiles.size(), "semente %d: cavando tudo, todo o chão se alcança" % seed_value)
		_check(layout.rock.is_empty() and layout.dug.size() == rock_count, "semente %d: o que se cava vira túnel" % seed_value)
	for level in range(1, 7):
		var found: Dictionary = ores[level]
		_check(found.has("carvao") and found.has("cobre"), "o nível %d tem carvão e cobre" % level)
		_check(found.has("estanho") == (level >= 2), "o estanho só aparece a partir das Catacumbas (nível %d)" % level)
		_check(found.has("ferro") == (level >= 3), "o ferro só aparece a partir do Covil (nível %d)" % level)
		_check(found.has("prata") == (level >= 5), "a prata só aparece a partir da Biblioteca (nível %d)" % level)


## As cavernas: da sala de entrada se anda por todas sem cavar, com um salão de
## cada tipo; as salas e a câmara selada ficam fechadas, e a câmara tem um anel
## inteiro de rocha dura.
func _test_caves() -> void:
	for seed_value in range(1, 61):
		var level := seed_value % 6 + 1
		var layout := DungeonLayout.generate(seed_value, level)
		var open := layout.reachable_tiles()
		var kinds := {}
		var all_linked := true
		for cavern in layout.caverns:
			kinds[cavern["kind"]] = true
			all_linked = all_linked and open.has(cavern["center"])
		_check(layout.caverns.size() >= DungeonLayout.MIN_CAVERNS and kinds.size() == DungeonLayout.CAVERN_KINDS.size(), "semente %d: há cavernas de todos os tipos" % seed_value)
		_check(all_linked, "semente %d: da entrada se chega a todas as cavernas sem cavar" % seed_value)
		_check(open.size() > 250, "semente %d: a caverna é grande (%d ladrilhos)" % [seed_value, open.size()])
		_check(layout.reachable_rooms() == 1, "semente %d: as salas de tijolo só se alcançam cavando" % seed_value)
		var center := DungeonLayout.world_to_tile(layout.vault_center())
		_check(not open.has(center), "semente %d: a câmara está selada" % seed_value)
		var sealed := true
		var inside: Rect2i = layout.vault["rect"]
		var ring := inside.grow(1)
		for x in range(ring.position.x, ring.end.x):
			for y in range(ring.position.y, ring.end.y):
				if not inside.has_point(Vector2i(x, y)):
					sealed = sealed and layout.vein_at(Vector2i(x, y)) == layout.vault["rock"]
		_check(sealed, "semente %d: a câmara tem um anel de rocha dura" % seed_value)
		_check(layout.signature() == DungeonLayout.generate(seed_value, level).signature(), "semente %d: a mesma semente dá as mesmas cavernas" % seed_value)


## Na cena: dá para andar em pé pelas cavernas, nada nasce dentro da rocha, a
## câmara pede a picareta da era e dá o tesouro, e o cadeado sai da bússola.
func _test_caves_in_scene() -> void:
	for level in [1, 6]:
		GameState.new_game()
		var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
		run.seed_override = 7
		run.level_override = level
		run.return_scene = ""
		root.add_child(run)
		await physics_frame
		await physics_frame
		var rock_mass := run.dungeon_floor.rock_mass
		var stuck := 0
		var highest := 0.0
		for tile: Vector2i in run.layout.cave:
			var spot := DungeonLayout.tile_to_world(tile)
			for height in [0.3, 1.0, 1.7]:
				stuck += 1 if rock_mass.is_solid(spot + Vector3(0.0, height, 0.0)) else 0
			highest = maxf(highest, rock_mass.ceiling_at(spot))
		_check(stuck == 0, "nível %d: o meio de todo ladrilho de caverna é livre (%d presos)" % [level, stuck])
		_check(highest > 3.4, "nível %d: os salões têm teto alto (%.1f m)" % [level, highest])
		var in_caves := 0
		for enemy in run.enemies:
			_check(not rock_mass.is_solid(enemy.global_position + Vector3(0.0, 0.9, 0.0)), "nível %d: %s não nasce dentro da rocha" % [level, enemy.kind])
			in_caves += 1 if run.layout.is_cave(DungeonLayout.world_to_tile(enemy.global_position)) else 0
		_check(in_caves >= run.layout.caverns.size(), "nível %d: há mobs nas cavernas" % level)
		_check(not run.loot.is_empty(), "nível %d: há coisas soltas nas cavernas" % level)

		var seal := Catalog.mineral(run.layout.vault["rock"])
		var ring: Rect2i = (run.layout.vault["rect"] as Rect2i).grow(1)
		var wall := Vector2i(ring.position.x, ring.position.y + 2)
		var point := DungeonLayout.tile_to_world(wall) + Vector3(0.0, 1.0, 0.0)
		var firm := rock_mass.density_at(point)
		rock_mass.dig(point, 9, seal.min_tier - 1)
		_check(is_equal_approx(rock_mass.density_at(point), firm), "nível %d: %s pede uma picareta melhor" % [level, seal.name])
		var pickaxe := Catalog.pickaxe_for(seal.min_tier)
		_check(pickaxe != null and rock_mass.dig(point, 1, pickaxe.mining_tier) == "dug", "nível %d: a %s quebra" % [level, pickaxe.name if pickaxe != null else "?"])
		var locked := run.compass_marks().filter(func(mark: Dictionary) -> bool: return mark["kind"] == "vault").size()
		run.layout.mine(wall)
		run._on_rock_opened(wall)
		var unlocked := run.compass_marks().filter(func(mark: Dictionary) -> bool: return mark["kind"] == "vault").size()
		_check(locked == 1 and unlocked == 0, "nível %d: o cadeado sai da bússola quando a câmara abre" % level)
		for index in range(run.dungeon_floor.caches.size()):
			if bool(run.dungeon_floor.caches[index]["vault"]):
				var before := run.loot.size()
				run.open_cache(index)
				_check(run.loot.size() >= before + 6, "nível %d: o baú da câmara dá o tesouro" % level)
		run.queue_free()
		await process_frame


## As eras: cada picareta quebra o minério da próxima, e tudo se fabrica na
## bancada com o que a era anterior alcança.
func _test_eras() -> void:
	GameState.new_game()
	_check(Era.current() == 0, "o jogo começa na Era da Pedra")
	for entry: Array in [["picareta_de_pedra", 0], ["picareta_de_bronze", 1], ["picareta_de_ferro", 2], ["picareta_de_prata", 3]]:
		var pickaxe := Catalog.tool(entry[0])
		var reach := 0
		for owned in Catalog.tools():
			if GameState.tool_count(owned.id) > 0:
				reach = maxi(reach, owned.mining_tier)
		for mineral_id in pickaxe.recipe:
			_check(Catalog.mineral(mineral_id).min_tier <= reach, "a %s só pede o que já se alcança" % pickaxe.name)
			GameState.minerals[mineral_id] = int(pickaxe.recipe[mineral_id])
		_check(GameState.craft(pickaxe), "fabrica a %s" % pickaxe.name)
		_check(Era.current() == entry[1], "com ela, a era é a %s" % Era.name_of(entry[1]))
	var bench := WorkbenchPanel.new()
	root.add_child(bench)
	bench.open()
	bench.show_era(1)
	await process_frame
	var piece := Catalog.armor("bronze_elmo")
	_check(bench.find_child("Craft_bronze_elmo", true, false) != null and bench.find_child("Craft_prata_elmo", true, false) == null, "a aba do Bronze só tem as coisas do Bronze")
	_check(not bench.craft_armor(piece), "sem minério não sai armadura")
	for mineral_id in piece.recipe:
		GameState.minerals[mineral_id] = int(piece.recipe[mineral_id])
	_check(bench.craft_armor(piece) and GameState.is_equipped(piece.id), "com o minério, o elmo sai e já fica vestido")
	for mineral_id in piece.recipe:
		_check(GameState.mineral_stock(mineral_id) == 0, "o elmo gasta o minério")
	_check(not GameState.missing_armor().has(Catalog.armor("bronze_botas")), "a armadura de bronze não cai na masmorra")
	bench.queue_free()
	await process_frame


## Na cena: o explorador cava o bloco à frente da sala de entrada com a
## espada velha (4 golpes na pedra), a parede de tijolo cai junto, a pedra
## vai para a mochila e, na volta, para os minerais. Com 5 pedras fabrica a
## picareta de pedra, que vai para a barra e cava em 2 golpes; o cobre pede
## picareta; e o carvão vira tochas que se fincam no chão.
func _test_mining() -> void:
	GameState.new_game()
	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 42
	run.return_scene = ""
	root.add_child(run)
	for i in range(3):
		await physics_frame
	for enemy in run.enemies.duplicate():
		enemy.queue_free()
	run.enemies.clear()
	# Sem o que já estava solto nas cavernas.
	for pickup in run.loot:
		pickup.queue_free()
	run.loot.clear()
	var rock_mass := run.dungeon_floor.rock_mass
	_check(rock_mass.get_child_count() > 1, "a rocha em volta das salas tem malha")
	_check(run.explorer.tool != null and run.explorer.tool.id == Catalog.STARTER_TOOL, "a descida começa com a espada velha na mão")
	_check(run.hud.find_child("Slot_9", true, false) != null, "a barra tem 9 espaços")
	# O explorador para na borda direita da sala de entrada, olhando para a rocha.
	var rect: Rect2i = run.layout.rooms[run.layout.entrance]["rect"]
	# Longe da passagem para as cavernas, que também fica nessa parede.
	var stand := Vector2i(rect.end.x - 1, rect.position.y)
	for row in range(rect.position.y, rect.end.y):
		var clear := true
		for x in range(rect.end.x, rect.end.x + 2):
			for y in range(row - 1, row + 2):
				clear = clear and run.layout.is_rock(Vector2i(x, y)) and run.layout.vein_at(Vector2i(x, y)) == ""
		if clear:
			stand.y = row
	var target := stand + Vector2i.RIGHT
	run.explorer.global_position = DungeonLayout.tile_to_world(stand) + Vector3(0.0, 0.05, 0.0)
	run.explorer.rotation.y = PI * 0.5
	run.explorer.camera = null
	await physics_frame
	_check(run.layout.is_rock(target), "atrás da parede da sala há rocha")
	# A bússola: um "?" por sala escondida (o do baú dourado) e a escada.
	var marks := run.compass_marks()
	var rooms_marked := 0
	var treasure_marked := false
	for mark in marks:
		rooms_marked += 1 if mark["kind"] == "room" or mark["kind"] == "treasure" else 0
		treasure_marked = treasure_marked or mark["kind"] == "treasure"
	_check(rooms_marked == DungeonRun.COMPASS_ROOMS + 1 and treasure_marked, "a bússola marca as salas escondidas mais perto e a do baú")
	run.hud.set_compass(run.explorer.rotation.y, [])
	var ahead := run.hud.compass_x(PI * 0.5)
	var to_right := run.hud.compass_x(atan2(5.0, 1.0))
	_check(absf(ahead - DungeonHud.COMPASS_SIZE.x * 0.5) < 1.0 and to_right > ahead, "na bússola, o que está à frente fica no meio e o da direita, à direita")
	_check(is_nan(run.hud.compass_x(-PI * 0.5)), "o que está atrás fica fora da bússola")
	run.mark_room_found(run.layout.treasure)
	var chest_mark := false
	for mark in run.compass_marks():
		chest_mark = chest_mark or mark["kind"] == "chest"
	_check(chest_mark and run.compass_marks().size() == marks.size(), "achada a sala do baú, o ? vira ! até abrir o baú")
	var aim := run.explorer.rock_in_reach()
	_check(not aim.is_empty() and aim["tile"] == target, "a mira encosta na rocha atrás da parede")
	_check(run._nearby() == "rock", "perto da rocha, a dica é cavar")
	# Um golpe abre uma cratera só onde acertou: a rocha 1,6 m ao lado não muda.
	var hit_point: Vector3 = aim["point"]
	var beside := hit_point + Vector3(0.35, 0.0, 1.6)
	var beside_before := rock_mass.density_at(beside)
	var center_before := rock_mass.density_at(hit_point + Vector3(0.3, 0.0, 0.0))
	var covers_before := rock_mass.covers.size()
	_check(run.explorer.swing_hits() == 1, "o golpe acerta a rocha")
	_check(rock_mass.density_at(hit_point + Vector3(0.3, 0.0, 0.0)) < center_before and is_equal_approx(rock_mass.density_at(beside), beside_before), "o golpe tira rocha só em volta de onde acertou")
	_check(run.layout.is_rock(target), "um golpe de espada não abre o ladrilho todo")
	var sword_hits := 1 + _dig_through(run, target, 60)
	_check(rock_mass.covers.size() < covers_before, "a parede de tijolo da frente cai quando a rocha de trás sai")
	print("  golpes de espada para abrir um ladrilho: %d" % sword_hits)
	_check(run.layout.is_open(target) and run.layout.is_tunnel(target), "cavando, o ladrilho vira túnel")
	_check(sword_hits >= 4 and sword_hits <= 30, "a espada abre um ladrilho em 4 a 30 golpes (%d)" % sword_hits)
	var stones := 0
	for pickup in run.loot:
		if is_instance_valid(pickup) and Catalog.mineral(pickup.item) != null:
			stones += pickup.amount
	_check(stones >= 1, "a rocha cavada solta pedra")
	await create_timer(LootPickup.POP_TIME + 0.2).timeout
	for pickup in run.loot.duplicate():
		if is_instance_valid(pickup) and pickup.landed:
			run.collect(pickup)
	var carried := 0
	for item in run.backpack:
		carried += int(run.backpack[item])
	_check(carried == stones, "o que caiu vai para a mochila")

	# Craft: 5 pedras na mochila fazem a picareta de pedra, que entra na barra.
	var pickaxe := Catalog.tool("picareta_de_pedra")
	run.backpack["pedra"] = 3
	GameState.minerals["pedra"] = 1
	_check(GameState.why_not_craft(pickaxe, run.backpack) != "", "com 4 pedras não dá para fazer a picareta")
	run.backpack["pedra"] = 4
	_check(GameState.craft(pickaxe, run.backpack), "com 5 pedras (mochila e casa) sai a picareta")
	_check(not run.backpack.has("pedra") and GameState.mineral_stock("pedra") == 0, "o craft gasta primeiro a mochila e depois o baú de casa")
	_check(not GameState.craft(pickaxe, {"pedra": 99}), "não se faz duas picaretas iguais")
	var slot := GameState.hotbar.find("picareta_de_pedra")
	_check(slot > 0, "a picareta vai para o primeiro espaço vazio da barra")
	run._on_crafted(pickaxe)
	run.select_slot(slot)
	_check(run.explorer.tool == pickaxe and run.explorer.mining_power() == 4, "a picareta de pedra cava 4 vezes mais que a espada")
	var next := target + Vector2i.RIGHT
	if run.layout.is_rock(next) and run.layout.vein_at(next) == "":
		var pick_hits := _dig_through(run, next, 60)
		print("  golpes de picareta de pedra para abrir um ladrilho: %d" % pick_hits)
		_check(run.layout.is_open(next) and pick_hits * 2 <= sword_hits, "a picareta cava mais rápido que a espada (%d)" % pick_hits)

	# Cobre pede picareta.
	var copper := RockMass.NO_TILE
	for tile in run.layout.rock:
		if run.layout.rock[tile] == "cobre":
			copper = tile
			break
	_check(copper != RockMass.NO_TILE, "o andar tem cobre")
	if copper != RockMass.NO_TILE:
		var spot := DungeonLayout.tile_to_world(copper) + Vector3(0.0, 1.2, 0.0)
		var before := rock_mass.density_at(spot)
		_check(rock_mass.dig(spot, 1, 0) == "tier" and is_equal_approx(rock_mass.density_at(spot), before), "a espada não tira cobre")
		var found := {"cobre": 0}
		var on_loot := func(_point: Vector3, mineral: String, amount: int) -> void:
			found[mineral] = int(found.get(mineral, 0)) + amount
		rock_mass.loot.connect(on_loot)
		var tries := 0
		while int(found["cobre"]) == 0 and tries < 25:
			rock_mass.dig(spot + Vector3((tries / 5 - 2) * 0.35, 0.0, (tries % 5 - 2) * 0.35), 2, 1)
			tries += 1
		rock_mass.loot.disconnect(on_loot)
		_check(int(found["cobre"]) > 0, "a picareta tira o cobre e ele dá minério de cobre")
	_check(rock_mass.dig(Vector3(-1.0, 1.2, 5.0), 99, 9) == "bedrock", "fora do andar a rocha não quebra")

	# Tochas: 1 carvão dá 3, e cada uma se finca no chão.
	var torch := Catalog.tool("tocha_de_carvao")
	_check(GameState.craft(torch, {"carvao": 1}) and GameState.tool_count(torch.id) == 3, "um carvão faz 3 tochas")
	run.select_slot(GameState.hotbar.find(torch.id))
	run.explorer.global_position = DungeonLayout.tile_to_world(stand) + Vector3(0.0, 0.05, 0.0)
	var placed := run.place_torch()
	_check(placed != null and placed.find_child("*", true, false) != null and GameState.tool_count(torch.id) == 2, "a tocha fica fincada e sobram 2")
	_check(placed != null and not placed.find_children("*", "OmniLight3D", true, false).is_empty(), "a tocha fincada ilumina")

	var expected := {}
	for mineral in Catalog.minerals():
		expected[mineral.id] = GameState.mineral_stock(mineral.id) + int(run.backpack.get(mineral.id, 0))
	run.finish("stairs")
	var home_ok := true
	for mineral_id in expected:
		home_ok = home_ok and GameState.mineral_stock(mineral_id) == int(expected[mineral_id])
	_check(home_ok, "na volta, os minerais da mochila entram no baú de casa")
	GameState.load_game()
	_check(GameState.tool_count("picareta_de_pedra") == 1 and GameState.hotbar.has("picareta_de_pedra"), "a picareta e a barra ficam no save")
	_check(GameState.stock("pedra") == 0, "pedra não vai para a despensa")
	GameState.expedition_note = ""
	run.queue_free()
	await process_frame


## Cava à frente do explorador, andando para dentro do buraco, até o
## ladrilho virar túnel (ou acabar o limite). Devolve quantos golpes deu.
func _dig_through(run: DungeonRun, tile: Vector2i, limit: int) -> int:
	var hits := 0
	while run.layout.is_rock(tile) and hits < limit:
		var aim := run.explorer.rock_in_reach()
		if aim.is_empty():
			run.explorer.global_position += run.explorer.facing() * 0.4
			continue
		run.explorer.swing_hits()
		hits += 1
	return hits


## Dentro da masmorra: F1 deixa imune e com todas as ferramentas, F2 liga e
## desliga o dano.
func _test_debug_keys() -> void:
	GameState.new_game()
	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 42
	run.return_scene = ""
	root.add_child(run)
	await physics_frame
	var hero := run.explorer
	_press(run, KEY_F2)
	_check(not hero.invincible and not GameState.debug_damage, "o F2 não faz nada sem o F1")
	_press(run, KEY_F1)
	_check(hero.invincible and not hero.take_hit(1.0, Vector3.RIGHT), "o F1 liga sem dano")
	run.select_slot(GameState.hotbar.find("espada_de_prata"))
	_check(hero.tool != null and hero.tool.id == "espada_de_prata", "o F1 põe todas as ferramentas na barra")
	hero._invulnerable = 0.0
	_press(run, KEY_F2)
	var before := hero.health
	_check(hero.take_hit(1.0, Vector3.RIGHT) and hero.health < before, "o F2 liga o dano")
	hero._invulnerable = 0.0
	_press(run, KEY_F2)
	_check(not hero.take_hit(1.0, Vector3.RIGHT), "o F2 de novo desliga o dano")
	_press(run, KEY_F1)
	_check(not hero.invincible and hero.tool != null and hero.tool.id == Catalog.STARTER_TOOL, "sem o F1 a barra e o dano voltam ao normal")
	run.queue_free()
	await process_frame


func _press(run: DungeonRun, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = true
	run._unhandled_input(event)
