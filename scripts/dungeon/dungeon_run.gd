class_name DungeonRun
extends Node3D
## Uma expedição à masmorra (a cena dungeon.tscn). O garçom desce pela
## caverna em frente à porta da taverna antes de abrir o salão, quantas vezes
## quiser, e a cada descida chega a um andar novo, sorteado com a semente do dia
## e da descida (DungeonLayout). Esqueletos guardam
## as salas; eles e o baú da sala mais funda deixam cair ingredientes,
## principalmente o cogumelo das cavernas, que o fornecedor não vende.
##
## A expedição acaba de três jeitos, e o que estava na mochila vai para a
## despensa (GameState.bring_home):
## - subindo a escada da sala de entrada (E): volta com tudo;
## - quando a tocha apaga (TORCH_TIME segundos): volta com tudo;
## - quando a vida acaba: desmaia e volta com metade de cada ingrediente.
## Os pergaminhos de receita e as peças de armadura nunca se perdem.
##
## Da sala de entrada sai uma rede de cavernas naturais (DungeonLayout.caverns),
## com mobs e coisas para pegar. As salas de tijolo ficam soltas dentro da
## rocha maciça (RockMass): para chegar nelas é preciso cavar. O que se cava
## vira túnel e solta pedra (ou o minério do veio), que volta na mochila para
## GameState.minerals. Na barra de 1 a 9 (teclas ou rodinha do mouse), a mesma
## da taverna, fica o que vai na mão: a espada velha e o que se fabrica na
## bancada de trabalho lá fora (picaretas cavam mais rápido e quebram o minério
## da era seguinte, veja Era; espadas batem mais; bastões varrem em volta e
## empurram; arcos e cajados atiram, veja Ranged; e as tochas se fincam no chão
## para iluminar o túnel). Em algumas células vazias há bolsões escondidos com um baú pequeno,
## e a câmara selada, em rocha dura, que pede uma picareta melhor.
##
## Peças de armadura (que ainda não foram achadas) caem às vezes dos
## esqueletos, mais dos guerreiros, e sempre do baú do fundo.
##
## No modo debug (F1) o explorador não leva dano (F2 liga e desliga o dano), tem
## todas as ferramentas e a tocha não apaga.

const TORCH_TIME := 240.0
const STAIRS_RANGE := 1.8
const CHEST_RANGE := 2.2
const PICKUP_RANGE := 1.1
const RETURN_SCENE := "res://main.tscn"
const MUSHROOM := "cogumelo_das_cavernas"
const STEW := "ensopado_de_cogumelo"
## As Catacumbas alagadas (nível 2): os ingredientes delas e a receita do baú.
const FISH := "peixe_cego"
const MOSS := "musgo_luminoso"
const GRILLED_FISH := "peixe_cego_na_brasa"
## Quanto da velocidade as poças das Catacumbas tiram.
const WATER_SLOW := 0.2
## O Covil dos saqueadores (nível 3) e o Ninho das aranhas (nível 4): os
## ingredientes deles e as receitas dos baús.
const GAME_MEAT := "carne_de_caca"
const GAME_ROAST := "assado_de_caca"
const SPIDER_EGG := "ovo_de_aranha"
const NEST_OMELETTE := "omelete_do_ninho"
## A Biblioteca afundada (nível 5): a erva e as receitas do baú.
const HERBS := "ervas_raras"
const HERB_PIE := "torta_de_ervas"
const HERB_TEA := "cha_de_ervas"
## O Salão do Rei Esqueleto (nível 6): a trufa e a receita do baú.
const TRUFFLE := "trufa_negra"
const KING_BANQUET := "banquete_do_rei"
## A cor da magia dos cultistas.
const CULT_BOLT := Color("ff4a5e")
## Quanto da velocidade as teias do Ninho tiram.
const WEB_SLOW := 0.35
## Onde ficam os guardas do baú, em volta dele.
const GUARD_OFFSETS: Array[Vector3] = [Vector3(-1.6, 0.0, 1.3), Vector3(1.6, 0.0, 1.3), Vector3(-0.8, 0.0, 2.6), Vector3(0.8, 0.0, 2.6), Vector3(0.0, 0.0, -1.8)]
## Os mobs fortes, que deixam cair mais (e mais armadura).
const HEAVY_KINDS: Array[String] = ["warrior", "barbarian", "spider_mother", "summoner"]
## Ingredientes comuns que os esqueletos também deixam cair.
const COMMON_LOOT: Array[String] = ["carne", "legumes", "especiarias"]
## Chance de um esqueleto deixar cair uma peça de armadura.
const ARMOR_DROP_WARRIOR := 0.3
const ARMOR_DROP_OTHER := 0.05
## Chance de o baú pequeno de um bolsão escondido ter uma peça de armadura.
const CACHE_ARMOR_CHANCE := 0.35
## Até onde a câmera vê, em metros: um pouco além de onde a névoa fecha.
const VIEW_DISTANCE := 40.0
## Quantas salas escondidas a bússola marca de uma vez, fora a do baú.
const COMPASS_ROOMS := 3
## O que o baú da câmara selada dá do minério mais novo do nível.
const VAULT_ORE := 6
## Quantos ladrilhos de caverna para cada mob, e o máximo por caverna.
const CAVERN_TILES_PER_MOB := 18
const CAVERN_MAX_MOBS := 4
## De que distância o que se esconde nota o explorador numa caverna.
const CAVERN_NOTICE := 6.0
## Acender a tocha de reserva soma isto à dificuldade da descida, que começa
## em 1 a cada descida e multiplica a vida e o dano dos esqueletos.
const DIFFICULTY_PER_TORCH := 0.5

## Para os testes: uma semente fixa (-1 usa a do dia) e a cena de volta (""
## não troca de cena).
var seed_override := -1
## Para os testes: o nível (-1 usa o escolhido na boca da caverna).
var level_override := -1
## O nível desta descida (DungeonLevels).
var level: Dictionary = DungeonLevels.LEVELS[0]
var return_scene := RETURN_SCENE

var layout: DungeonLayout
var dungeon_floor: DungeonFloor
var explorer: Explorer
var follow_camera: FollowCamera
var hud: DungeonHud
var pause_menu: PauseMenu
var inventory_panel: InventoryPanel
var settings := GameSettings.new()
var enemies: Array[SkeletonEnemy] = []
## A dificuldade desta descida (só dela: a próxima volta a 1).
var difficulty := 1.0
## O esqueleto sorteado que carrega a tocha de reserva do dia, e se o
## explorador está com ela (não acesa; se voltar sem acender, ela se perde).
var torch_carrier: SkeletonEnemy
var spare_torch := false
var loot: Array[LootPickup] = []
## Quantos esqueletos já foram invocados em cada sala (índice -> total).
var summon_totals: Dictionary = {}
## id do ingrediente -> unidades na mochila.
var backpack: Dictionary = {}
var found_recipes: Array[String] = []
## Peças de armadura achadas nesta expedição.
var found_armor: Array[String] = []
## Quanto a tocha dura (a armadura do Batedor completa dá mais).
var torch_time := TORCH_TIME
var torch_left := TORCH_TIME
var chest_opened := false
## A expedição acabou; o cartão do fim está na tela.
var finished := false
## Como acabou: "stairs", "torch" ou "fainted".
var end_reason := ""
## O que entrou na despensa no fim.
var kept: Dictionary = {}
## O Rei Esqueleto (só no Salão): enquanto ele vive, o baú fica trancado.
var king: SkeletonKing
var _rng := RandomNumberGenerator.new()
var _end_wait := 0.0
## O que está na mão em primeira pessoa.
var held: HeldItem
## O arco e os cajados, e a mira deles.
var ranged: Ranged
var aim: AimHud
## O espaço da barra (0 a 8) que está na mão.
var selected_slot := 0
## As salas e bolsões que o explorador já achou (para avisar ao abrir um).
var _found_places: Dictionary = {}
## As tochas fincadas no chão nesta descida.
var placed_torches: Array[Node3D] = []
## O clique do golpe continua apertado: ele golpeia sem parar até soltar.
var _holding_attack := false
## O dash ou o golpe apertado um pouco cedo demais.
var _buffer := InputBuffer.new()


func _ready() -> void:
	UiTheme.install()
	GameSettings.add_default_actions()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	level = DungeonLevels.get_level(level_override if level_override >= 0 else DungeonLevels.chosen)
	difficulty = float(level["difficulty"])
	var floor_seed := seed_override if seed_override >= 0 else GameState.dungeon_seed()
	if level_id() > 1:
		# Cada nível tem o seu andar do dia.
		floor_seed = absi(hash([floor_seed, level_id()]))
	layout = DungeonLayout.generate(floor_seed, level_id())
	_rng.seed = floor_seed + 1
	dungeon_floor = DungeonFloor.new(layout, String(level["floor"]))
	add_child(dungeon_floor)
	dungeon_floor.rock_mass.loot.connect(_on_rock_loot)
	dungeon_floor.rock_mass.opened.connect(_on_rock_opened)
	dungeon_floor.rock_mass.refused.connect(_on_rock_refused)
	_found_places["room_%d" % layout.entrance] = true

	explorer = Explorer.new()
	explorer.position = dungeon_floor.arrival_spot
	explorer.rotation.y = PI * 0.5
	add_child(explorer)
	explorer.invincible = GameState.is_invincible()
	explorer.rock_mass = dungeon_floor.rock_mass
	explorer.hurt.connect(_on_explorer_hurt)
	explorer.struck.connect(_on_explorer_struck)
	explorer.died.connect(_on_explorer_died)

	torch_time = TORCH_TIME + float(explorer.stats.get("torch", 0.0))
	torch_left = torch_time

	follow_camera = FollowCamera.new(explorer)
	follow_camera.name = "FollowCamera"
	follow_camera.view_distance = VIEW_DISTANCE
	add_child(follow_camera)
	explorer.camera = follow_camera
	# A câmera esconde o corpo; a luz da tocha tem de continuar acesa.
	explorer.torch_light.layers = 1
	_build_first_person_sword()
	_build_first_person_shield()
	aim = AimHud.new()
	add_child(aim)
	ranged = Ranged.new(follow_camera, held, aim, explorer)
	add_child(ranged)
	ranged.refused.connect(func(text: String) -> void: hud.flash(text))
	ranged.struck.connect(func(_target: Node3D) -> void: Sfx.play("acertou"))
	ranged.healed.connect(func(hearts: float) -> void:
		explorer.heal(hearts)
		hud.set_health(explorer.health, int(explorer.max_health)))

	hud = DungeonHud.new()
	hud.name = "DungeonHud"
	add_child(hud)
	settings.capture_defaults_and_load()
	pause_menu = PauseMenu.new(settings)
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.camera_changed.connect(_apply_camera_settings)
	# Depois do menu do Esc, para a tela receber o Esc antes dele.
	inventory_panel = InventoryPanel.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.run = self
	inventory_panel.can_open = func() -> bool: return not finished
	add_child(inventory_panel)
	inventory_panel.changed.connect(_on_armor_changed)
	inventory_panel.bar_changed.connect(_on_crafted.bind(null))
	_apply_camera_settings()
	follow_camera.snap()

	Sfx.music("musica_masmorra", -3.0)
	Sfx.music_speed(1.0)
	Sfx.crowd(0.0)
	hud.show_hot_dish()
	_spawn_enemies()
	_stock_caverns()
	# Entra com o que já tinha na mão; de mãos livres (ou com a vara), com a espada.
	var in_hand := GameState.hotbar_tool(GameState.hand_slot) if GameState.hand_slot >= 0 else null
	if in_hand != null and in_hand.kind != ToolData.Kind.ROD:
		select_slot(GameState.hand_slot)
	else:
		select_slot(maxi(GameState.hotbar.find(Catalog.STARTER_TOOL), 0))
	hud.set_health(explorer.health, int(explorer.max_health))
	hud.flash("%s! Siga as cavernas e cave para achar as salas. A tocha dura %d s." % [String(level["name"]), int(torch_time)])


func _apply_camera_settings() -> void:
	follow_camera.mouse_sensitivity = settings.mouse_sensitivity
	follow_camera.invert_y = settings.invert_y
	follow_camera.set_fov(settings.fov)
	follow_camera.shake_scale = settings.camera_shake


## Esqueletos em toda sala que não é a de entrada; mais nas salas fundas, e
## os fortes (guerreiro, bárbaro) só longe da entrada. Os tipos vêm do nível
## (DungeonLevels): o comum, o que se esconde e o forte, ou um tipo só. A sala
## do baú tem os guardas do nível. Cada rogue (e ranger) agacha atrás de uma pedra grande, longe da porta, invisível, à
## espera de o explorador chegar a metade da sala.
func _spawn_enemies() -> void:
	for index in range(layout.rooms.size()):
		var room := layout.rooms[index]
		if room["kind"] == "entrance":
			continue
		var depth := int(room["depth"])
		var count := mini(1 + depth / 2 + _rng.randi_range(0, 1), 4)
		var kinds: Array[String] = []
		if room["kind"] == "treasure":
			for guard: String in level["guards"]:
				kinds.append(guard)
		else:
			kinds = _pick_mobs(depth, count)
		var rect: Rect2i = room["rect"]
		for guard_index in range(kinds.size()):
			var kind := kinds[guard_index]
			var tile := Vector2i(
				_rng.randi_range(rect.position.x + 1, rect.end.x - 2),
				_rng.randi_range(rect.position.y + 1, rect.end.y - 2))
			var spot := DungeonLayout.tile_to_world(tile) + Vector3(_rng.randf_range(-0.4, 0.4), 0.0, _rng.randf_range(-0.4, 0.4))
			for attempt in range(8):
				if not dungeon_floor.on_shelf(spot, 0.5):
					break
				tile = Vector2i(_rng.randi_range(rect.position.x + 1, rect.end.x - 2), _rng.randi_range(rect.position.y + 1, rect.end.y - 2))
				spot = DungeonLayout.tile_to_world(tile)
			if room["kind"] == "treasure":
				spot = dungeon_floor.throne_spot + dungeon_floor.throne_forward * SkeletonKing.SEAT_BACK if kind == SkeletonKing.KIND \
						else dungeon_floor.chest_spot + GUARD_OFFSETS[guard_index % GUARD_OFFSETS.size()]
			var hiding := {}
			if bool(EnemyStats.of(kind).get("hides", false)):
				hiding = dungeon_floor.add_hiding_rock(index)
				if not hiding.is_empty():
					spot = hiding["spot"]
			var enemy := spawn_enemy(kind, spot)
			if bool(EnemyStats.of(kind).get("hides", false)):
				# O raio de ameaça é metade do lado maior da sala.
				var notice := float(maxi(rect.size.x, rect.size.y)) * DungeonLayout.TILE * 0.5
				enemy.hide_behind(hiding.get("rock"), hiding.get("watch", layout.room_center(index)), notice)
	_spawn_cavern_enemies()
	# Uma tocha por dia: um dos esqueletos do andar a carrega.
	# (o rei não: no fim da luta ela já não serve).
	var carriers := enemies.filter(func(enemy: SkeletonEnemy) -> bool: return enemy != king)
	if not carriers.is_empty():
		torch_carrier = carriers[_rng.randi_range(0, carriers.size() - 1)]


## Sorteia `count` mobs do nível: o tipo único dele (as Catacumbas só têm magos;
## o Ninho, só aranhas) ou o comum, o que se esconde e o forte.
func _pick_mobs(depth: int, count: int) -> Array[String]:
	var kinds: Array[String] = []
	var mobs: Dictionary = level["mobs"]
	var heavy_chance := float(mobs.get("heavy_chance", 0.2))
	for i in range(count):
		if mobs.has("only"):
			kinds.append(String(mobs["only"]))
			continue
		var roll := _rng.randf()
		var heavies := kinds.count(String(mobs["heavy"]))
		if depth >= 2 and roll < heavy_chance and heavies < int(mobs.get("heavy_max", count)):
			kinds.append(String(mobs["heavy"]))
		elif roll < heavy_chance + 0.25:
			kinds.append(String(mobs["sneaky"]))
		else:
			kinds.append(String(mobs["basic"]))
	return kinds


## Os mobs das cavernas, conforme o tamanho delas.
func _spawn_cavern_enemies() -> void:
	for cavern in layout.caverns:
		var tiles: Array = cavern["tiles"]
		var count := clampi(tiles.size() / CAVERN_TILES_PER_MOB, 1, CAVERN_MAX_MOBS)
		for kind in _pick_mobs(int(cavern["depth"]), count):
			var enemy := spawn_enemy(kind, _cavern_spot(cavern))
			if bool(EnemyStats.of(kind).get("hides", false)):
				enemy.hide_behind(null, DungeonLayout.tile_to_world(cavern["center"]), CAVERN_NOTICE)


## Um ponto livre da caverna, longe das paredes, das colunas e da sala de
## entrada.
func _cavern_spot(cavern: Dictionary) -> Vector3:
	var tiles: Array = cavern["tiles"]
	var spot := DungeonLayout.tile_to_world(cavern["center"])
	for attempt in range(20):
		var candidate := DungeonLayout.tile_to_world(tiles[_rng.randi_range(0, tiles.size() - 1)])
		if candidate.distance_to(dungeon_floor.arrival_spot) > SkeletonEnemy.SIGHT and dungeon_floor.cave_spot_free(candidate):
			return candidate
	return spot


## O que se acha solto nas cavernas: o raro do nível entre os cogumelos e no
## lago, minério nos cristais e mantimentos no acampamento.
func _stock_caverns() -> void:
	for cavern in layout.caverns:
		match String(cavern["kind"]):
			"crystals":
				var ore := layout.newest_ore()
				for i in range(3):
					drop(ore.id, 1, _cavern_spot(cavern))
			"camp":
				for i in range(2):
					drop(COMMON_LOOT[_rng.randi_range(0, COMMON_LOOT.size() - 1)], 2, _cavern_spot(cavern))
			_:
				for i in range(2):
					drop(rare_item(0.6), 1, _cavern_spot(cavern))


func spawn_enemy(kind: String, spot: Vector3) -> SkeletonEnemy:
	var body: SkeletonEnemy = SkeletonKing.new() if kind == SkeletonKing.KIND else SkeletonEnemy.new()
	var enemy := body.setup(kind, explorer)
	enemy.set_difficulty(difficulty)
	enemy.position = spot
	enemy.rotation.y = _rng.randf() * TAU
	add_child(enemy)
	enemy.died.connect(_on_enemy_died)
	enemy.hit_taken.connect(_on_enemy_hit)
	enemy.cast.connect(_on_enemy_cast)
	if enemy.summons:
		enemy.can_summon = _can_summon.bind(enemy)
		enemy.summoned.connect(_on_summoned)
	enemies.append(enemy)
	if enemy is SkeletonKing:
		_crown_king(enemy as SkeletonKing)
	return enemy


## Põe o rei no trono e liga a luta dele ao HUD, à câmera e aos braseiros.
func _crown_king(new_king: SkeletonKing) -> void:
	king = new_king
	var rect: Rect2i = layout.rooms[layout.treasure]["rect"]
	king.arena = Rect2(Vector2(rect.position) * DungeonLayout.TILE, Vector2(rect.size) * DungeonLayout.TILE)
	king.rotation.y = atan2(dungeon_floor.throne_forward.x, dungeon_floor.throne_forward.z)
	king.awoke.connect(func() -> void:
		Sfx.play_at("sala", king.global_position, 4.0)
		hud.flash("O Rei Esqueleto se levanta do trono!"))
	king.slammed.connect(func() -> void:
		Sfx.play_at("acertou", king.global_position, 6.0, 0.5)
		# De perto o chão treme mais.
		var near := 1.0 - clampf(_flat_distance(king.global_position) / (SkeletonKing.SLAM_RADIUS * 3.0), 0.0, 1.0)
		follow_camera.kick_to(lerpf(0.35, 0.75, near)))
	king.phase_changed.connect(func() -> void:
		Sfx.play_at("ossos", king.global_position, 6.0, 0.55)
		hud.flash("O rei está furioso!")
		follow_camera.kick(0.5)
		dungeon_floor.flare_throne())


func king_alive() -> bool:
	return is_instance_valid(king) and king.is_alive()


## A luta com o rei: ele de pé e o explorador na sala do trono (ou na boca do
## túnel). Enquanto dura, a tocha não gasta.
func in_king_fight() -> bool:
	return king_alive() and king.awake() and king.target_in_arena(SkeletonKing.SWING_REACH)


func _unhandled_input(event: InputEvent) -> void:
	if finished:
		if _end_wait <= 0.0 and (event.is_action_pressed("interact") or event.is_action_pressed("start_day")):
			go_home()
		return
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			select_slot(posmod(selected_slot - 1, GameState.HOTBAR_SIZE))
			return
		if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_slot(posmod(selected_slot + 1, GameState.HOTBAR_SIZE))
			return
	if event.is_action_pressed("attack"):
		# O clique que prende o mouse na janela não conta como golpe.
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if explorer.tool != null and explorer.tool.kind == ToolData.Kind.TORCH:
			if place_torch() != null:
				_swing_first_person_sword()
		elif explorer.tool != null and explorer.tool.is_ranged():
			if explorer.controls_enabled and explorer.is_alive():
				ranged.press(explorer.tool)
		else:
			_holding_attack = true
			if not _swing():
				_buffer.press(&"attack")
		return
	if event.is_action_released("attack"):
		ranged.release(explorer.tool)
		return
	if event.is_action_pressed("next_arrow"):
		GameState.next_arrow()
		_refresh_hotbar()
		return
	for i in range(GameState.HOTBAR_SIZE):
		if event.is_action_pressed("hotbar_%d" % (i + 1)):
			select_slot(i)
			return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.is_action_pressed("dash"):
		if not explorer.dash():
			_buffer.press(&"dash")
	elif key.is_action_pressed("interact"):
		_interact()
	elif key.is_action_pressed("use_torch"):
		light_spare_torch()
	elif key.is_action_pressed("debug_mode"):
		var on := GameState.toggle_debug()
		explorer.invincible = GameState.is_invincible()
		# A barra e a armadura podem ter mudado.
		_on_armor_changed()
		_on_crafted(null)
		if explorer.tool == null:
			select_slot(maxi(GameState.hotbar.find(Catalog.STARTER_TOOL), 0))
		hud.flash("Modo debug: tudo liberado, sem dano (%s liga o dano)." % GameSettings.key_text("debug_damage") if on else "Modo debug desligado.")
	elif key.is_action_pressed("debug_damage"):
		if not GameState.debug_mode:
			hud.flash("Ligue o modo debug (%s) para mudar o dano." % GameSettings.key_text("debug_mode"))
			return
		var hurts := GameState.toggle_debug_damage()
		explorer.invincible = GameState.is_invincible()
		hud.flash("Dano ligado: os mobs tiram vida." if hurts else "Dano desligado.")


## Um golpe com o que está na mão, se o anterior já acabou.
func _swing() -> bool:
	if not explorer.attack():
		return false
	_buffer.clear()
	_swing_first_person_sword()
	return true


## O botão apertado cedo sai assim que der.
func _use_buffer(delta: float) -> void:
	if _buffer.wants(&"dash"):
		if explorer.dash():
			_buffer.clear()
	elif _buffer.wants(&"attack") and not (explorer.tool != null and (explorer.tool.kind == ToolData.Kind.TORCH or explorer.tool.is_ranged())):
		_swing()
	_buffer.update(delta)


## Segurando o clique, um golpe sai atrás do outro. A tocha fica de fora: ela
## se finca uma por clique, para não gastar todas de uma vez.
func _keep_swinging() -> void:
	if not Input.is_action_pressed("attack"):
		_holding_attack = false
	elif _holding_attack and not (explorer.tool != null and (explorer.tool.kind == ToolData.Kind.TORCH or explorer.tool.is_ranged())):
		_swing()


func level_id() -> int:
	return int(level["id"])


## O mago lançou (a bola de gelo) ou o ranger atirou (a flecha): o tiro sai
## dele em direção ao explorador.
func _on_enemy_cast(enemy: SkeletonEnemy, from: Vector3, direction: Vector3) -> void:
	Sfx.play_at("flecha" if enemy.arrow else "gelo", from, 3.0)
	var bolt := IceBolt.make(from, direction, enemy.damage, explorer, layout, enemy.arrow)
	bolt.blocked = dungeon_floor.on_shelf
	if SkeletonEnemy.CULTISTS.has(enemy.kind):
		bolt.color = CULT_BOLT
	add_child(bolt)


## A sala do invocador (a mais perto dele: ele pode ter saído dela atrás do
## explorador).
func _summon_room(enemy: SkeletonEnemy) -> int:
	var best := 0
	for index in range(layout.rooms.size()):
		if layout.room_center(index).distance_to(enemy.global_position) < layout.room_center(best).distance_to(enemy.global_position):
			best = index
	return best


## O limite por sala: tantos esqueletos invocados vivos e tantos no total.
func _can_summon(enemy: SkeletonEnemy) -> bool:
	var room := _summon_room(enemy)
	var alive := 0
	for other in enemies:
		if is_instance_valid(other) and other.summoner != null and int(other.get_meta("summon_room", -1)) == room:
			alive += 1
	return alive < EnemyStats.SUMMON_MAX_ALIVE and int(summon_totals.get(room, 0)) < EnemyStats.SUMMON_MAX_TOTAL


## Um esqueleto surge do chão perto do invocador, do lado do explorador.
func _on_summoned(enemy: SkeletonEnemy) -> void:
	if not _can_summon(enemy):
		return
	var toward := explorer.global_position - enemy.global_position
	var angle := atan2(toward.x, toward.z)
	var spot := enemy.global_position
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.6, -2.6]:
		var candidate := enemy.global_position + Vector3(sin(angle + turn), 0.0, cos(angle + turn)) * 1.4
		if _free_spot(candidate) and not dungeon_floor.on_shelf(candidate, 0.4):
			spot = candidate
			break
	var room := _summon_room(enemy)
	summon_totals[room] = int(summon_totals.get(room, 0)) + 1
	var skeleton := spawn_enemy("summoned", spot)
	skeleton.summoner = enemy
	skeleton.set_meta("summon_room", room)
	skeleton.rotation.y = angle
	skeleton.rise()
	Sfx.play_at("ossos", spot, 0.0, 0.75)
	DustCloud.spawn(self, spot + Vector3(0.0, 0.1, 0.0))


## Acende a tocha de reserva: a luz volta ao máximo, e a masmorra fica mais
## difícil na hora, também para os esqueletos que já estão de pé.
func light_spare_torch() -> bool:
	if not spare_torch or finished:
		return false
	spare_torch = false
	torch_left = torch_time
	Sfx.play("tocha")
	difficulty += DIFFICULTY_PER_TORCH
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.set_difficulty(difficulty)
	hud.flash("Tocha nova! A masmorra ficou mais difícil (%s)." % difficulty_text())
	return true


## A dificuldade para mostrar, com vírgula: "1,5".
func difficulty_text() -> String:
	return DungeonLevels.difficulty_text(difficulty)


func _interact() -> void:
	match _nearby():
		"stairs":
			finish("stairs")
		"chest":
			open_chest()
		"cache":
			open_cache(_nearby_cache())


## O que dá para usar perto do explorador: "stairs", "chest", "cache" (um
## baú pequeno de bolsão), "rock" (uma rocha para minerar à frente) ou "".
func _nearby() -> String:
	if _flat_distance(dungeon_floor.stairs_spot) < STAIRS_RANGE:
		return "stairs"
	if not chest_opened and _flat_distance(dungeon_floor.chest_spot) < CHEST_RANGE:
		return "chest"
	if _nearby_cache() >= 0:
		return "cache"
	var aim := explorer.rock_in_reach()
	if not aim.is_empty() and not bool(aim["bedrock"]):
		return "rock"
	return ""


## O baú pequeno fechado perto do explorador, ou -1.
func _nearby_cache() -> int:
	for index in range(dungeon_floor.caches.size()):
		var cache: Dictionary = dungeon_floor.caches[index]
		if not bool(cache["opened"]) and _flat_distance(cache["spot"]) < CHEST_RANGE:
			return index
	return -1


func _flat_distance(point: Vector3) -> float:
	return Vector2(explorer.global_position.x, explorer.global_position.z).distance_to(Vector2(point.x, point.z))


func _physics_process(delta: float) -> void:
	if finished:
		_end_wait = maxf(_end_wait - delta, 0.0)
		return
	_keep_swinging()
	_use_buffer(delta)
	if not GameState.debug_mode and not in_king_fight():
		torch_left = maxf(torch_left - delta, 0.0)
	# A chama enfraquece no fim.
	var fraction := torch_left / torch_time
	explorer.torch_light.light_energy = lerpf(0.5, 1.6, clampf(fraction * 4.0, 0.0, 1.0)) * LightFlicker.factor(Time.get_ticks_msec() * 0.001, 0.0, 0.12)
	if torch_left <= 0.0 and explorer.is_alive():
		finish("torch")
		return
	explorer.slow = 0.0
	if dungeon_floor.in_water(explorer.global_position):
		explorer.slow = WATER_SLOW
	elif dungeon_floor.in_web(explorer.global_position):
		explorer.slow = WEB_SLOW
	_collect_loot()


func _process(delta: float) -> void:
	if hud == null:
		return
	ranged.bonus = int(explorer.stats.get("damage", 0))
	ranged.update(delta, explorer.tool if not finished and explorer.is_alive() and explorer.controls_enabled else null)
	_refresh_hotbar()
	if in_king_fight():
		hud.set_boss(SkeletonKing.NAME, float(king.health) / float(king.max_health))
	else:
		hud.set_boss("", 0.0)
	hud.set_torch(torch_left, torch_left / torch_time, GameState.debug_mode)
	hud.set_difficulty(difficulty_text(), spare_torch)
	hud.set_backpack(backpack, found_recipes, found_armor)
	hud.set_compass(explorer.rotation.y, compass_marks())
	_update_first_person_shield()
	if finished:
		return
	match _nearby():
		"stairs":
			hud.set_hint([[GameSettings.key_text("interact"), "subir para a taverna"]])
		"chest":
			if king_alive():
				hud.set_hint([[GameSettings.key_text("interact"), "baú trancado: derrote o Rei Esqueleto"]])
			else:
				hud.set_hint([[GameSettings.key_text("interact"), "abrir o baú"]])
		"cache":
			hud.set_hint([[GameSettings.key_text("interact"), "abrir o baú escondido"]])
		"rock" when explorer.tool == null or not explorer.tool.is_ranged():
			hud.set_hint([["Segure o clique", _rock_hint()]])
		_:
			if spare_torch:
				hud.set_hint([[GameSettings.key_text("use_torch"), "acender a tocha nova (mais difícil)"]])
			else:
				hud.set_hint([])


## O explorador passa por cima do que caiu e põe na mochila.
func _collect_loot() -> void:
	for pickup in loot.duplicate():
		if not is_instance_valid(pickup):
			loot.erase(pickup)
			continue
		if not pickup.landed or _flat_distance(pickup.global_position) > PICKUP_RANGE:
			continue
		collect(pickup)


func collect(pickup: LootPickup) -> void:
	loot.erase(pickup)
	var special := pickup.is_torch() or pickup.is_recipe() or pickup.is_armor()
	Sfx.play("achado" if special else "item", -2.0 if special else -6.0)
	if pickup.is_torch():
		spare_torch = true
		hud.flash("Uma tocha! %s acende e renova a luz, mas a masmorra fica mais difícil." % GameSettings.key_text("use_torch"))
	elif pickup.is_recipe():
		if not found_recipes.has(pickup.recipe_id()):
			found_recipes.append(pickup.recipe_id())
		var recipe := Catalog.recipe(pickup.recipe_id())
		hud.flash("Pergaminho: %s!" % (recipe.name if recipe != null else pickup.recipe_id()))
	elif pickup.is_armor():
		if not found_armor.has(pickup.armor_id()):
			found_armor.append(pickup.armor_id())
		var piece := Catalog.armor(pickup.armor_id())
		hud.flash("Armadura: %s!" % (piece.name if piece != null else pickup.armor_id()))
	else:
		backpack[pickup.item] = int(backpack.get(pickup.item, 0)) + pickup.amount
		hud.flash("+%d %s" % [pickup.amount, Catalog.item_name(pickup.item)])
	pickup.queue_free()


## Joga um item para fora de `from`, num ponto ao redor que tenha chão.
func drop(item: String, amount: int, from: Vector3) -> LootPickup:
	var target := from
	for attempt in range(6):
		var angle := _rng.randf() * TAU
		var candidate := from + Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(0.7, 1.3)
		if _free_spot(candidate):
			target = candidate
			break
	target.y = 0.0
	var pickup := LootPickup.make(item, amount, from + Vector3(0.0, 0.6, 0.0), target)
	add_child(pickup)
	loot.append(pickup)
	return pickup


func _on_enemy_died(enemy: SkeletonEnemy) -> void:
	enemies.erase(enemy)
	Sfx.play_at("ossos", enemy.global_position, 4.0)
	if enemy.summoner != null:
		# Os invocados não deixam nada.
		return
	for other in enemies.duplicate():
		if other.summoner == enemy:
			other.crumble()
	var spot := enemy.global_position
	if enemy == king:
		# Cada vitória sobre o rei dá uma das Relíquias que ainda faltam.
		drop(rare_item(1.0), 1, spot)
		drop_armor(spot, true)
		hud.flash("O Rei Esqueleto caiu! O baú do trono destrancou.")
		return
	if enemy == torch_carrier:
		torch_carrier = null
		drop(LootPickup.TORCH_ITEM, 1, spot)
	# O raro do nível: cogumelo na Cripta, peixe cego e musgo nas Catacumbas.
	if _rng.randf() < 0.65:
		drop(rare_item(0.6), 1, spot)
	else:
		drop(COMMON_LOOT[_rng.randi_range(0, COMMON_LOOT.size() - 1)], 2, spot)
	var heavy := HEAVY_KINDS.has(enemy.kind)
	if heavy or _rng.randf() < 0.2:
		drop(rare_item(1.0), 1, spot)
	if _rng.randf() < (ARMOR_DROP_WARRIOR if heavy else ARMOR_DROP_OTHER):
		drop_armor(spot)


## O ingrediente raro do nível: o principal com a chance `main_chance`, ou
## o segundo, se o nível tiver dois.
func rare_item(main_chance: float) -> String:
	var rare: Array = level["rare"]
	if rare.size() < 2 or _rng.randf() < main_chance:
		return String(rare[0])
	return String(rare[1])


## Uma peça de armadura que o jogador ainda não tem (nem achou nesta
## expedição). Devolve null se ele já tem todas. As Relíquias do Rei só caem
## do rei (`from_boss`).
func drop_armor(spot: Vector3, from_boss := false) -> LootPickup:
	var options: Array[ArmorData] = []
	for piece in GameState.missing_armor(from_boss):
		if not found_armor.has(piece.id) and not _armor_on_floor(piece.id):
			options.append(piece)
	if options.is_empty():
		return null
	var piece := options[_rng.randi_range(0, options.size() - 1)]
	return drop(LootPickup.ARMOR_PREFIX + piece.id, 1, spot)


func _armor_on_floor(armor_id: String) -> bool:
	for pickup in loot:
		if is_instance_valid(pickup) and pickup.item == LootPickup.ARMOR_PREFIX + armor_id:
			return true
	return false


## O baú: abre a tampa e espalha o que o nível põe nele (na Cripta,
## cogumelos e especiarias), uma peça de armadura e, se a receita do nível
## ainda não é conhecida, o pergaminho dela.
func open_chest() -> void:
	if chest_opened:
		return
	if king_alive():
		hud.flash("Trancado! O baú só abre depois que o rei cair.")
		return
	chest_opened = true
	Sfx.play("bau")
	explorer.play_interact()
	if dungeon_floor.chest_lid != null:
		var tween := create_tween()
		tween.tween_property(dungeon_floor.chest_lid, "rotation:x", deg_to_rad(-75.0), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var spot := dungeon_floor.chest_spot
	var scrolls: Array = [level["scroll"]] + level.get("extra_scrolls", [])
	# O raro principal salta um por um; o resto, de uma vez.
	var main := String(level["rare"][0])
	var chest: Dictionary = level["chest"]
	for item: String in chest:
		if item == main:
			for i in range(int(chest[item])):
				drop(item, 1, spot)
		else:
			drop(item, int(chest[item]), spot)
	for scroll: String in scrolls:
		if not GameState.known_recipes.has(scroll) and not found_recipes.has(scroll):
			drop(LootPickup.RECIPE_PREFIX + scroll, 1, spot)
	drop_armor(spot)
	hud.flash("O baú estava cheio!")


## Um chão livre para algo cair: dentro do andar e sem rocha em cima.
func _free_spot(point: Vector3) -> bool:
	var rock_mass := dungeon_floor.rock_mass
	return rock_mass.in_span(point) and not dungeon_floor.on_shelf(point, 0.2) and not rock_mass.is_solid(Vector3(point.x, 0.3, point.z))


## O que a dica mostra diante da rocha: o que ela é e se o que está na mão
## dá conta.
func _rock_hint() -> String:
	var aim := explorer.rock_in_reach()
	var vein := layout.vein_at(aim["tile"])
	var what := "cavar a rocha" if vein.is_empty() else "minerar " + Catalog.item_name(vein).to_lower()
	var tier := dungeon_floor.rock_mass.tier_at(aim["tile"])
	if explorer.mining_tier() < tier:
		return "%s (precisa de %s)" % [what, _pickaxe_name(tier)]
	return "%s (%s)" % [what, _dig_effort(dungeon_floor.rock_mass.hardness_at(aim["tile"]) / maxf(explorer.mining_power(), 0.5))]


## Como a rocha parece para o que está na mão: `effort` é a dureza dividida pela
## força da ferramenta.
func _dig_effort(effort: float) -> String:
	if effort >= 3.0:
		return "muito dura"
	if effort >= 1.5:
		return "dura"
	return "média" if effort >= 0.7 else "mole"


## O nome da picareta mais simples que quebra rocha do nível `tier`.
func _pickaxe_name(tier: int) -> String:
	var pickaxe := Catalog.pickaxe_for(tier)
	return pickaxe.name.to_lower() if pickaxe != null else "uma picareta melhor"


## Saiu rocha bastante para um item: ele salta de onde o golpe acertou, para
## o lado do explorador.
func _on_rock_loot(point: Vector3, mineral: String, amount: int) -> void:
	var toward := explorer.global_position - point
	toward.y = 0.0
	var spot := point + toward.normalized() * 0.5 if toward.length() > 0.01 else point
	spot.y = 0.0
	for i in range(amount):
		drop(mineral, 1, spot)
	if mineral != RockMass.STONE:
		hud.flash("+ %s" % Catalog.item_name(mineral))


## O túnel chegou a um ladrilho novo. Se ele encosta numa sala ou num bolsão
## que ainda não tinha sido achado, avisa.
func _on_rock_opened(tile: Vector2i) -> void:
	for step in DungeonLayout.DIRECTIONS:
		var next := tile + step
		var room := layout.room_at(next)
		if room >= 0 and not _found_places.has("room_%d" % room):
			_found_places["room_%d" % room] = true
			Sfx.play("sala")
			if room == layout.treasure and king_alive():
				hud.flash("A sala do trono!")
				return
			hud.flash("O baú do fundo está nesta sala!" if room == layout.treasure else "Você abriu uma sala!")
			return
		if layout.in_pocket(next) and not _found_places.has("pocket_%s" % next):
			for index in range(layout.pockets.size()):
				if (layout.pockets[index]["rect"] as Rect2i).has_point(next):
					if not _found_places.has("pocket_%d" % index):
						_found_places["pocket_%d" % index] = true
						Sfx.play("sala")
						hud.flash("Um bolsão escondido na rocha!")
						return
		if layout.in_vault(next) and not _found_places.has("vault"):
			_found_places["vault"] = true
			Sfx.play("sala")
			hud.flash("Você abriu a câmara selada!")
			return


func _on_rock_refused(point: Vector3, reason: String) -> void:
	if reason == "tier":
		var tile := DungeonLayout.world_to_tile(point)
		var tier := dungeon_floor.rock_mass.tier_at(tile)
		hud.flash("%s é duro demais para isto: faça a %s na bancada, do lado de fora da taverna." % [Catalog.item_name(dungeon_floor.rock_mass.mineral_at(tile)), _pickaxe_name(tier)])
	else:
		hud.flash("Rocha maciça: aqui é o fim da masmorra.")


## As marcas da bússola: um "?" para cada sala que ainda não foi aberta (o
## da sala do baú é dourado), um "!" na sala do baú já aberta enquanto o baú
## está fechado (das outras salas, só as COMPASS_ROOMS mais perto, para as
## marcas não se amontoarem), um cadeado para a câmara selada ainda fechada, e a escada de
## volta. Os bolsões ficam de fora: são segredo.
func compass_marks() -> Array:
	var marks: Array = []
	var from := explorer.global_position
	var hidden_rooms: Array = []
	for index in range(layout.rooms.size()):
		if index == layout.entrance:
			continue
		var found := _found_places.has("room_%d" % index)
		var kind := ""
		if not found:
			kind = "treasure" if index == layout.treasure else "room"
		elif index == layout.treasure and not chest_opened:
			kind = "chest"
		if kind == "room":
			hidden_rooms.append(_mark(from, layout.room_center(index), kind))
		elif kind != "":
			marks.append(_mark(from, dungeon_floor.chest_spot if kind == "chest" else layout.room_center(index), kind))
	hidden_rooms.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["meters"] < b["meters"])
	# As importantes por último, para ficarem por cima.
	marks = hidden_rooms.slice(0, COMPASS_ROOMS) + marks
	if not _found_places.has("vault"):
		marks.append(_mark(from, layout.vault_center(), "vault"))
	marks.append(_mark(from, dungeon_floor.stairs_spot, "stairs"))
	return marks


func _mark(from: Vector3, to: Vector3, kind: String) -> Dictionary:
	var offset := to - from
	return {"bearing": atan2(offset.x, offset.z), "kind": kind, "meters": Vector2(offset.x, offset.z).length()}


## Marca a sala como achada (some o "?" dela da bússola).
func mark_room_found(index: int) -> void:
	_found_places["room_%d" % index] = true


# --- Barra de 1 a 9 ---------------------------------------------------------------

## Põe na mão o que está no espaço slot da barra (vazio: mão livre).
func select_slot(slot: int) -> void:
	selected_slot = clampi(slot, 0, GameState.HOTBAR_SIZE - 1)
	GameState.hand_slot = selected_slot
	explorer.tool = GameState.hotbar_tool(selected_slot)
	_build_first_person_sword()
	_refresh_hotbar()
	if explorer.tool != null:
		hud.hotbar.show_name(explorer.tool.name)


func _refresh_hotbar() -> void:
	if hud != null:
		hud.hotbar.refresh(selected_slot)
		var casts := explorer.tool != null and explorer.tool.kind == ToolData.Kind.STAFF
		hud.hotbar.set_mana(ranged.mana / Magic.MAX_MANA if casts else -1.0)


## A barra mudou (fabricou algo, por exemplo): a mão pode ter mudado.
func _on_crafted(_item: ToolData) -> void:
	explorer.tool = GameState.hotbar_tool(selected_slot)
	_build_first_person_sword()
	_refresh_hotbar()


## Finca uma tocha no chão logo à frente: ela gasta uma da barra e ilumina o
## túnel até o fim da descida.
func place_torch() -> Node3D:
	var held := explorer.tool
	if held == null or held.kind != ToolData.Kind.TORCH or not GameState.use_tool(held.id):
		return null
	var spot := explorer.global_position + explorer.facing() * 0.9
	if not _free_spot(spot):
		spot = explorer.global_position + explorer.facing() * 0.35
	spot.y = 0.0
	var torch := Explorer.make_torch(true)
	torch.name = "PlacedTorch"
	torch.position = spot
	add_child(torch)
	placed_torches.append(torch)
	Sfx.play("tocha")
	explorer.tool = GameState.hotbar_tool(selected_slot)
	if explorer.tool == null:
		_build_first_person_sword()
	_refresh_hotbar()
	return torch


## Um baú pequeno de bolsão: um pouco do raro do nível, um pouco do comum e,
## às vezes, uma peça de armadura.
func open_cache(index: int) -> void:
	if index < 0 or index >= dungeon_floor.caches.size():
		return
	var cache: Dictionary = dungeon_floor.caches[index]
	if bool(cache["opened"]):
		return
	cache["opened"] = true
	Sfx.play("bau")
	explorer.play_interact()
	var lid: Node3D = cache["lid"]
	if lid != null:
		var tween := create_tween()
		tween.tween_property(lid, "rotation:x", deg_to_rad(-75.0), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var spot: Vector3 = cache["spot"]
	if bool(cache["vault"]):
		# A câmara selada: um punhado do minério da era, o raro do nível e uma
		# peça de armadura.
		for i in range(VAULT_ORE / 2):
			drop(layout.newest_ore().id, 2, spot)
		for i in range(3):
			drop(rare_item(0.5), 1, spot)
		drop_armor(spot)
		hud.flash("O tesouro da câmara selada!")
		return
	for i in range(2):
		drop(rare_item(0.5), 1, spot)
	drop(COMMON_LOOT[_rng.randi_range(0, COMMON_LOOT.size() - 1)], 2, spot)
	if _rng.randf() < CACHE_ARMOR_CHANCE:
		drop_armor(spot)
	hud.flash("Um baú escondido!")


func _on_explorer_hurt(health: float) -> void:
	hud.set_health(health)
	hud.show_damage()
	var feel := GameFeel.config
	var strength := clampf(explorer.last_hurt / feel.hurt_critical_fraction, 0.0, 1.0)
	follow_camera.kick(lerpf(feel.shake_hurt_min, feel.shake_hurt_max, strength))
	if explorer.last_hurt >= feel.hurt_critical_fraction and not explorer.last_blocked:
		GameFeel.hit_stop(self, feel.hitstop_critical)


## Um inimigo levou um golpe (da espada, de uma flecha ou de uma magia): a vista
## treme conforme a força, e o tempo para um instante se foi crítico. O fogo que
## queima aos poucos não conta.
func _on_enemy_hit(enemy: SkeletonEnemy, amount: int, knock: float, direction: Vector3) -> void:
	if direction.is_zero_approx():
		return
	var feel := GameFeel.config
	follow_camera.kick_to(lerpf(feel.shake_hit_min, feel.shake_hit_max, GameFeel.force(amount, knock)))
	var killed := enemy.health <= 0
	if killed and (enemy == king or HEAVY_KINDS.has(enemy.kind)):
		GameFeel.hit_stop(self, feel.hitstop_heavy)
	elif killed or float(amount) >= float(enemy.max_health) * feel.critical_fraction:
		GameFeel.hit_stop(self, feel.hitstop_critical)


func _on_explorer_died() -> void:
	Sfx.play("desmaiou")
	hud.set_health(0)
	# Deixa a animação de cair terminar antes do cartão.
	var tween := create_tween()
	tween.tween_interval(1.4)
	tween.tween_callback(finish.bind("fainted"))


## Fim da expedição: a mochila vai para a despensa (metade, se desmaiou) e
## aparece o cartão. E (ou Enter) sobe para a taverna.
func finish(reason: String) -> void:
	if finished:
		return
	finished = true
	end_reason = reason
	explorer.controls_enabled = false
	if reason != "fainted":
		Sfx.play("fim_do_turno" if reason == "stairs" else "desmaiou", -2.0)
	kept = GameState.bring_home(backpack, reason == "fainted", found_recipes, found_armor)
	var lost := {}
	for ingredient_id in backpack:
		var missing := int(backpack[ingredient_id]) - int(kept.get(ingredient_id, 0))
		if missing > 0:
			lost[ingredient_id] = missing
	var titles := {
		"stairs": ["De volta à taverna", "Você subiu a escada com a mochila cheia."],
		"torch": ["A tocha apagou", "No escuro, você tateou o caminho de volta, sem perder nada."],
		"fainted": ["Você desmaiou", "Acordou na taverna, mas metade da mochila ficou na masmorra."],
	}
	var text: Array = titles.get(reason, titles["stairs"])
	GameState.expedition_note = _note(kept)
	hud.show_result(text[0], text[1], kept, lost, found_recipes, GameSettings.key_text("interact"), found_armor)
	_end_wait = 0.4


## O aviso que a taverna mostra quando o garçom volta.
func _note(brought: Dictionary) -> String:
	if brought.is_empty() and found_recipes.is_empty() and found_armor.is_empty():
		return "Voltou da masmorra de mãos vazias."
	var parts: PackedStringArray = []
	for ingredient_id in brought:
		parts.append("%d %s" % [int(brought[ingredient_id]), Catalog.item_name(ingredient_id).to_lower()])
	for recipe_id in found_recipes:
		var recipe := Catalog.recipe(recipe_id)
		parts.append("a receita \"%s\"" % (recipe.name if recipe != null else recipe_id))
	for armor_id in found_armor:
		var piece := Catalog.armor(armor_id)
		parts.append((piece.name if piece != null else armor_id).to_lower() + " (no manequim)")
	return "Da masmorra para a despensa: " + ", ".join(parts) + "."


func go_home() -> void:
	if return_scene.is_empty():
		return
	get_tree().paused = false
	get_tree().change_scene_to_file(return_scene)


## O corpo some da vista; o que está na mão (a ferramenta da barra) fica preso
## à câmera, no canto de baixo à direita, e se mexe sozinho (HeldItem).
func _build_first_person_sword() -> void:
	if held == null:
		held = HeldItem.new()
		held.camera = follow_camera
		follow_camera.hand_anchor(0).add_child(held)
	# Com o escudo vestido a esquerda está ocupada.
	held.left_free = GameState.equipped_piece("shield") == null
	held.set_tool(explorer.tool)
	_show_left_hand()


## A mão esquerda livre some quando o que está na mão pede as duas.
func _show_left_hand() -> void:
	if is_instance_valid(_fp_left_hand):
		_fp_left_hand.visible = not held.uses_left()


func _swing_first_person_sword() -> void:
	if held != null:
		held.swing()


## O golpe chegou ao alvo: a mão reage e a vista dá um tranco.
func _on_explorer_struck(what: String) -> void:
	match what:
		"enemy":
			Sfx.play("acertou")
		"rock":
			Sfx.play_any("rocha", 2, -3.0)
		"hard":
			Sfx.play("rocha_dura", -3.0)
	if held != null:
		held.impact(what)
	# O tremor de acertar um inimigo vem da força do golpe (_on_enemy_hit).
	if what == "rock":
		follow_camera.kick(GameFeel.config.shake_rock)
	elif what == "hard":
		follow_camera.kick(GameFeel.config.shake_hard_rock)


## O escudo (se vestido) fica no canto de baixo à
## esquerda e sobe para a frente enquanto ele bloqueia.
const FP_SHIELD_REST := Vector3(-0.07, -0.03, 0.03)
const FP_SHIELD_UP := Vector3(0.06, 0.03, -0.04)
var _fp_shield: Node3D
## A mão esquerda: atrás do escudo ou, sem ele, livre no canto.
var _fp_left_hand: FirstPersonHand


func _build_first_person_shield() -> void:
	if _fp_left_hand != null:
		_fp_left_hand.queue_free()
	var anchor := follow_camera.hand_anchor(1)
	_fp_left_hand = FirstPersonHand.new(anchor, -1.0, FirstPersonHand.Pose.FIST)
	var piece := GameState.equipped_piece("shield")
	if piece == null:
		_fp_left_hand.set_pose(FirstPersonHand.Pose.OPEN)
		_fp_left_hand.scale = Vector3.ONE * HeldItem.MODEL_SCALE
		_fp_left_hand.position = WaiterHands.FREE[0] * Vector3(-1.0, 1.0, 1.0)
		_fp_left_hand.rotation_degrees = WaiterHands.FREE[1] * Vector3(1.0, -1.0, -1.0)
		anchor.add_child(_fp_left_hand)
		_show_left_hand()
		return
	_fp_shield = Node3D.new()
	_fp_shield.name = "FirstPersonShield"
	_fp_shield.position = FP_SHIELD_REST
	anchor.add_child(_fp_shield)
	# O emblema fica para o inimigo; daqui se vê o avesso, com a mão na alça.
	var shield := ArmorLook.make_shield(piece)
	shield.scale = Vector3.ONE * 0.3
	shield.position.z = -0.04
	shield.rotation_degrees = Vector3(0.0, 200.0, 0.0)
	_fp_shield.add_child(shield)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = ToolModels.LEATHER
	# A alça: a barra que a mão fecha e os dois apoios até o escudo.
	for part: Array in [[Vector3(0.016, 0.09, 0.016), Vector3.ZERO], [Vector3(0.016, 0.014, 0.045), Vector3(0.0, 0.045, -0.02)], [Vector3(0.016, 0.014, 0.045), Vector3(0.0, -0.045, -0.02)]]:
		var bar := BoxMesh.new()
		bar.size = part[0]
		bar.material = leather
		var piece_of_grip := MeshInstance3D.new()
		piece_of_grip.mesh = bar
		piece_of_grip.position = part[1]
		_fp_shield.add_child(piece_of_grip)
	_fp_left_hand.scale = Vector3.ONE * HeldItem.MODEL_SCALE
	_fp_shield.add_child(_fp_left_hand)


## Trocou de armadura pela tela de inventário: o explorador, os corações, a
## tocha (o bônus de tempo entra ou sai; o que já queimou não volta) e o
## escudo na mão.
func _on_armor_changed() -> void:
	explorer.refresh_armor()
	var burned := torch_time - torch_left
	torch_time = TORCH_TIME + float(explorer.stats["torch"])
	torch_left = clampf(torch_time - burned, 0.0, torch_time)
	hud.set_health(explorer.health, int(explorer.max_health))
	if _fp_shield != null:
		_fp_shield.queue_free()
		_fp_shield = null
	_build_first_person_sword()
	_build_first_person_shield()


func _update_first_person_shield() -> void:
	if _fp_shield == null:
		return
	var goal := FP_SHIELD_UP if explorer.blocking else FP_SHIELD_REST
	_fp_shield.position = _fp_shield.position.lerp(goal, 0.25)
