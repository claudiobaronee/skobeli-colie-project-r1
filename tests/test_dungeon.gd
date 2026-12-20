extends SceneTree
## Testes da masmorra: a planta do andar (mesma semente, mesmo andar; toda
## sala alcançável), a volta com a mochila (inteira pela escada ou pela
## tocha, metade ao desmaiar), uma ida por dia, e a cena de verdade: espada
## acertando esqueleto, saque caindo e indo para a mochila.
## Rodar: godot --headless --path . -s tests/test_dungeon.gd
## Sai com código 1 se algum teste falhar.

var _failures := 0


func _initialize() -> void:
	# Os testes salvam num arquivo só deles, sem tocar no save do jogo.
	GameState.save_path = "user://save_teste.json"
	await process_frame
	_test_layout()
	_test_bring_home()
	_test_enemy_stats()
	await _test_run()
	await _test_rogue()
	await _test_tavern_cave()
	await _test_catacombs()
	await _test_mining()
	print("masmorra: %s" % ("OK" if _failures == 0 else "%d falha(s)" % _failures))
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FALHOU: " + message)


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
		_check(layout.reachable_rooms() == count, "semente %d: toda sala é alcançável da entrada" % seed_value)
		_check(layout.treasure != layout.entrance, "semente %d: o baú não fica na entrada" % seed_value)
		_check(layout.rooms[layout.entrance]["kind"] == "entrance", "semente %d: a entrada está marcada" % seed_value)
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
	_check(not GameState.dungeon_done_today(), "dá para descer à masmorra no começo do dia")
	_check(GameState.dungeon_seed() == GameState.dungeon_seed(), "a semente do dia não muda")
	var kept := GameState.bring_home({"cogumelo_das_cavernas": 5, "carne": 3}, false)
	_check(GameState.stock("cogumelo_das_cavernas") == 5, "pela escada, a mochila inteira vai para a despensa")
	_check(GameState.stock("carne") == GameState.START_PANTRY["carne"] + 3, "ingredientes comuns somam ao que já havia")
	_check(int(kept.get("cogumelo_das_cavernas", 0)) == 5, "bring_home devolve o que entrou")
	_check(GameState.dungeon_done_today(), "uma ida à masmorra por dia")
	GameState.finish_day(0, 0)
	_check(GameState.day == day + 1 and not GameState.dungeon_done_today(), "no dia seguinte dá para descer de novo")
	_check(GameState.dungeon_seed() != hash([GameState.world_seed, day]), "cada dia tem o seu andar")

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
	GameState.load_game()
	_check(GameState.knows("ensopado_de_cogumelo") and GameState.dungeon_done_today(), "receita e ida do dia ficam no save")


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
	run.finish("stairs")
	_check(run.finished and GameState.dungeon_done_today(), "a expedição acaba e conta como a ida do dia")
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
	await create_timer(DungeonTavern.DOOR_SWING_TIME + 0.2).timeout
	_check(scene.tavern_scene._door_leaf != null and scene.tavern_scene.is_door_open(), "a porta fica aberta no começo do dia")
	if scene.tavern_scene._door_leaf != null:
		var leaf_mesh := scene.tavern_scene._door_leaf.get_child(0) as MeshInstance3D
		var leaf_center: Vector3 = leaf_mesh.global_transform * leaf_mesh.get_aabb().get_center()
		_check(leaf_center.x < -0.5, "a folha abre para fora da taverna (x = %.2f)" % leaf_center.x)
	# O garçom sai pela porta e anda lá fora até a caverna.
	scene.player.global_position = Vector3(-6.0, 0.0, scene.ENTRANCE_Z)
	scene._keep_player_in_room()
	_check(scene.player.global_position.x < -5.0, "o garçom anda no salão de fora")
	scene.player.global_position = Vector3(-30.0, 0.0, scene.ENTRANCE_Z)
	scene._keep_player_in_room()
	_check(scene.player.global_position.x > -DungeonTavern.HALL_MARGIN, "e para antes da parede da caverna")
	scene.player.global_position = scene.DUNGEON_CAVE_SPOT + Vector3(0.5, 0.0, 0.0)
	_check(scene._get_available_action().get("kind") == "dungeon", "perto da caverna, E desce à masmorra")
	GameState.dungeon_day = GameState.day
	_check(scene._get_available_action().get("kind") == "blocked", "depois da ida do dia, a caverna fica fechada")
	scene.queue_free()
	await process_frame


## O rogue: todos agacham atrás de uma pedra grande, só notam o explorador
## de perto, e o golpe pelas costas tira mais. As pedras grandes têm colisão.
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
			_check(enemy.hidden and enemy.cover != null, "semente %d: todo rogue começa escondido atrás de uma pedra" % seed_value)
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


## Passagens de rocha: todo andar tem pelo menos um atalho ou bolsão fechado,
## as salas continuam alcançáveis sem minerar, e os bolsões só minerando.
func _test_layout_rock() -> void:
	for seed_value in range(1, 60):
		var layout := DungeonLayout.generate(seed_value)
		_check(not layout.rock.is_empty(), "semente %d: há passagens tapadas por rocha" % seed_value)
		for tile: Vector2i in layout.rock:
			_check(layout.is_floor(tile) and not layout.is_open(tile), "semente %d: a rocha fica num ladrilho de chão fechado" % seed_value)
			_check(layout.rock[tile] == "", "semente %d: por enquanto a rocha é só pedra" % seed_value)
		var open := layout.reachable_tiles()
		var mined := layout.reachable_tiles(true)
		_check(layout.reachable_rooms() == layout.rooms.size(), "semente %d: o caminho até o baú não depende de minerar" % seed_value)
		for index in range(layout.pockets.size()):
			var center := DungeonLayout.world_to_tile(layout.pocket_center(index))
			_check(not open.has(center) and mined.has(center), "semente %d: o bolsão %d só se alcança minerando" % [seed_value, index])
		# Minerar tudo abre o andar inteiro.
		for tile in layout.rock.keys():
			layout.mine(tile)
		_check(layout.reachable_tiles().size() == layout.floor_tiles.size(), "semente %d: minerando tudo, todo o chão se alcança" % seed_value)


## Na cena: o golpe de espada lasca a rocha à frente, ela cai depois de
## tantos golpes quanto a dureza da pedra, a passagem abre e a pedra salta
## dela para a mochila; na volta, a pedra vai para os minerais, não para a
## despensa.
func _test_mining() -> void:
	GameState.new_game()
	var run: DungeonRun = (load("res://dungeon.tscn") as PackedScene).instantiate()
	run.seed_override = 42
	run.return_scene = ""
	root.add_child(run)
	for i in range(3):
		await physics_frame
	_check(not run.dungeon_floor.rocks.is_empty(), "o andar tem rochas para minerar")
	if run.dungeon_floor.rocks.is_empty():
		run.queue_free()
		return
	for enemy in run.enemies.duplicate():
		enemy.queue_free()
	run.enemies.clear()
	var rock: MineableRock = run.dungeon_floor.rocks[0]
	_check(rock.hardness == Catalog.mineral("pedra").hardness, "a rocha pura tem a dureza da pedra")
	# O explorador para ao lado da rocha, olhando para ela, num ladrilho aberto.
	var stand := Vector2i.ZERO
	for step in DungeonLayout.DIRECTIONS:
		if run.layout.is_open(rock.tile + step):
			stand = rock.tile + step
			break
	run.explorer.global_position = DungeonLayout.tile_to_world(stand) + Vector3(0.0, 0.05, 0.0)
	var toward := rock.global_position - run.explorer.global_position
	run.explorer.rotation.y = atan2(toward.x, toward.z)
	run.explorer.camera = null
	await physics_frame
	_check(run.explorer.rock_in_reach() == rock, "a rocha à frente fica ao alcance do golpe")
	_check(run._nearby() == "rock", "perto da rocha, a dica é minerar")
	for i in range(rock.hardness - 1):
		run.explorer.swing_hits()
	_check(rock.is_intact() and run.layout.is_rock(rock.tile), "a rocha aguenta os primeiros golpes")
	run.explorer.swing_hits()
	_check(not rock.is_intact() and run.layout.is_open(rock.tile), "no último golpe a rocha cai e a passagem abre")
	var stones := 0
	for pickup in run.loot:
		if is_instance_valid(pickup) and pickup.item == MineableRock.STONE:
			stones += 1
	_check(stones >= Catalog.mineral("pedra").min_yield, "a rocha solta pedra")
	await create_timer(LootPickup.POP_TIME + 0.2).timeout
	for pickup in run.loot.duplicate():
		if is_instance_valid(pickup) and pickup.landed:
			run.collect(pickup)
	var carried := int(run.backpack.get(MineableRock.STONE, 0))
	_check(carried == stones, "a pedra vai para a mochila")
	run.finish("stairs")
	_check(GameState.mineral_stock(MineableRock.STONE) == carried and GameState.stock(MineableRock.STONE) == 0, "na volta, a pedra entra nos minerais, não na despensa")
	GameState.load_game()
	_check(GameState.mineral_stock(MineableRock.STONE) == carried, "os minerais ficam no save")
	GameState.expedition_note = ""
	run.queue_free()
	await process_frame
