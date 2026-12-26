extends Node3D

const ASSET_DIR := "res://assets/kaykit_restaurant/"
const DUNGEON_DIR := DungeonTavern.DIR
const CUSTOMER_CHARACTER_DIR := "res://assets/kaykit_customers/characters/"
const CUSTOMER_ANIMATION_DIR := "res://assets/kaykit_customers/animations/"
const ROOM_SIZE := 16.0
const SHIFT_DURATION := 120.0
const INTERACTION_RANGE := 2.0
const MAX_QUEUE_SIZE := 3
## Chance de cada tamanho de grupo (1 a 4 pessoas) chegar.
const PARTY_SIZE_WEIGHTS: Array[float] = [0.3, 0.4, 0.15, 0.15]
const WAITER_CHARACTER := CUSTOMER_CHARACTER_DIR + "Knight.glb"
const WAITER_SCALE := 0.55
## Aumenta a comida além da proporção real para o jogador enxergá-la de
## longe. Vale para o balcão, a mão do atendente e a mesa.
const FOOD_DISPLAY_SCALE := 2.5
## O que está na mão aparece a esta escala no canto da tela.
const FP_ITEM_SCALE := 0.2
## O prato cresce menos que a comida para não tomar a mesa inteira.
const PLATE_DISPLAY_SCALE := 2.0
## Size of a table's dirty dishes (plate and leftovers) in the waiter's hand.
const DISHES_IN_HAND_SCALE := 0.5
## Game action name -> KayKit animation clip.
const WAITER_ANIMATIONS := {
	"idle": "Idle_A",
	"walk": "Walking_A",
	"run": "Running_A",
	"dash": "Dodge_Forward",
	"wash": "Interact",
	"pick_up": "PickUp",
	"interact": "Interact",
}

var player: CharacterBody3D
var waiter_animation_player: AnimationPlayer
var waiter_action_lock := 0.0
## The waiter's two hands, right first. Each hand carries one thing at a time:
## an order to deliver, a drink (Drink) or the dirty dishes from a table, which
## go to the sink.
## {"order": Order or null, "dishes": bool, "drink": String, "food": Node3D or null (what the hand shows)}.
var hands: Array[Dictionary] = []
## Pratos prontos esperando no balcão, lado a lado, do mais antigo ao mais
## novo. Cada um guarda o seu Order no meta "order".
var counter_foods: Array[Node3D] = []
var hud: Hud
var tables: Array[Table] = []
## The entrance is on the side wall near the front; the queue waits outside it,
## in the dungeon hall.
const ENTRANCE_Z := 3.0
## A lousa do cardápio fica na parede esquerda; o garçom a lê parado aqui.
const MENU_BOARD_SPOT := Vector3(1.0, 0.0, 9.6)
## O baú de melhorias, encostado na parede da frente; o garçom o abre daqui.
const UPGRADE_CHEST_SPOT := Vector3(6.0, 0.0, 1.6)
## Onde o garçom fica para descer à masmorra: na frente da boca de caverna,
## no morro da borda oeste do vilarejo, em frente à porta
## (DungeonTavern.cave_center(ENTRANCE_Z) fica em x = -10, z = 3,5).
const DUNGEON_CAVE_SPOT := Vector3(-8.6, 0.0, 3.5)
## Até onde o garçom anda lá fora, antes da floresta e do morro da caverna.
const HALL_EDGE := 0.8
const DUNGEON_SCENE := "res://dungeon.tscn"
## O manequim de armadura, na parede da frente, e onde o garçom fica para usá-lo.
const MANNEQUIN_SPOT := Vector3(13.0, 0.0, 1.6)
## A bancada de trabalho, do lado de fora, entre a porta e a caverna: onde o
## garçom fica para usar (a bancada fica logo atrás, de frente para o caminho).
const WORKBENCH_SPOT := Vector3(-4.6, 0.0, 6.4)
const WORKBENCH_CENTER := Vector3(-4.6, 0.0, 7.4)
## Posicionar mesas: quanto espaço fica entre o garçom e a borda da mesa que
## ele carrega, de quanto em quanto ela anda e quanto espaço livre ela deixa
## em volta (contando as cadeiras) para o garçom passar (ele tem 0,6 m de largura).
const PLACE_REACH := 0.8
const PLACE_SNAP := 0.25
const PLACE_GAP := 0.7
## Encostar na parede pode; atravessar não.
const PLACE_MIN := 0.1
## Depois de PLACE_MAX_Z fica o corredor do balcão, onde o garçom pega os pratos.
const PLACE_MAX_Z := 12.0
## Height of the pickup counter's top.
const COUNTER_TOP := 0.85
## Mesas e cadeiras do KayKit Dungeon são grandes para personagens deste
## tamanho; elas entram menores (o tampo fica em Table.TOP).
const CHAIR_SCALE := 0.8
const WATER_SHADER := preload("res://scripts/world/water.gdshader")
## Where the waiter stands to drop dirty dishes in the sink.
const SINK_SPOT := Vector3(13.9, 0.0, 12.6)
## Altura, acima da mesa, da ponta do balão que mostra o que ela precisa.
const TABLE_BUBBLE_HEIGHT := 2.0
## Quanto um grupo que acha a fila cheia espera por uma vaga antes de desistir.
const FULL_QUEUE_WAIT := 6.0
## A música anda um pouco mais depressa na hora do rush.
const MUSIC_BUSY := 1.07
## Os pratos prontos ficam enfileirados no balcão de retirada, centralizados nele.
const COUNTER_FOOD_CENTER := Vector3(ROOM_SIZE * 0.5, COUNTER_TOP + 0.05, 14.15)
const COUNTER_FOOD_SPACING := 0.85
## Where the waiter starts each shift, between the two rows of tables.
const WAITER_START := Vector3(ROOM_SIZE * 0.5, 0.0, 6.0)
## How close to the walls the waiter can walk (the door has no wall to stop him).
const WALL_CLEARANCE := 0.4
## How quickly the waiter reaches walking speed and stops again.
const WALK_EASE := 12.0
## Holding Shift runs this many times faster than walking.
const RUN_MULTIPLIER := 1.8
## Space: a short burst forward, then a pause before the next one.
const DASH_SPEED := 13.0
const DASH_TIME := 0.2
const DASH_COOLDOWN := 0.7
## Chopp: o garçom enche canecas no barril e as deixa prontas na ponta do
## balcão, de onde as pega para levar às mesas que pediram. O chá, quando a
## receita é conhecida, sai da chaleira ao lado e divide as mesmas vagas.
const KEG_SPOT := Vector3(2.1, 0.0, 13.4)
const KETTLE_SPOT := Vector3(3.42, 0.0, 13.4)
const MUG_RACK_SPOT := Vector3(4.9, 0.0, 12.6)
const MUG_RACK_START := Vector3(4.15, COUNTER_TOP, 14.15)
const MUG_RACK_SPACING := 0.45
const MAX_READY_CUPS := 4
## A ponta direita do balcão; do barril até ela, R devolve a bebida da mão.
const COUNTER_RIGHT_X := ROOM_SIZE * 0.5 + 4.0
const FILL_TIME := 1.0
## As canecas aparecem maiores que o natural, como os pratos.
const MUG_DISPLAY_SCALE := 1.6
const MUG_IN_HAND_SCALE := 1.2
## Sujeira: chance de um grupo deixar migalhas ao sair e o máximo de manchas
## no chão ao mesmo tempo. O garçom limpa a que está a CLEAN_RANGE dele.
const CRUMBS_CHANCE := 0.5
const MAX_MESSES := 8
const CLEAN_RANGE := 1.0
## Cada mancha perto de uma mesa: paciência gasta mais rápido e gorjeta menor.
const MESS_PATIENCE_RATE := 0.5
const MESS_TIP_CUT := 0.3
## Barulho: cada mesa com um grupo barulhento a NOISE_RANGE de uma mesa com
## um grupo silencioso faz o silencioso perder paciência NOISE_PATIENCE_RATE
## mais rápido. Com as mesas do primeiro dia, só as do lado contam.
const NOISE_RANGE := 4.5
const NOISE_PATIENCE_RATE := 0.5
## Velocidade do garçom em cima de uma poça.
const SPILL_SLOWDOWN := 0.55
## Seconds of washing for each hand that brings dirty dishes to the sink.
const WASH_TIME_PER_LOAD := 1.4
## O aperto na hora certa: a partir desta parte da tarefa, por estes segundos,
## E termina na hora. Só há uma chance por tarefa.
const TIMING_START := 0.4
const TIMING_WINDOW := 0.3
## Com menos tempo de turno que isso, a música vai acelerando até MUSIC_RUSH.
const RUSH_TIME := 30.0
const MUSIC_RUSH := 1.22
## Space a bubble keeps from the screen edges when its table is off screen.
const BUBBLE_EDGE_MARGIN := 70.0
## Height of the bottom panel with the hands, which bubbles stay above.
const BOTTOM_PANEL_HEIGHT := 140.0
var guest_queue := GuestQueue.new(MAX_QUEUE_SIZE, Vector3(-1.6, 0.0, ENTRANCE_Z))
## O cardápio do turno, montado do quadro do dia ao abrir o salão.
var menu := Menu.new()
var customer_animations: Dictionary = {}
## O grupo que o garçom está levando até uma mesa (ele anda atrás do
## garçom), ou null. Já saiu da fila, mas ainda gasta a paciência da fila.
var escorted: GuestGroup
var shift_time_left := SHIFT_DURATION
## O plano do dia deste turno. Fica aqui porque, no resumo, o GameState já está
## no dia seguinte.
var plan := GameState.day_plan
## Os segundos do turno em que os próximos grupos chegam.
var arrivals: Array[float] = []
## Quantos grupos ainda chegam antes do crítico (-1: ele não vem ou já veio).
var critic_in := -1
var critic: GuestGroup
var in_rush := false
## Porções do prato em alta já servidas.
var hot_served := 0
var cash := 0
var tips := 0
var served_groups := 0
var lost_groups := 0
var cleaned_tables := 0
var next_group_id := 1
var shift_finished := false
## Antes de abrir o salão o jogador monta o cardápio no quadro do dia; o
## relógio só começa quando ele abre.
var planning := true
var menu_panel: MenuPanel
var upgrade_panel: UpgradePanel
var armor_panel: ArmorPanel
var workbench_panel: WorkbenchPanel
## A tela de personagem e inventário (Tab).
var inventory_panel: InventoryPanel
## A escolha do nível da masmorra, na boca da caverna.
var level_panel: DungeonLevelPanel
## Os donos das propriedades na frente dos lugares, a conversa com eles e as
## cartas da história.
var town: Town
var town_panel: TownPanel
## Os lugares em que o jogador constrói (o terreno e a taverna) e o modo de construir.
var sites: Array[BuildSite] = []
var build: BuildMode
var letter_panel: LetterPanel
## As contas do dia que acabou, para o resumo.
var day_accounts: Dictionary = {}
## O boneco do garçom (veste a armadura escolhida no manequim).
var waiter_model: Node3D
## Para cada mesa (mesmo índice de `tables`), o nó com o tampo, a vela e as
## cadeiras: mover a mesa é mover esse nó.
var table_rigs: Array[Node3D] = []
## A mesa que o garçom está posicionando, ou vazio:
## {"rig": Node3D, "capacity": int, "index": int (-1 = mesa comprada),
##  "upgrade": UpgradeData ou null, "origin": Vector2, "valid": bool, "spot": Vector2}.
var placing: Dictionary = {}
## Largura do salão (x), que cresce com as ampliações; a profundidade (z) é
## sempre ROOM_SIZE.
var room_width := ROOM_SIZE
## O cenário (paredes, chão, decoração); é refeito quando o salão cresce.
var tavern_scene: DungeonTavern
var _placement_marker: MeshInstance3D
var _placement_material: StandardMaterial3D
## After the shift time runs out the restaurant closes: no new groups, the queue
## goes home, and the waiter finishes the tables that are already seated.
var closing := false
var closing_time := 0.0
var sent_home_groups := 0
## A nota (1 a 5) de cada grupo que saiu neste turno; a média vira as
## estrelas do dia (Reputation).
var shift_scores: Array[int] = []
var walk_speed := 4.0
var follow_camera: FollowCamera
var waiter_hands: WaiterHands
## A floresta e o rio, a leste do vilarejo.
var wilds: Wilds
## A barra de 1 a 9 e o que está na mão, antes de abrir o salão.
var belt: ToolBelt
var settings := GameSettings.new()
var pause_menu: PauseMenu
var dash_time_left := 0.0
var dash_cooldown := 0.0
var dash_direction := Vector3.ZERO
## While above zero the waiter is busy with a chore and can't move: washing
## dishes at the sink, filling a mug at the keg or scrubbing the floor.
var task_time_left := 0.0
var task_total := 0.0
## "wash", "fill", "brew" or "scrub".
var task_kind := ""
## A chance do aperto na hora certa desta tarefa ainda está valendo.
var task_chance := false
## E apertado no meio de uma tarefa, guardado para quando ela acabar.
var interact_buffered := false
## O combo de servir depressa.
var streak := ServingStreak.new()
var scrub_target: FloorMess
## Bebidas cheias na ponta do balcão, da primeira à última vaga.
var ready_cups: Array[Node3D] = []
var messes: Array[FloorMess] = []
var beers_served := 0
var teas_served := 0
## A chaleira do chá; só aparece quando a receita é conhecida.
var kettle: StaticBody3D
var messes_cleaned := 0
var sink_splash: CPUParticles3D
var _sink_water: ShaderMaterial
var _sink_foam: Node3D
var _steps := Sfx.Steps.new()
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	# Fontes, madeira e pergaminho em toda a interface (antes de montar o HUD).
	UiTheme.install()
	_setup_input()
	# Only the waiter is drawn between physics steps (see _build_player); the
	# rest of the scene moves in _process and must not be interpolated.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	room_width = GameState.room_width()
	tavern_scene = DungeonTavern.new(room_width, ROOM_SIZE, ENTRANCE_Z)
	add_child(tavern_scene)
	# O dia começa: a porta abre (quem volta da masmorra já a encontra aberta).
	tavern_scene.set_door_open(true, GameState.expedition_note.is_empty())
	_load_customer_animations()
	_build_tables()
	_build_service_counter()
	_build_player()
	_build_camera()
	_build_hud()
	_build_pause_menu()
	_build_tavern_panels()
	_build_wilds()
	_build_town()
	_build_sites()
	_arrive_from_dungeon()
	letter_panel.show_pending()
	_update_hud()
	_update_sound()


func _process(delta: float) -> void:
	_update_sound()
	_update_waiter_hands(delta)
	var free := not _panel_open() and task_time_left <= 0.0
	build.update()
	belt.update(delta, planning and placing.is_empty() and not build.is_active(), free)
	wilds.update(delta, planning and not _panel_open() and placing.is_empty() and not build.is_active())
	if shift_finished or planning:
		_update_hud()
		return

	if closing:
		closing_time += delta
	else:
		shift_time_left = maxf(shift_time_left - delta, 0.0)
		_update_arrivals()

	_count_lost(guest_queue.update(delta))
	_update_escorted(delta)
	for table in tables:
		table.patience_rate = (1.0 + MESS_PATIENCE_RATE * float(_messes_near(table))) * (1.0 + NOISE_PATIENCE_RATE * float(_noisy_neighbors(table)))
		table.update(delta)
	if not closing and shift_time_left <= 0.0:
		_start_closing()
	if closing and _service_done():
		shift_finished = true
		# O turno acabou: a porta fecha junto com o resumo.
		tavern_scene.set_door_open(false)
		Sfx.play("fim_do_turno")
		day_accounts = GameState.finish_day(cash, Reputation.day_stars(shift_scores))
	_update_hud()


func _update_waiter_hands(delta: float) -> void:
	if waiter_hands == null:
		return
	for index in range(hands.size()):
		var item: Variant = hands[index]["food"]
		waiter_hands.update_hand(index, item if is_instance_valid(item) else null, hands[index]["drink"] != Drink.NONE, delta)
	# Esfregando ou lavando, a mão direita vai e vem.
	if task_time_left > 0.0:
		waiter_hands.reach(0)


## Quem chega agora, pelo ritmo do dia. Com a fila cheia, o próximo espera um
## pouco por uma vaga antes de ir embora.
func _update_arrivals() -> void:
	var now := SHIFT_DURATION - shift_time_left
	var rush := Traffic.is_rush(plan, now / SHIFT_DURATION)
	if rush and not in_rush:
		Sfx.play("fechando", -6.0, 1.3)
		if hud != null:
			hud.flash("Hora do rush: lá vem mais gente!")
	in_rush = rush
	if arrivals.is_empty() or now < arrivals[0]:
		return
	if guest_queue.is_full() and now < arrivals[0] + FULL_QUEUE_WAIT:
		return
	arrivals.remove_at(0)
	_spawn_waiting_group()


func _traffic() -> Traffic:
	return Traffic.new(plan, GameState.rating(), GameState.reputation, tables.size(), GameState.extra_groups())


## O crítico saiu sem comer: a nota ruim dele também vale por várias.
func _lose_critic(score: int) -> void:
	if critic == null or critic.state != GuestGroup.State.GONE:
		return
	critic = null
	for _index in range(DayPlan.CRITIC_WEIGHT - 1):
		shift_scores.append(score)
	if hud != null:
		hud.flash("O crítico foi embora sem comer!")


## Grupos que desistiram: cada um conta como perdido e deixa a nota mais baixa.
func _count_lost(count: int) -> void:
	if count <= 0:
		return
	lost_groups += count
	Sfx.play("desistiu")
	if streak.lose():
		Sfx.play("combo_perdido")
	for _index in range(count):
		shift_scores.append(Reputation.GAVE_UP_SCORE)
	_lose_critic(Reputation.GAVE_UP_SCORE)


## Time is up: nobody new comes in and the queue goes home. The groups still
## waiting are not counted as lost, since the restaurant sent them away.
func _start_closing() -> void:
	closing = true
	closing_time = 0.0
	Sfx.play("fechando", -3.0)
	sent_home_groups = guest_queue.size()
	if escorted != null:
		# Quem o garçom levava para a mesa também vai para casa.
		escorted.leave()
		escorted = null
		sent_home_groups += 1
	for _index in range(sent_home_groups):
		shift_scores.append(Reputation.SENT_HOME_SCORE)
	guest_queue.clear()
	_lose_critic(Reputation.SENT_HOME_SCORE)


## The service is over when every table is free, the floor is clean and the
## waiter has no order or dishes left. A leftover drink does not hold the day.
func _service_done() -> bool:
	for table in tables:
		if table.state != Table.State.FREE:
			return false
	for hand in hands:
		if hand["order"] != null or hand["dishes"]:
			return false
	return messes.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if _panel_open() or build.is_active():
		return
	if not placing.is_empty():
		if key_event.is_action_pressed("interact"):
			_confirm_placement()
		elif key_event.is_action_pressed("build_cancel"):
			_cancel_placement()
		return
	if key_event.is_action_pressed("debug_mode"):
		var on := GameState.toggle_debug()
		_refresh_kettle()
		if hud != null:
			hud.flash("Modo debug ligado: tudo liberado e sem limite." if on else "Modo debug desligado.")
		return
	if key_event.is_action_pressed("start_day") and planning:
		_try_open_restaurant()
	elif key_event.is_action_pressed("build_mode") and planning:
		_start_building()
	elif key_event.is_action_pressed("interact"):
		_perform_interaction()
	elif key_event.is_action_pressed("dash"):
		_start_dash()
	elif key_event.is_action_pressed("select_next_group") and not shift_finished:
		guest_queue.select_next(_selected_group())
	elif key_event.is_action_pressed("restart_shift") and shift_finished:
		_restart_shift()
	elif key_event.is_action_pressed("drop_beer") and _can_return_drink():
		_return_drink()
	elif not planning:
		# Antes de abrir o salão, os números são da barra (ToolBelt).
		for slot in range(1, MAX_QUEUE_SIZE + 1):
			if key_event.is_action_pressed("select_group_%d" % slot) and not shift_finished:
				guest_queue.select_position(slot)
				return


func _physics_process(delta: float) -> void:
	if player == null:
		return

	# First person: W A S D walk relative to the camera (the mouse or the
	# arrow keys turn it), A/D strafe and the waiter looks where it looks.
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	if _panel_open():
		input = Vector2.ZERO
	var direction := Vector3.ZERO
	if follow_camera != null:
		direction = follow_camera.ground_right() * input.x + follow_camera.ground_forward() * input.y
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	if wilds != null and wilds.is_busy():
		direction = Vector3.ZERO
	if task_time_left > 0.0:
		# Busy with a chore: the waiter stays put until it is done.
		direction = Vector3.ZERO
		_update_task(delta)
	var moving := direction.length_squared() > 0.001
	if follow_camera != null and task_time_left <= 0.0 and dash_time_left <= 0.0:
		player.rotation.y = follow_camera.facing_yaw()
	var running := moving and Input.is_action_pressed("run")
	var speed := walk_speed * (RUN_MULTIPLIER if running else 1.0)
	if _on_spill():
		speed *= SPILL_SLOWDOWN

	dash_cooldown = maxf(dash_cooldown - delta, 0.0)
	if dash_time_left > 0.0:
		dash_time_left = maxf(dash_time_left - delta, 0.0)
		player.velocity.x = dash_direction.x * DASH_SPEED
		player.velocity.z = dash_direction.z * DASH_SPEED
	else:
		# Speeds up and slows down over a fraction of a second instead of snapping.
		var step := 1.0 - exp(-WALK_EASE * delta)
		player.velocity.x = lerpf(player.velocity.x, direction.x * speed, step)
		player.velocity.z = lerpf(player.velocity.z, direction.z * speed, step)
	var gait := "idle"
	if moving:
		gait = "run" if running else "walk"
	if task_time_left > 0.0:
		gait = "wash"
	if waiter_action_lock > 0.0:
		waiter_action_lock = maxf(waiter_action_lock - delta, 0.0)
		if waiter_action_lock <= 0.0:
			_set_waiter_animation(gait)
	else:
		_set_waiter_animation(gait)

	if not player.is_on_floor():
		player.velocity.y -= gravity * delta
	else:
		player.velocity.y = 0.0
	var before := player.global_position
	player.move_and_slide()
	_keep_player_in_room(before)
	if dash_time_left <= 0.0:
		var walked := Vector2(player.global_position.x - before.x, player.global_position.z - before.z).length()
		_steps.walk(walked if moving else 0.0, running, _ground_under_player())
	if not placing.is_empty():
		_update_placement()


## O chão que ele pisa, para o som dos passos.
func _ground_under_player() -> String:
	var spot := player.global_position
	var inside := spot.x > 0.0 and spot.x < room_width and spot.z > 0.0 and spot.z < ROOM_SIZE
	if not inside and not sites.is_empty() and sites[0].has_floor(spot):
		return "madeira"
	return "madeira" if inside else "terra"


## A música e o burburinho seguem o turno: mais baixos antes de abrir, o
## salão enchendo conforme as mesas, e a música correndo nos últimos segundos.
func _update_sound() -> void:
	var open := not planning and not shift_finished
	Sfx.music("musica_taverna", 0.0 if open else -6.0)
	var rush := 0.0
	if open and not closing:
		rush = clampf(1.0 - shift_time_left / RUSH_TIME, 0.0, 1.0)
	Sfx.music_speed(maxf(lerpf(1.0, MUSIC_RUSH, rush), MUSIC_BUSY if open and in_rush and not closing else 1.0))
	var people := 0
	if open:
		for table in tables:
			if table.group != null:
				people += table.group.size
	Sfx.crowd(float(people) / 10.0)


## As paredes da taverna param o garçom, e pela porta ele sai para o
## vilarejo e o lado de fora (Wilds); isto o segura antes da floresta fechada (e
## do morro da caverna, a oeste) e fora da água do rio. `before` é onde ele
## estava.
func _keep_player_in_room(before: Vector3) -> void:
	var spot := player.global_position
	var area := WildsMap.whole(room_width, ROOM_SIZE).grow(-HALL_EDGE)
	spot.x = clampf(spot.x, area.position.x, area.end.x)
	spot.z = clampf(spot.z, area.position.y, area.end.y)
	player.global_position = WildsMap.keep_dry(room_width, before, spot)


## As teclas padrão ficam em GameSettings.DEFAULT_KEYS, que a masmorra também usa.
func _setup_input() -> void:
	GameSettings.add_default_actions()


func _build_tables() -> void:
	for entry in GameState.table_layout:
		_add_table(Vector2(entry["x"], entry["z"]), int(entry["capacity"]))
	_build_menu_board()
	_build_upgrade_chest()
	_build_mannequin()
	_build_workbench()


## Uma mesa com as cadeiras dela, todas dentro de um nó na posição da mesa.
## As da montagem do salão e as compradas no baú passam por aqui.
func _add_table(spot: Vector2, capacity: int) -> Table:
	var index := tables.size()
	var rig := _make_table_rig(capacity)
	rig.name = "DiningTable_%02d" % (index + 1)
	rig.position = Vector3(spot.x, 0.0, spot.y)
	var table := Table.new(index, spot, capacity)
	table.group_gave_up.connect(_on_table_group_gave_up)
	table.group_left.connect(_on_table_group_left)
	table.order_ready.connect(_on_table_order_ready)
	tables.append(table)
	table_rigs.append(rig)
	return table


## O tampo, a vela e as cadeiras de uma mesa, em volta da origem do nó.
## Mesa quadrada com toalha (quatro lugares) ou mesinha simples (dois), do
## KayKit Dungeon Remastered.
func _make_table_rig(capacity: int) -> Node3D:
	var rig := Node3D.new()
	add_child(rig)
	var parts: Array[Node3D] = []
	if capacity >= 4:
		parts.append(_make_dungeon_static("table_medium_tablecloth", Vector3.ZERO, 0.0, Vector3(0.65, Table.TOP, 0.65)))
	else:
		parts.append(_make_dungeon_static("table_small", Vector3.ZERO, 0.0, Vector3(1.0, Table.TOP, 1.0)))
	parts.append(_add_chair(Vector3(0.0, 0.0, -1.05), 0.0))
	parts.append(_add_chair(Vector3(0.0, 0.0, 1.05), PI))
	if capacity >= 4:
		parts.append(_add_chair(Vector3(-1.05, 0.0, 0.0), PI * 0.5))
		parts.append(_add_chair(Vector3(1.05, 0.0, 0.0), -PI * 0.5))
	for part in parts:
		part.reparent(rig, false)
	DungeonTavern.add_table_candle(rig, Vector3(0.0, Table.TOP, 0.0), capacity >= 4)
	DungeonTavern.add_table_rug(rig, capacity >= 4, tables.size())
	return rig

func _add_chair(position: Vector3, yaw: float) -> StaticBody3D:
	# The KayKit Dungeon chair faces -X (backrest on +X); turned a quarter so
	# it faces +Z like the seats in GuestGroup.SEATS.
	return _make_dungeon_static("chair", position, yaw, Vector3.ONE * CHAIR_SCALE, PI * 0.5)


## The pickup counter is two long tavern tables end to end in front of the
## kitchen wall; a keg stands where the fridge was and a water barrel is the sink.
func _build_service_counter() -> void:
	for x in [ROOM_SIZE * 0.5 - 2.0, ROOM_SIZE * 0.5 + 2.0]:
		_make_dungeon_static("table_long", Vector3(x, 0.0, 14.4), PI * 0.5, Vector3(0.72, COUNTER_TOP, 1.0))
	DungeonTavern.add_table_candle(self, Vector3(ROOM_SIZE * 0.5 - 3.6, COUNTER_TOP, 14.6), false)
	_make_dungeon_static("keg_decorated", Vector3(2.1, 0.0, 14.6), PI, Vector3.ONE * 0.6)
	kettle = TeaCup.kettle()
	kettle.position = KETTLE_SPOT + Vector3(0.0, 0.0, 1.2)
	add_child(kettle)
	_refresh_kettle()
	_build_wash_tub(SINK_SPOT + Vector3(0.0, 0.0, 1.9))
	_make_dungeon_static("plate_stack", SINK_SPOT + Vector3(-1.1, 0.0, 1.9), 0.0, Vector3.ONE * 0.5)


## A chaleira aparece no salão com a receita do chá (ou no modo debug).
func _refresh_kettle() -> void:
	var known := GameState.knows(Drink.TEA_RECIPE)
	kettle.visible = known
	kettle.collision_layer = 1 if known else 0


## Quantas rodadas de chá ainda dá para prometer: as que a despensa faz e as
## prontas, menos as que as mesas já esperam.
func _teas_to_offer() -> int:
	if not GameState.knows(Drink.TEA_RECIPE):
		return 0
	return GameState.portions_available(Drink.tea()) - _teas_to_brew()


## Rodadas de chá pedidas que ainda não estão prontas (no balcão ou na mão);
## negativo se há chá sobrando.
func _teas_to_brew() -> int:
	var ready := _drinks_in_hand(Drink.TEA)
	for cup in ready_cups:
		if Drink.kind_of(cup) == Drink.TEA:
			ready += 1
	return _tables_waiting_for(Drink.TEA) - ready


func _tables_waiting_for(kind: String) -> int:
	var count := 0
	for table in tables:
		if table.waiting_for_drink() and table.wanted_drink == kind:
			count += 1
	return count


## A despensa para escolher os pratos, sem as ervas do chá já pedido.
func _pantry_for_dishes() -> Dictionary:
	var pantry := GameState.usable_pantry()
	var promised := _teas_to_brew()
	if promised <= 0:
		return pantry
	pantry = pantry.duplicate()
	for ingredient_id in Drink.tea().ingredients:
		pantry[ingredient_id] = int(pantry.get(ingredient_id, 0)) - promised * Drink.tea().ingredients[ingredient_id]
	return pantry


## The sink is an open wooden tub with iron hoops, full of water. While the
## waiter washes, soap foam floats on it and drops splash out.
func _build_wash_tub(spot: Vector3) -> void:
	var height := 0.72
	var radius := 0.6
	var body := StaticBody3D.new()
	body.name = "WashTub"
	body.position = spot
	add_child(body)
	var collider := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius + 0.05
	cylinder.height = height
	collider.shape = cylinder
	collider.position.y = height * 0.5
	body.add_child(collider)

	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("9a6640")
	wood.roughness = 0.9
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall := MeshInstance3D.new()
	var wall_mesh := CylinderMesh.new()
	wall_mesh.top_radius = radius
	wall_mesh.bottom_radius = radius * 0.88
	wall_mesh.height = height
	wall_mesh.radial_segments = 12
	wall_mesh.cap_top = false
	wall_mesh.material = wood
	wall.mesh = wall_mesh
	wall.position.y = height * 0.5
	body.add_child(wall)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("5d6168")
	iron.roughness = 0.5
	iron.metallic = 0.6
	for hoop_height in [0.16, height - 0.12]:
		var hoop := MeshInstance3D.new()
		var ring := TorusMesh.new()
		var hoop_radius := lerpf(radius * 0.88, radius, hoop_height / height)
		ring.inner_radius = hoop_radius - 0.01
		ring.outer_radius = hoop_radius + 0.045
		ring.rings = 12
		ring.ring_segments = 4
		ring.material = iron
		hoop.mesh = ring
		hoop.position.y = hoop_height
		body.add_child(hoop)
	var rim := MeshInstance3D.new()
	var rim_ring := TorusMesh.new()
	rim_ring.inner_radius = radius - 0.05
	rim_ring.outer_radius = radius + 0.03
	rim_ring.rings = 12
	rim_ring.ring_segments = 4
	var rim_wood := wood.duplicate() as StandardMaterial3D
	rim_wood.albedo_color = Color("7a4e30")
	rim_ring.material = rim_wood
	rim.mesh = rim_ring
	rim.position.y = height
	body.add_child(rim)

	var water := MeshInstance3D.new()
	water.name = "SinkWater"
	var surface := PlaneMesh.new()
	surface.size = Vector2.ONE * (radius - 0.03) * 2.0
	water.mesh = surface
	_sink_water = ShaderMaterial.new()
	_sink_water.shader = WATER_SHADER
	water.material_override = _sink_water
	water.position.y = height - 0.1
	body.add_child(water)

	# Espuma: alguns montinhos brancos que só aparecem enquanto ele lava.
	var foam_material := StandardMaterial3D.new()
	foam_material.albedo_color = Color("f4f8fb")
	foam_material.roughness = 0.8
	_sink_foam = Node3D.new()
	_sink_foam.name = "Foam"
	_sink_foam.position.y = water.position.y
	_sink_foam.visible = false
	body.add_child(_sink_foam)
	for index in range(6):
		var blob := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.09 + 0.03 * float(index % 3)
		ball.height = ball.radius * 1.2
		ball.radial_segments = 8
		ball.rings = 4
		ball.material = foam_material
		blob.mesh = ball
		var angle := TAU * float(index) / 6.0
		var distance := 0.18 + 0.12 * float(index % 2)
		blob.position = Vector3(cos(angle) * distance, 0.02, sin(angle) * distance)
		_sink_foam.add_child(blob)

	sink_splash = CPUParticles3D.new()
	sink_splash.name = "SinkSplash"
	sink_splash.position = Vector3(0.0, height, 0.0)
	sink_splash.emitting = false
	sink_splash.amount = 10
	sink_splash.lifetime = 0.5
	sink_splash.direction = Vector3.UP
	sink_splash.spread = 30.0
	sink_splash.initial_velocity_min = 1.4
	sink_splash.initial_velocity_max = 2.0
	sink_splash.gravity = Vector3(0.0, -9.8, 0.0)
	sink_splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sink_splash.emission_sphere_radius = 0.25
	var drop := SphereMesh.new()
	drop.radius = 0.045
	drop.height = 0.09
	drop.radial_segments = 6
	drop.rings = 3
	var drop_material := StandardMaterial3D.new()
	drop_material.albedo_color = Color("8fd3e3")
	drop.material = drop_material
	sink_splash.mesh = drop
	body.add_child(sink_splash)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Walkable_Test_Character"
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.position = WAITER_START
	add_child(player)

	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.3
	capsule_shape.height = 1.5
	var collider := CollisionShape3D.new()
	collider.position.y = 0.75
	collider.shape = capsule_shape
	player.add_child(collider)

	# The waiter is a KayKit Adventurers character (CC0) without helmet and cape,
	# animated with the same KayKit animation packs as the customers.
	var waiter_scene := load(WAITER_CHARACTER) as PackedScene
	if waiter_scene == null:
		push_error("Could not load the waiter character: " + WAITER_CHARACTER)
		return
	var waiter := waiter_scene.instantiate() as Node3D
	waiter.name = "Waiter"
	waiter.scale = Vector3.ONE * WAITER_SCALE
	player.add_child(waiter)
	waiter_model = waiter
	# A roupa: a armadura vestida no manequim, com o escudo nas costas.
	ArmorLook.apply(waiter, GameState.equipped_armor(), false)
	hands = []
	for _hand in range(2):
		hands.append({"order": null, "dishes": false, "drink": Drink.NONE, "food": null})
	waiter_animation_player = AnimationPlayer.new()
	waiter_animation_player.name = "WaiterAnimationPlayer"
	waiter_animation_player.root_node = NodePath("..")
	var library := AnimationLibrary.new()
	for clip_name in WAITER_ANIMATIONS.values():
		if customer_animations.has(clip_name):
			library.add_animation(clip_name, customer_animations[clip_name])
		else:
			push_warning("Waiter animation is missing: " + clip_name)
	waiter_animation_player.add_animation_library("", library)
	waiter.add_child(waiter_animation_player)
	_set_waiter_animation("idle")


func _set_waiter_animation(animation_name: String) -> void:
	if waiter_animation_player == null:
		return
	var selected_animation := String(WAITER_ANIMATIONS.get(animation_name, ""))
	if selected_animation.is_empty() or not waiter_animation_player.has_animation(selected_animation):
		return
	if waiter_animation_player.current_animation != selected_animation:
		waiter_animation_player.play(selected_animation)


func _play_waiter_action(animation_name: String) -> void:
	if waiter_animation_player == null:
		return
	_set_waiter_animation(animation_name)
	if waiter_animation_player.current_animation.is_empty():
		return
	var clip := waiter_animation_player.get_animation(waiter_animation_player.current_animation)
	if clip != null:
		waiter_action_lock = clip.length


func _build_camera() -> void:
	follow_camera = FollowCamera.new(player)
	follow_camera.name = "FollowCamera"
	add_child(follow_camera)
	waiter_hands = WaiterHands.new(follow_camera)
	add_child(waiter_hands)


func _build_hud() -> void:
	hud = Hud.new()
	hud.name = "Hud"
	add_child(hud)


## The Esc menu. It comes after the camera so every key action already exists
## when the settings record the default keys.
func _build_pause_menu() -> void:
	settings.capture_defaults_and_load()
	pause_menu = PauseMenu.new(settings)
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.camera_changed.connect(_apply_camera_settings)
	pause_menu.keys_changed.connect(func() -> void:
		if hud != null:
			hud.refresh_controls())
	_apply_camera_settings()
	if hud != null:
		hud.refresh_controls()


## A lousa do cardápio e o baú de melhorias: cada um abre o seu painel
## quando o garçom aperta E perto dele, antes de abrir o salão.
func _build_tavern_panels() -> void:
	menu_panel = MenuPanel.new()
	menu_panel.name = "MenuPanel"
	add_child(menu_panel)
	upgrade_panel = UpgradePanel.new()
	upgrade_panel.name = "UpgradePanel"
	add_child(upgrade_panel)
	upgrade_panel.place_requested.connect(_start_buying_table)
	upgrade_panel.bought.connect(_on_upgrade_bought)
	armor_panel = ArmorPanel.new()
	armor_panel.name = "ArmorPanel"
	add_child(armor_panel)
	armor_panel.changed.connect(_dress_waiter)
	workbench_panel = WorkbenchPanel.new()
	workbench_panel.name = "WorkbenchPanel"
	add_child(workbench_panel)
	workbench_panel.armor_crafted.connect(func(_piece: ArmorData) -> void: _dress_waiter())
	inventory_panel = InventoryPanel.new()
	inventory_panel.name = "InventoryPanel"
	inventory_panel.can_open = func() -> bool: return not _panel_open() and placing.is_empty() and not build.is_active()
	add_child(inventory_panel)
	inventory_panel.changed.connect(_dress_waiter)
	level_panel = DungeonLevelPanel.new()
	level_panel.name = "DungeonLevelPanel"
	add_child(level_panel)
	level_panel.level_chosen.connect(_descend)
	letter_panel = LetterPanel.new()
	letter_panel.name = "LetterPanel"
	add_child(letter_panel)
	town_panel = TownPanel.new()
	town_panel.name = "TownPanel"
	add_child(town_panel)
	town_panel.bought.connect(func(item: PropertyData) -> void:
		town.refresh()
		Sfx.play("moeda")
		if hud != null:
			hud.flash("%s agora é propriedade sua!" % item.name))
	town_panel.closed.connect(func() -> void: letter_panel.show_pending())


## O lado de fora; refeito quando o salão cresce, porque tudo anda para o lado.
func _build_wilds() -> void:
	if belt == null:
		belt = ToolBelt.new(player, follow_camera, hud, waiter_hands)
		add_child(belt)
	if wilds != null:
		remove_child(wilds)
		wilds.queue_free()
	wilds = Wilds.new(room_width, ROOM_SIZE)
	wilds.attach(belt)
	add_child(wilds)


## Os donos parados na cidade; refeitos quando o salão cresce, porque as casas
## da direita andam para o lado.
func _build_town() -> void:
	if town != null:
		remove_child(town)
		town.queue_free()
	town = Town.new(room_width, ROOM_SIZE)
	add_child(town)


## O terreno da cidade e o salão, com o que o jogador já construiu neles; refeitos
## quando o salão cresce.
func _build_sites() -> void:
	if build == null:
		build = BuildMode.new(player, follow_camera)
		add_child(build)
		build.check = _build_problem
		build.final_check = _build_path_problem
		build.said.connect(func(text: String) -> void:
			if hud != null:
				hud.flash(text))
	build.stop()
	for site in sites:
		remove_child(site)
		site.queue_free()
	sites.assign([
		BuildSite.new(BuildSite.LOT, BuildSite.lot_rect(ROOM_SIZE)),
		BuildSite.new(BuildSite.TAVERN, Rect2(0.0, 0.0, room_width, ROOM_SIZE)),
	])
	for site in sites:
		add_child(site)


## O lugar de construir em que o garçom está (dentro do salão ou ao lado do
## terreno), comprado ou não, ou null.
func _site_here() -> BuildSite:
	for site in sites:
		if site.distance_to(player.global_position) <= (0.0 if site.walled else 2.5):
			return site
	return null


func _start_building() -> void:
	var site := _site_here()
	var problem := ""
	if site == null:
		problem = "Só se constrói no seu terreno ou na sua taverna."
	elif not site.is_owned():
		problem = "A taverna ainda é do Barão: compre a escritura antes." if site.walled else "Este terreno ainda é do Tomé."
	if problem != "":
		if hud != null:
			hud.flash(problem)
		return
	build.start(site)


## O que a taverna proíbe além das regras da grade: mesas e móveis fixos, a frente
## da porta, do baú e dos outros lugares, e o corredor do balcão.
func _build_problem(site: BuildSite, piece: PieceData, entry: Dictionary) -> String:
	if not site.walled:
		return ""
	if piece.kind == PieceData.Kind.HANG or piece.kind == PieceData.Kind.RUG:
		return ""
	for area in BuildRules.blockers(piece, entry):
		if area.end.y > PLACE_MAX_Z + 0.3:
			return "Deixe livre o corredor do balcão."
		var reason := _keep_free_problem(area.grow(-0.05))
		if reason != "":
			return reason
		var center := Vector3(area.get_center().x, 0.6, area.get_center().y)
		if not _solid_hits(center, Vector3(area.size.x, 1.0, area.size.y), false).is_empty():
			return "Bate numa mesa ou num móvel."
	return ""


## Na taverna, a peça não pode cortar o caminho do garçom.
func _build_path_problem(site: BuildSite, piece: PieceData, entry: Dictionary) -> String:
	return _path_problem(BuildRules.blockers(piece, entry)) if site.walled else ""


const PATH_STEP := 0.25


## Os pontos do salão aonde o garçom chega a pé desde a porta, numa grade de
## PATH_STEP, com `extra` barrando além do que já existe.
func _walkable(extra: Array[Rect2]) -> Array[Vector2]:
	var seen := {Vector2i(roundi(1.0 / PATH_STEP), roundi(ENTRANCE_Z / PATH_STEP)): true}
	var queue: Array[Vector2i] = [seen.keys()[0]]
	var reached: Array[Vector2] = []
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		var spot := Vector2(cell) * PATH_STEP
		reached.append(spot)
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			var next := cell + step
			var there := Vector2(next) * PATH_STEP
			if seen.has(next) or there.x < 0.3 or there.y < 0.3 or there.x > room_width - 0.3 or there.y > ROOM_SIZE - 0.3:
				continue
			seen[next] = true
			if extra.any(func(area: Rect2) -> bool: return area.grow(0.27).has_point(there)):
				continue
			if _solid_hits(Vector3(there.x, 0.8, there.y), Vector3(0.54, 1.2, 0.54), true).is_empty():
				queue.append(next)
	return reached


## O lugar aonde o garçom deixaria de chegar com `extra` no salão, numa frase, ou "".
func _path_problem(extra: Array[Rect2]) -> String:
	var spots := {
		"ao balcão": Vector3(ROOM_SIZE * 0.5, 0.0, 12.6), "à pia": SINK_SPOT, "ao barril": KEG_SPOT,
		"ao baú": UPGRADE_CHEST_SPOT, "à lousa": MENU_BOARD_SPOT, "ao manequim": MANNEQUIN_SPOT,
	}
	for index in range(tables.size()):
		spots["a uma das mesas" + " ".repeat(index)] = tables[index].position_3d()
	var after := _walkable(extra)
	var before: Array[Vector2] = []
	for place: String in spots:
		var goal := Vector2(spots[place].x, spots[place].z)
		var near := func(spot: Vector2) -> bool: return spot.distance_to(goal) < INTERACTION_RANGE - 0.1
		if after.any(near):
			continue
		# Só conta se antes dava para chegar.
		if before.is_empty():
			before = _walkable([])
		if before.any(near):
			return "Assim o garçom não chega %s." % place.strip_edges()
	return ""


func _on_upgrade_bought(upgrade: UpgradeData) -> void:
	if upgrade.kind == UpgradeData.Kind.EXPANSION:
		_rebuild_room()


## O salão cresceu: troca o cenário por um com a parede da direita mais longe.
## As mesas, o balcão e a pia ficam onde estão.
func _rebuild_room() -> void:
	room_width = GameState.room_width()
	if tavern_scene != null:
		remove_child(tavern_scene)
		tavern_scene.queue_free()
	tavern_scene = DungeonTavern.new(room_width, ROOM_SIZE, ENTRANCE_Z)
	add_child(tavern_scene)
	tavern_scene.set_door_open(not shift_finished, false)
	_build_wilds()
	_build_town()
	_build_sites()


func _panel_open() -> bool:
	return (menu_panel != null and menu_panel.is_open()) or (upgrade_panel != null and upgrade_panel.is_open()) \
			or (armor_panel != null and armor_panel.is_open()) or (inventory_panel != null and inventory_panel.is_open()) \
			or (level_panel != null and level_panel.is_open()) or (workbench_panel != null and workbench_panel.is_open()) \
			or (town_panel != null and town_panel.is_open()) or (letter_panel != null and letter_panel.is_open()) \
			or (build != null and build.panel.is_open())


## A lousa na parede esquerda: um quadro escuro com moldura de madeira e
## riscos de giz no lugar dos pratos.
func _build_menu_board() -> void:
	var board := Node3D.new()
	board.name = "MenuBoard"
	board.position = Vector3(0.08, 1.55, MENU_BOARD_SPOT.z)
	board.rotation.y = PI * 0.5
	add_child(board)
	var pieces := [
		[Vector3(1.5, 1.1, 0.06), Vector3.ZERO, Color(0.42, 0.26, 0.15)],
		[Vector3(1.3, 0.9, 0.02), Vector3(0.0, 0.0, 0.035), Color(0.12, 0.2, 0.16)],
		[Vector3(0.9, 0.05, 0.01), Vector3(0.0, 0.22, 0.05), Color(0.9, 0.9, 0.85)],
		[Vector3(0.75, 0.05, 0.01), Vector3(-0.05, 0.0, 0.05), Color(0.9, 0.9, 0.85)],
		[Vector3(0.6, 0.05, 0.01), Vector3(-0.1, -0.22, 0.05), Color(0.9, 0.9, 0.85)],
	]
	for piece in pieces:
		var mesh_instance := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = piece[0]
		mesh_instance.mesh = mesh
		mesh_instance.position = piece[1]
		mesh_instance.material_override = _material(piece[2])
		board.add_child(mesh_instance)


## O baú de melhorias, encostado na parede da frente e virado para o salão.
func _build_upgrade_chest() -> void:
	var chest := _make_dungeon_static("chest", Vector3(UPGRADE_CHEST_SPOT.x, 0.0, 0.75), 0.0, Vector3.ONE * 0.6)
	chest.name = "UpgradeChest"


## O manequim de armadura: um boneco de madeira de braços abertos num poste,
## de frente para o salão. E abre o painel para vestir as peças achadas na
## masmorra.
func _build_mannequin() -> void:
	var stand := StaticBody3D.new()
	stand.name = "ArmorMannequin"
	stand.position = Vector3(MANNEQUIN_SPOT.x, 0.0, 0.6)
	add_child(stand)
	_add_collision_box(stand, Vector3(0.0, 0.8, 0.0), Vector3(0.9, 1.6, 0.5))
	var wood := _material(Color(0.62, 0.43, 0.26))
	var dark := _material(Color(0.36, 0.22, 0.12))
	var base := CylinderMesh.new()
	base.top_radius = 0.32
	base.bottom_radius = 0.38
	base.height = 0.1
	var base_instance := MeshInstance3D.new()
	base_instance.mesh = base
	base_instance.position.y = 0.05
	base_instance.material_override = dark
	stand.add_child(base_instance)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.04
	pole.bottom_radius = 0.05
	pole.height = 0.7
	var pole_instance := MeshInstance3D.new()
	pole_instance.mesh = pole
	pole_instance.position.y = 0.4
	pole_instance.material_override = dark
	stand.add_child(pole_instance)
	# O boneco é o mesmo do garçom, sem animação (de braços abertos) e todo
	# de madeira.
	var scene := load(WAITER_CHARACTER) as PackedScene
	if scene == null:
		return
	var dummy := scene.instantiate() as Node3D
	dummy.scale = Vector3.ONE * WAITER_SCALE
	dummy.position.y = 0.32
	stand.add_child(dummy)
	var empty: Array[ArmorData] = []
	ArmorLook.apply(dummy, empty, false)
	for mesh in dummy.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = wood
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 1.9, 0.9)
	lamp.light_color = DungeonTavern.CANDLE_COLOR
	lamp.light_energy = 0.8
	lamp.omni_range = 2.6
	stand.add_child(lamp)


## A bancada de trabalho lá fora: tampo grosso de madeira em quatro pernas,
## uma prateleira embaixo com pedras e carvão, um painel atrás com uma
## picareta e uma espada penduradas, uma bigorna pequena e um lampião.
func _build_workbench() -> void:
	var bench := StaticBody3D.new()
	bench.name = "Workbench"
	bench.position = WORKBENCH_CENTER
	add_child(bench)
	_add_collision_box(bench, Vector3(0.0, 0.6, 0.05), Vector3(2.1, 1.2, 1.0))
	var wood := VillageKit.surface_material("wood", Color("c49a6c"))
	var dark := VillageKit.surface_material("wood", Color("7a5638"))
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("4a4a50")
	iron.metallic = 0.5
	iron.roughness = 0.45
	var parts := [
		[Vector3(2.1, 0.12, 0.95), Vector3(0.0, 0.92, 0.0), wood],
		[Vector3(1.85, 0.06, 0.75), Vector3(0.0, 0.3, 0.0), dark],
		[Vector3(2.1, 1.05, 0.07), Vector3(0.0, 1.5, 0.44), dark],
		[Vector3(2.2, 0.08, 0.16), Vector3(0.0, 2.06, 0.42), wood],
	]
	for x in [-0.95, 0.95]:
		for z in [-0.38, 0.38]:
			parts.append([Vector3(0.12, 0.86, 0.12), Vector3(x, 0.43, z), dark])
		parts.append([Vector3(0.1, 1.2, 0.1), Vector3(x, 1.5, 0.44), wood])
	for part in parts:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.position = part[1]
		piece.material_override = part[2]
		bench.add_child(piece)
	# A bigorna pequena no canto do tampo.
	for anvil_part in [[Vector3(0.36, 0.12, 0.2), Vector3(-0.62, 1.04, -0.05)], [Vector3(0.18, 0.12, 0.14), Vector3(-0.62, 1.16, -0.05)], [Vector3(0.5, 0.1, 0.22), Vector3(-0.6, 1.27, -0.05)]]:
		var block := BoxMesh.new()
		block.size = anvil_part[0]
		var anvil := MeshInstance3D.new()
		anvil.mesh = block
		anvil.position = anvil_part[1]
		anvil.material_override = iron
		bench.add_child(anvil)
	# A picareta e a espada penduradas no painel, e uma picareta deitada no tampo.
	var hung_pick := ToolModels.pickaxe(ToolData.Look.IRON, Color("c9ced6"))
	hung_pick.position = Vector3(-0.45, 1.12, 0.38)
	hung_pick.rotation_degrees = Vector3(0.0, 0.0, -18.0)
	bench.add_child(hung_pick)
	var hung_sword := ToolModels.sword(ToolData.Look.IRON, Color("c9ced6"))
	hung_sword.position = Vector3(0.5, 1.12, 0.38)
	hung_sword.rotation_degrees = Vector3(0.0, 0.0, 12.0)
	bench.add_child(hung_sword)
	var lying := ToolModels.pickaxe(ToolData.Look.STONE, Color("a39380"))
	lying.position = Vector3(0.1, 1.0, -0.1)
	lying.rotation_degrees = Vector3(90.0, 0.0, 70.0)
	lying.scale = Vector3.ONE * 0.8
	bench.add_child(lying)
	# Pedras e carvão na prateleira de baixo.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in range(9):
		var lump := SphereMesh.new()
		lump.radius = rng.randf_range(0.07, 0.11)
		lump.height = lump.radius * 1.5
		lump.radial_segments = 6
		lump.rings = 3
		var stone := MeshInstance3D.new()
		stone.mesh = lump
		stone.position = Vector3(rng.randf_range(-0.8, 0.8), 0.38, rng.randf_range(-0.25, 0.25))
		stone.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0.0)
		stone.material_override = _material(Color("2b2726") if i % 3 == 0 else Color("a39380"))
		bench.add_child(stone)
	var lantern := OmniLight3D.new()
	lantern.position = Vector3(0.0, 2.3, -0.2)
	lantern.light_color = DungeonTavern.CANDLE_COLOR
	lantern.light_energy = 1.1
	lantern.omni_range = 4.0
	bench.add_child(lantern)
	LightFlicker.add(lantern, 0.08)
	var flame := MeshInstance3D.new()
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.06
	flame_mesh.height = 0.14
	flame.mesh = flame_mesh
	flame.position = Vector3(0.0, 2.16, 0.32)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("ffcf8a")
	glow.emission_enabled = true
	glow.emission = Color("ffa040")
	glow.emission_energy_multiplier = 3.0
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.material_override = glow
	bench.add_child(flame)


## Troca a roupa do garçom pela armadura vestida agora.
func _dress_waiter() -> void:
	if waiter_model != null:
		ArmorLook.apply(waiter_model, GameState.equipped_armor(), false)


## Desce à masmorra (quantas vezes quiser, antes de abrir o salão).
## E na boca da caverna: com mais de um nível liberado, abre a escolha; com
## um só, desce direto à Cripta rasa.
func _enter_dungeon() -> void:
	if DungeonLevels.unlocked_count() > 1:
		level_panel.open()
	else:
		_descend(1)


func _descend(level_id: int) -> void:
	DungeonLevels.chosen = level_id
	get_tree().change_scene_to_file(DUNGEON_SCENE)


## Voltando da masmorra: o garçom aparece na frente da boca de caverna e a
## taverna conta o que entrou na despensa.
func _arrive_from_dungeon() -> void:
	if GameState.expedition_note.is_empty():
		return
	player.position = DUNGEON_CAVE_SPOT + Vector3(1.0, 0.0, 0.0)
	player.reset_physics_interpolation()
	if follow_camera != null:
		follow_camera.snap()
	if hud != null:
		hud.flash(GameState.expedition_note)
	GameState.expedition_note = ""


## Enter antes do turno: abre o salão se o cardápio tem o que servir.
func _try_open_restaurant() -> void:
	var recipes := GameState.board_recipes()
	if recipes.is_empty():
		if hud != null:
			hud.flash("Escolha os pratos na lousa do cardápio antes de abrir.")
		return
	for recipe in recipes:
		if GameState.portions_available(recipe) > 0:
			_open_restaurant()
			return
	if hud != null:
		hud.flash("A despensa não dá nenhuma porção do cardápio. Compre ingredientes na lousa.")


## Monta o cardápio com os pratos do quadro e começa o relógio do turno.
func _open_restaurant() -> void:
	menu = Menu.from_board(GameState.board_recipes())
	if wilds.is_outside():
		# Da floresta à porta é longe: ele já começa o turno no salão.
		player.position = WAITER_START
		player.reset_physics_interpolation()
	planning = false
	arrivals = Traffic.arrival_times(plan, _traffic().groups_today(), SHIFT_DURATION)
	in_rush = false
	hot_served = 0
	critic = null
	critic_in = -1
	if plan.has_critic():
		# No meio do rush.
		var peak := (plan.rush_start + Traffic.RUSH_LENGTH * 0.5) * SHIFT_DURATION
		critic_in = arrivals.filter(func(time: float) -> bool: return time < peak).size()
	streak.reset()
	Sfx.play("abrir_salao", -2.0)


## As teclas que valem agora, para a dica no alto da tela.
func _hint_parts() -> Array:
	if _panel_open():
		return []
	if not placing.is_empty():
		# Onde a mesa não cabe, o aviso diz o porquê no lugar de "deixar".
		var place: Array = [GameSettings.key_text("interact"), "deixar a mesa aqui"]
		if not placing["valid"]:
			place = ["!", String(placing.get("problem", "A mesa não cabe aí."))]
		return [place, [GameSettings.key_text("build_cancel"), "cancelar"]]
	if build.is_active():
		return build.hints()
	if planning:
		if wilds.enabled:
			return wilds.hints()
		var parts: Array = [[GameSettings.key_text("start_day"), "abrir o salão"]]
		if player != null and _distance_to(DUNGEON_CAVE_SPOT) < INTERACTION_RANGE:
			parts.append([GameSettings.key_text("interact"), "descer à masmorra"])
		if player != null and _distance_to(MANNEQUIN_SPOT) < INTERACTION_RANGE:
			parts.append([GameSettings.key_text("interact"), "vestir a armadura"])
		if player != null and _distance_to(WORKBENCH_SPOT) < INTERACTION_RANGE:
			parts.append([GameSettings.key_text("interact"), "usar a bancada de trabalho"])
		var place := town.place_near(player.global_position, INTERACTION_RANGE) if player != null else ""
		if place != "":
			parts.append([GameSettings.key_text("interact"), "falar com %s" % Town.owner_name(place)])
		var site := _site_here() if player != null else null
		if site != null and site.is_owned():
			parts.append([GameSettings.key_text("build_mode"), "construir"])
		return parts
	return []


## Os pratos do cardápio com quantas porções a despensa ainda dá de cada um.
func _menu_stock() -> Array:
	var items := []
	for dish in menu.dishes:
		items.append([dish.icon, GameState.portions_available(dish), dish.id == plan.recipe_id])
	return items


func _apply_camera_settings() -> void:
	if follow_camera == null:
		return
	follow_camera.mouse_sensitivity = settings.mouse_sensitivity
	follow_camera.invert_y = settings.invert_y
	follow_camera.set_fov(settings.fov)


func _update_hud() -> void:
	if hud == null:
		return
	if shift_finished:
		var summary := {
			"vault": GameState.coins,
			"cash": cash,
			"tips": tips,
			"served": served_groups,
			"lost": lost_groups,
			"sent_home": sent_home_groups,
			"cleaned": cleaned_tables,
			"beers": beers_served,
			"teas": teas_served,
			"messes": messes_cleaned,
			"best_streak": streak.best,
			"closing_time": closing_time,
			"scores": shift_scores,
			"accounts": day_accounts,
		}
		if plan.recipe() != null:
			summary["hot_served"] = hot_served
			summary["hot_icon"] = plan.recipe().icon
		hud.show_day_note(null)
		hud.show_summary(summary)
		return
	hud.update_stats(shift_time_left, shift_time_left / SHIFT_DURATION, closing, closing_time, cash, tips, served_groups, lost_groups)
	hud.update_combo(streak.count, streak.bonus())
	hud.update_hands(_hand_icons())
	hud.update_menu_stock(_menu_stock())
	hud.set_hint(_hint_parts())
	var noted := planning and not _panel_open() and placing.is_empty() and not wilds.enabled and not build.is_active()
	var traffic := _traffic()
	hud.show_day_note(plan if noted else null, traffic.groups_today(), traffic.needs_tables())
	var camera := get_viewport().get_camera_3d()
	if camera == null or player == null:
		return
	var action := _get_available_action()
	_update_table_bubbles(camera, action.get("mesa"))
	_update_queue_bubbles(camera)
	# The waiter's head is the camera: the action shows a little below the
	# middle of the screen.
	var head := get_viewport().get_visible_rect().size * Vector2(0.5, 0.62)
	if task_time_left > 0.0:
		# Busy: the chore's icon over his head with how much is left.
		hud.show_action(head, null)
		var washing := hud.bubble("washing")
		var task_icon: Texture2D = {"wash": UiIcons.SINK, "fill": UiIcons.BEER, "brew": UiIcons.TEA, "scrub": UiIcons.MOP}.get(task_kind, UiIcons.SINK)
		washing.sweet = _timing_range() if task_chance else Vector2.ZERO
		washing.show_state(task_icon, null, 1.0 - task_time_left / maxf(task_total, 0.01))
		washing.visible = true
		washing.place_at(head)
	else:
		hud.hide_bubble("washing")
		if action.is_empty() and _can_return_drink():
			hud.show_action(head, Drink.icon(hands[_hand_with_drink()]["drink"]), false, "drop_beer")
		else:
			hud.show_action(head, action.get("icon"), action.get("kind") == "blocked")


## O ícone do que cada mão carrega (o prato ou a louça suja), ou null se ela está livre.
## Na ordem da tela: a mão esquerda (hands[1]) e a direita (hands[0]).
func _hand_icons() -> Array:
	var icons := []
	for hand in hands:
		var order: Order = hand["order"]
		if order != null:
			icons.append(order.dish.icon)
		elif hand["drink"] != Drink.NONE:
			icons.append(Drink.icon(hand["drink"]))
		elif hand["dishes"]:
			icons.append(UiIcons.DIRTY)
		else:
			icons.append(null)
	icons.reverse()
	return icons


## Um balão sobre cada mesa que precisa de algo; target é a mesa da ação
## que E faria agora, e o balão dela ganha contorno.
func _update_table_bubbles(camera: Camera3D, target: Variant) -> void:
	for table in tables:
		var key := "table_%d" % table.number()
		var icon: Texture2D = null
		var badge: Texture2D = null
		var progress := -1.0
		var patience := -1.0
		match table.state:
			Table.State.FREE:
				# Levando um grupo: as mesas livres em que ele cabe chamam.
				if escorted != null and table.fits(escorted):
					icon = UiIcons.PERSON
			Table.State.WAITING_TO_ORDER:
				icon = UiIcons.NOTEPAD
				if table.group.critic:
					badge = UiIcons.STAR
			Table.State.WAITING_FOR_FOOD:
				icon = table.order.dish.icon
				match table.order.state:
					Order.State.PREPARING:
						progress = 1.0 - table.order.prep_time_left / table.order.prep_total
					Order.State.READY:
						badge = UiIcons.CHECK
					Order.State.IN_HAND:
						badge = UiIcons.HAND
			Table.State.EATING:
				if table.waiting_for_drink():
					icon = Drink.icon(table.wanted_drink)
			Table.State.DIRTY:
				icon = UiIcons.DIRTY
		var drink_key := "drink_%d" % table.number()
		if icon == null:
			hud.hide_bubble(key)
			hud.hide_bubble(drink_key)
			continue
		if table.group != null and table.state in [Table.State.WAITING_TO_ORDER, Table.State.WAITING_FOR_FOOD]:
			patience = table.group.patience_fraction()
		var bubble := hud.bubble(key)
		bubble.highlighted = target == table
		bubble.show_state(icon, badge, progress, patience)
		bubble.visible = true
		var table_point := _bubble_point(camera, table.position_3d() + Vector3(0.0, TABLE_BUBBLE_HEIGHT, 0.0), bubble.size)
		bubble.place_at(table_point)
		# A rodada de bebida pedida aparece num balão menor ao lado.
		if table.waiting_for_drink():
			var drink_bubble := hud.bubble(drink_key)
			var in_hand := _hand_with_drink(table.wanted_drink) >= 0
			drink_bubble.highlighted = target == table and in_hand and _hand_holding(table.order) < 0
			drink_bubble.show_state(Drink.icon(table.wanted_drink), UiIcons.HAND if in_hand else null)
			drink_bubble.visible = true
			# Ao lado direito do balão da mesa; à esquerda quando ele está na borda.
			var side := bubble.size.x * 0.5 + drink_bubble.size.x * 0.5 + 4.0
			if table_point.x + side + drink_bubble.size.x * 0.5 > get_viewport().get_visible_rect().end.x - BUBBLE_EDGE_MARGIN:
				side = -side
			drink_bubble.place_at(table_point + Vector2(side, 0.0))
		else:
			hud.hide_bubble(drink_key)


## Onde desenhar o balão de algo no mundo. Com a câmera atrás do garçom,
## muita coisa fica fora da tela: aí o balão fica preso na borda, do lado
## em que a coisa está, e serve de seta.
func _bubble_point(camera: Camera3D, point: Vector3, bubble_size: Vector2) -> Vector2:
	var area := get_viewport().get_visible_rect()
	var screen: Vector2
	if camera.is_position_behind(point):
		# Atrás da câmera: vai para a borda de baixo, do lado certo.
		var local := camera.global_transform.affine_inverse() * point
		screen = Vector2(area.get_center().x + signf(local.x) * area.size.x, area.end.y)
	else:
		screen = camera.unproject_position(point)
	var half := bubble_size.x * 0.5
	var left := area.position.x + BUBBLE_EDGE_MARGIN + half
	var right := area.end.x - BUBBLE_EDGE_MARGIN - half
	var top := area.position.y + Hud.TOP_BAR_HEIGHT + bubble_size.y + 10.0
	var bottom := area.end.y - BOTTOM_PANEL_HEIGHT
	if left > right or top > bottom:
		return screen
	return Vector2(clampf(screen.x, left, right), clampf(screen.y, top, bottom))


## Sobre cada grupo da fila: um bonequinho por pessoa, a posição, a
## paciência e um X quando nenhuma mesa livre comporta o grupo. O grupo que E
## vai acomodar fica destacado.
func _update_queue_bubbles(camera: Camera3D) -> void:
	var keep: Array[String] = []
	var selected := _selected_group()
	for group in guest_queue.groups():
		var point: Variant = group.marker_position()
		if point == null:
			continue
		var key := "group_%d" % group.id
		keep.append(key)
		var badge: Texture2D = UiIcons.LOST if _find_table_for(group) == null else (UiIcons.STAR if group.critic else null)
		var bubble := hud.bubble(key)
		bubble.show_group(group.size, guest_queue.position_of(group), group.patience_fraction(), group == selected, badge)
		bubble.visible = true
		bubble.place_at(_bubble_point(camera, point, bubble.size))
	# O grupo que anda atrás do garçom também mostra a paciência (sem posição).
	if escorted != null and escorted.marker_position() != null:
		var key := "group_%d" % escorted.id
		keep.append(key)
		var bubble := hud.bubble(key)
		bubble.show_group(escorted.size, 0, escorted.patience_fraction(), true, UiIcons.STAR if escorted.critic else null)
		bubble.visible = true
		bubble.place_at(_bubble_point(camera, escorted.marker_position(), bubble.size))
	hud.prune_bubbles("group_", keep)


func _free_hand() -> int:
	for index in range(hands.size()):
		if hands[index]["order"] == null and not hands[index]["dishes"] and hands[index]["drink"] == Drink.NONE:
			return index
	return -1


## Quantas mãos levam bebida (de um tipo, ou qualquer uma).
func _drinks_in_hand(kind := Drink.NONE) -> int:
	var count := 0
	for hand in hands:
		if hand["drink"] != Drink.NONE and (kind == Drink.NONE or hand["drink"] == kind):
			count += 1
	return count


## A primeira mão com bebida (de um tipo, ou qualquer uma), ou -1.
func _hand_with_drink(kind := Drink.NONE) -> int:
	for index in range(hands.size()):
		if hands[index]["drink"] != Drink.NONE and (kind == Drink.NONE or hands[index]["drink"] == kind):
			return index
	return -1


func _hands_with_dishes() -> int:
	var count := 0
	for hand in hands:
		if hand["dishes"]:
			count += 1
	return count


func _hand_holding(order: Order) -> int:
	if order == null:
		return -1
	for index in range(hands.size()):
		if hands[index]["order"] == order:
			return index
	return -1


func _get_available_action() -> Dictionary:
	if shift_finished or player == null or _panel_open():
		return {}
	if not placing.is_empty():
		return {"kind": "place", "icon": UiIcons.HAMMER} if placing["valid"] else {"kind": "blocked", "icon": UiIcons.HAMMER}
	if build.is_active():
		return build.action()
	if wilds != null and wilds.enabled:
		return wilds.action()
	var best_action: Dictionary = {}
	var best_distance := INTERACTION_RANGE

	if planning:
		# Antes de abrir o salão: a lousa do cardápio, o baú de melhorias e
		# as mesas, que o garçom pode mudar de lugar.
		var board_distance := _distance_to(MENU_BOARD_SPOT)
		if board_distance < best_distance:
			best_distance = board_distance
			best_action = {"kind": "menu_board", "icon": UiIcons.NOTEPAD}
		var chest_distance := _distance_to(UPGRADE_CHEST_SPOT)
		if chest_distance < best_distance:
			best_distance = chest_distance
			best_action = {"kind": "upgrades", "icon": UiIcons.HAMMER}
		var mannequin_distance := _distance_to(MANNEQUIN_SPOT)
		if mannequin_distance < best_distance:
			best_distance = mannequin_distance
			best_action = {"kind": "armor", "icon": UiIcons.MANNEQUIN}
		var bench_distance := _distance_to(WORKBENCH_SPOT)
		if bench_distance < best_distance:
			best_distance = bench_distance
			best_action = {"kind": "workbench", "icon": UiIcons.HAMMER}
		var cave_distance := _distance_to(DUNGEON_CAVE_SPOT)
		if cave_distance < best_distance:
			best_distance = cave_distance
			best_action = {"kind": "dungeon", "icon": UiIcons.STAIRS}
		var place := town.place_near(player.global_position, best_distance)
		if place != "":
			best_distance = _distance_to(town.talk_spot(place))
			best_action = {"kind": "talk", "place": place, "icon": UiIcons.PERSON}
		for table in tables:
			var move_distance := _distance_to(table.position_3d())
			if move_distance < best_distance:
				best_distance = move_distance
				best_action = {"kind": "move_table", "mesa": table, "icon": UiIcons.HAMMER}

	var queue_distance := _distance_to(Vector3(0.8, 0.0, ENTRANCE_Z))
	if escorted != null:
		# Levando um grupo: perto da porta, E o devolve ao começo da fila.
		if queue_distance < best_distance:
			best_distance = queue_distance
			best_action = {"kind": "return_group", "icon": UiIcons.PERSON}
		# Perto de uma mesa livre, E o senta ali; se ele não cabe, fica bloqueado.
		for table in tables:
			if not table.is_free():
				continue
			var free_distance := _distance_to(table.position_3d())
			if free_distance < best_distance:
				best_distance = free_distance
				if table.fits(escorted):
					best_action = {"kind": "seat_here", "mesa": table, "icon": UiIcons.PERSON}
				else:
					best_action = {"kind": "blocked", "mesa": table, "icon": UiIcons.PERSON}
	else:
		var selected_group := _selected_group()
		if selected_group != null and queue_distance < best_distance:
			best_distance = queue_distance
			if _find_table_for(selected_group) != null:
				best_action = {"kind": "lead", "grupo": selected_group, "icon": UiIcons.PERSON}
			else:
				# O grupo escolhido não cabe em nenhuma mesa livre: Q troca de grupo.
				best_action = {"kind": "blocked", "icon": UiIcons.PERSON}

	# O barril: enche uma caneca enquanto houver vaga no balcão (contando as
	# que estão na mão, para que sempre dê para devolvê-las).
	if ready_cups.size() + _drinks_in_hand() < MAX_READY_CUPS:
		var keg_distance := _distance_to(KEG_SPOT)
		if keg_distance < best_distance:
			best_distance = keg_distance
			if _free_hand() >= 0:
				best_action = {"kind": "fill", "icon": UiIcons.KEG}
			else:
				best_action = {"kind": "blocked", "icon": UiIcons.KEG}
		# A chaleira: uma rodada de chá, se há ervas.
		var kettle_distance := _distance_to(KETTLE_SPOT)
		if kettle.visible and kettle_distance < best_distance:
			best_distance = kettle_distance
			if _free_hand() >= 0 and GameState.portions_available(Drink.tea()) > 0:
				best_action = {"kind": "brew", "icon": UiIcons.KETTLE}
			else:
				best_action = {"kind": "blocked", "icon": UiIcons.KETTLE}

	# As bebidas prontas: E pega uma (R devolve, ver _can_return_drink).
	var rack_distance := _distance_to(MUG_RACK_SPOT)
	if rack_distance < best_distance and not ready_cups.is_empty() and _free_hand() >= 0:
		best_distance = rack_distance
		best_action = {"kind": "take_drink", "icon": Drink.icon(Drink.kind_of(ready_cups[_next_cup()]))}

	if _hands_with_dishes() > 0:
		var sink_distance := _distance_to(SINK_SPOT)
		if sink_distance < best_distance:
			best_distance = sink_distance
			best_action = {"kind": "sink", "icon": UiIcons.SINK}

	if _free_hand() >= 0:
		var ready_table := _find_ready_table()
		if ready_table != null:
			var counter_distance := _distance_to(Vector3(ROOM_SIZE * 0.5, 0.0, 12.6))
			if counter_distance < best_distance:
				best_distance = counter_distance
				best_action = {"kind": "pickup", "mesa": ready_table, "icon": ready_table.order.dish.icon}

	for table in tables:
		var icon: Texture2D = null
		match table.state:
			Table.State.WAITING_TO_ORDER:
				icon = UiIcons.NOTEPAD
			Table.State.WAITING_FOR_FOOD:
				if _hand_holding(table.order) >= 0:
					icon = table.order.dish.icon
			Table.State.DIRTY:
				icon = UiIcons.DIRTY
		if icon == null and table.waiting_for_drink() and _hand_with_drink(table.wanted_drink) >= 0:
			icon = Drink.icon(table.wanted_drink)
		if icon == null:
			continue
		var table_distance := _distance_to(table.position_3d())
		if table_distance < best_distance:
			best_distance = table_distance
			if table.state == Table.State.DIRTY and _free_hand() < 0:
				# Mãos cheias: entregue um pedido ou deixe a louça na pia antes.
				best_action = {"kind": "blocked", "mesa": table, "icon": UiIcons.DIRTY}
			else:
				best_action = {"kind": "table", "mesa": table, "icon": icon}

	# Sujeira no chão: só quando o garçom está em cima dela.
	var mess := _nearest_mess()
	if mess != null:
		var mess_distance := mess.ground_distance_to(player.global_position)
		if mess_distance < CLEAN_RANGE and mess_distance < best_distance:
			best_distance = mess_distance
			if _free_hand() >= 0:
				best_action = {"kind": "scrub", "mess": mess, "icon": UiIcons.MOP}
			else:
				best_action = {"kind": "blocked", "icon": UiIcons.MOP}
	return best_action


func _distance_to(point: Vector3) -> float:
	return Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(point.x, point.z))


## A menor mesa livre em que o grupo cabe, para guardar as grandes para grupos grandes.
func _find_table_for(group: GuestGroup) -> Table:
	var best: Table = null
	for table in tables:
		if table.fits(group) and (best == null or table.capacity < best.capacity):
			best = table
	return best


## O primeiro grupo da fila que cabe numa mesa livre.
func _next_seatable_group() -> GuestGroup:
	return guest_queue.first_that(func(group: GuestGroup) -> bool: return _find_table_for(group) != null)


## O grupo que E vai acomodar: o que o jogador escolheu ou, se ele não
## escolheu nenhum, o primeiro que cabe numa mesa livre (ou o primeiro da fila).
func _selected_group() -> GuestGroup:
	if guest_queue.selected != null:
		return guest_queue.selected
	var seatable := _next_seatable_group()
	if seatable != null:
		return seatable
	return guest_queue.first_that(func(_group: GuestGroup) -> bool: return true)


func _find_ready_table() -> Table:
	for table in tables:
		if table.has_ready_order():
			return table
	return null


func _perform_interaction() -> void:
	if task_time_left > 0.0:
		_press_during_task()
		return
	if wilds != null and wilds.enabled:
		wilds.interact()
		return
	var action := _get_available_action()
	if action.is_empty():
		return
	match String(action["kind"]):
		"lead":
			_lead_group(action["grupo"])
		"seat_here":
			_seat_escorted(action["mesa"])
		"return_group":
			_return_escorted()
		"pickup":
			_pick_up_order(action["mesa"])
		"sink":
			_start_washing()
		"fill":
			_start_task("fill", FILL_TIME, KEG_SPOT + Vector3(0.0, 0.0, 1.2))
			Sfx.start_chore("encher")
		"brew":
			_start_task("brew", Drink.tea().prep_time, KETTLE_SPOT + Vector3(0.0, 0.0, 1.2))
			Sfx.start_chore("encher")
		"take_drink":
			_take_drink()
		"scrub":
			scrub_target = action["mess"]
			_start_task("scrub", FloorMess.SCRUB_TIME, scrub_target.global_position)
			Sfx.start_chore("esfregar")
		"table":
			_interact_with_table(action["mesa"])
		"menu_board":
			menu_panel.open()
		"upgrades":
			upgrade_panel.open()
		"armor":
			armor_panel.open()
		"workbench":
			workbench_panel.open()
		"talk":
			town_panel.talk(String(action["place"]))
		"move_table":
			_start_moving_table(action["mesa"])
		"dungeon":
			_enter_dungeon()
		"blocked":
			if action.get("icon") == UiIcons.STAIRS:
				_enter_dungeon()


## E na fila: o grupo sai da fila e passa a andar atrás do garçom até a
## mesa que o jogador escolher.
func _lead_group(group: GuestGroup) -> void:
	if group == null or escorted != null or guest_queue.position_of(group) == 0:
		return
	guest_queue.admit(group)
	escorted = group
	Sfx.play("pegar", -8.0, 0.8)


## E numa mesa livre em que o grupo levado cabe: ele senta ali.
func _seat_escorted(table: Table) -> void:
	if escorted == null or table == null or not table.fits(escorted):
		return
	var group := escorted
	escorted = null
	group.sit_at(self, table.position_3d())
	table.seat(group)
	Sfx.play("sentar", -3.0)


## E na porta com o grupo atrás: ele volta para o começo da fila.
func _return_escorted() -> void:
	if escorted == null:
		return
	var group := escorted
	escorted = null
	group.play_animation("Idle_A")
	guest_queue.return_to_front(group)


## O grupo levado anda atrás do garçom e gasta a paciência da fila; se ela
## acaba no caminho, ele some em poeira e conta como perdido.
func _update_escorted(delta: float) -> void:
	if escorted == null:
		return
	if escorted.consume_patience(delta):
		escorted.leave(true)
		escorted = null
		_count_lost(1)
		return
	escorted.follow(player.global_position, delta)


## Quantas mesas com grupo barulhento ficam perto desta, se ela tem um grupo
## silencioso; um grupo barulhento não se incomoda com barulho.
func _noisy_neighbors(table: Table) -> int:
	if table.group == null or table.group.is_noisy():
		return 0
	var count := 0
	for other in tables:
		if other == table or other.group == null or not other.group.is_noisy():
			continue
		if other.position.distance_to(table.position) < NOISE_RANGE and not BuildRules.wall_between(GameState.building(BuildSite.TAVERN), other.position, table.position):
			count += 1
	return count


func _pick_up_order(table: Table) -> void:
	var hand := _free_hand()
	if table == null or hand < 0:
		return
	if not table.has_ready_order():
		return
	hands[hand]["order"] = table.order
	_play_waiter_action("pick_up")
	Sfx.play("pegar", -3.0)
	_move_counter_food_to_hand(hand, table.order)
	table.pick_up_order()
	_refresh_counter_food()


func _interact_with_table(table: Table) -> void:
	match table.state:
		Table.State.WAITING_TO_ORDER:
			var portions := table.group.size
			var chosen := menu.choose_for(table.group.profile, portions, _pantry_for_dishes(), plan)
			if chosen == null or not GameState.consume(chosen, portions):
				# Tudo que o grupo poderia pedir esgotou.
				table.turn_away()
				if hud != null:
					hud.flash("Faltam ingredientes para este grupo.")
				return
			var drink := OrderOdds.new(menu, plan).choose_drink(table.group.profile, _teas_to_offer() > 0)
			table.take_order(chosen, drink)
			table.order.unit_price = plan.price_of(chosen)
			Sfx.play("anotar")
			waiter_hands.reach(0)
		Table.State.WAITING_FOR_FOOD:
			var hand := _hand_holding(table.order)
			if hand < 0:
				_serve_drink(table)
				return
			var dish := table.order.dish
			var bill := table.order.total_price()
			var meal := _create_table_meal(table.position)
			_play_waiter_action("interact")
			_deliver_held_food(hand, meal, table.position, dish)
			var had_streak := streak.count > 1
			var fast := streak.serve(table.group.patience_fraction())
			var tip := table.serve(meal, _tip_factor(table) * (1.0 + streak.bonus()))
			Sfx.play("servir")
			Sfx.play("moeda", -3.0)
			if streak.count > 1:
				# Cada prato do combo soa um tom acima do anterior.
				Sfx.play("combo", -5.0, pow(2.0, float(mini(streak.count, 6) - 2) * 2.0 / 12.0), 0.0)
			elif had_streak and not fast:
				Sfx.play("combo_perdido", -4.0)
			cash += bill + tip
			tips += tip
			served_groups += 1
			if dish.id == plan.recipe_id:
				hot_served += table.order.portions
			var camera := get_viewport().get_camera_3d()
			if hud != null and camera != null:
				hud.pop_money(camera.unproject_position(table.position_3d() + Vector3(0.0, TABLE_BUBBLE_HEIGHT, 0.0)), bill, tip, streak.count)
		Table.State.EATING:
			_serve_drink(table)
		Table.State.DIRTY:
			var hand := _free_hand()
			if hand < 0:
				return
			# The dirty plate leaves the table in the waiter's free hand,
			# with the empty mug or cup if the group had a drink.
			var dishes := table.meal_visual
			table.meal_visual = null
			var mug := table.drink_visual
			table.drink_visual = null
			if mug != null and is_instance_valid(mug):
				if dishes != null and is_instance_valid(dishes):
					mug.reparent(dishes, true)
				else:
					mug.queue_free()
			table.clear()
			cleaned_tables += 1
			hands[hand]["dishes"] = true
			_play_waiter_action("pick_up")
			Sfx.play("pegar", -2.0, 0.85)
			if dishes != null and is_instance_valid(dishes):
				# The plate sits at table height inside the meal; bring it down to the hand.
				for part in dishes.get_children():
					if part is Node3D:
						part.position.y -= Table.TOP
				_put_in_hand(hand, dishes, DISHES_IN_HAND_SCALE)


func _on_table_group_gave_up(table: Table) -> void:
	_count_lost(1)
	# Quem desiste esperando a comida deixa o pedido para trás.
	var hand := _hand_holding(table.order)
	if hand >= 0:
		_empty_hand(hand)
	_refresh_counter_food()


func _on_table_order_ready(_table: Table) -> void:
	Sfx.play_at("prato_pronto", COUNTER_FOOD_CENTER, 2.0)
	_refresh_counter_food()


func _create_table_meal(spot: Vector2) -> Node3D:
	var meal := Node3D.new()
	meal.name = "ServedMeal"
	meal.position = Vector3(spot.x, 0.0, spot.y)
	add_child(meal)
	var plate := _add_model(meal, "plate", Vector3(0.0, Table.TOP, 0.0), Vector3.ONE * 0.48 * PLATE_DISPLAY_SCALE)
	plate.name = Leftovers.PLATE_NODE
	return meal


## Larga o que a mão carrega, sem entregar (o grupo foi embora, a louça
## foi para a pia ou o turno recomeçou).
func _empty_hand(hand: int) -> void:
	var food: Node3D = hands[hand]["food"]
	if food != null and is_instance_valid(food):
		food.queue_free()
	hands[hand]["food"] = null
	hands[hand]["order"] = null
	hands[hand]["dishes"] = false
	hands[hand]["drink"] = Drink.NONE


## Space: a quick burst toward where the waiter is walking, or where he
## faces when standing still. Not while washing or in the middle of serving.
func _start_dash() -> void:
	if shift_finished or player == null or dash_cooldown > 0.0 or task_time_left > 0.0 or waiter_action_lock > 0.0:
		return
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var direction := Vector3.ZERO
	if follow_camera != null:
		direction = follow_camera.ground_right() * input.x + follow_camera.ground_forward() * input.y
	if direction.length_squared() < 0.01:
		direction = Vector3(sin(player.rotation.y), 0.0, cos(player.rotation.y))
	dash_direction = direction.normalized()
	player.rotation.y = atan2(dash_direction.x, dash_direction.z)
	# Dash com bebida na mão derrama: ela se perde e fica uma poça.
	var drink_hand := _hand_with_drink()
	if drink_hand >= 0:
		_empty_hand(drink_hand)
		_spawn_mess(player.global_position + dash_direction * 0.6, FloorMess.Kind.SPILL)
		Sfx.play("derramar")
	dash_time_left = DASH_TIME
	dash_cooldown = DASH_TIME + DASH_COOLDOWN
	_play_waiter_action("dash")
	Sfx.play("dash", -4.0)
	waiter_action_lock = minf(waiter_action_lock, DASH_TIME + 0.15)


## The dirty dishes go into the tub and the waiter washes them for a while,
## longer when both hands bring dishes.
func _start_washing() -> void:
	var loads := _hands_with_dishes()
	if loads <= 0:
		return
	_start_task("wash", WASH_TIME_PER_LOAD * float(loads), SINK_SPOT + Vector3(0.0, 0.0, 1.9))
	Sfx.start_chore("lavar")
	if sink_splash != null:
		sink_splash.emitting = true
	if _sink_foam != null:
		_sink_foam.visible = true
	if _sink_water != null:
		_sink_water.set_shader_parameter("agitation", 1.0)


## Starts a chore that keeps the waiter in place, facing `look_at`.
func _start_task(kind: String, duration: float, look_at_point: Vector3) -> void:
	task_kind = kind
	task_total = duration
	task_time_left = duration
	task_chance = true
	interact_buffered = false
	dash_time_left = 0.0
	player.velocity = Vector3.ZERO
	var facing := look_at_point - player.global_position
	if Vector2(facing.x, facing.z).length_squared() > 0.01:
		player.rotation.y = atan2(facing.x, facing.z)


## Quando, na tarefa de agora, o aperto conta como na hora certa: começo e
## fim, de 0 a 1.
func _timing_range() -> Vector2:
	return Vector2(TIMING_START, minf(TIMING_START + TIMING_WINDOW / maxf(task_total, 0.01), 1.0))


## E no meio de uma tarefa: na hora certa ela termina já; fora dela, a chance
## se perde e o aperto fica guardado para a próxima ação.
func _press_during_task() -> void:
	var done := 1.0 - task_time_left / maxf(task_total, 0.01)
	var timing := _timing_range()
	if task_chance and done >= timing.x and done <= timing.y:
		task_chance = false
		Sfx.play("perfeito")
		_update_task(task_time_left)
		return
	task_chance = false
	interact_buffered = true


func _update_task(delta: float) -> void:
	task_time_left = maxf(task_time_left - delta, 0.0)
	# Interact is a short gesture: repeat it so he keeps scrubbing.
	if waiter_animation_player != null and not waiter_animation_player.is_playing():
		waiter_animation_player.play(WAITER_ANIMATIONS["wash"])
	if task_kind == "scrub" and is_instance_valid(scrub_target):
		scrub_target.show_scrub_progress(1.0 - task_time_left / maxf(task_total, 0.01))
	if task_time_left > 0.0:
		return
	match task_kind:
		"wash":
			_drop_dishes_in_sink()
		"fill":
			_add_ready_drink(Drink.BEER)
		"brew":
			if GameState.consume(Drink.tea(), 1):
				_add_ready_drink(Drink.TEA)
		"scrub":
			_finish_scrub()
	task_kind = ""
	Sfx.stop_chore()
	if interact_buffered:
		interact_buffered = false
		if not _panel_open():
			_perform_interaction()


func _add_ready_drink(kind: String) -> void:
	if ready_cups.size() >= MAX_READY_CUPS:
		return
	var mug := Drink.create(kind, self, _mug_slot(ready_cups.size()))
	mug.scale = Vector3.ONE * 0.3
	create_tween().tween_property(mug, "scale", Vector3.ONE * MUG_DISPLAY_SCALE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ready_cups.append(mug)


func _mug_slot(index: int) -> Vector3:
	return MUG_RACK_START + Vector3(MUG_RACK_SPACING * float(index), 0.0, 0.0)


## Qual bebida do balcão E pega: a que uma mesa espera e ainda não está na
## mão; sem isso, a última.
func _next_cup() -> int:
	for index in range(ready_cups.size() - 1, -1, -1):
		var kind := Drink.kind_of(ready_cups[index])
		if _tables_waiting_for(kind) > _drinks_in_hand(kind):
			return index
	return ready_cups.size() - 1


## Pega uma bebida do balcão com a mão livre, e as outras fecham o espaço.
func _take_drink() -> void:
	var hand := _free_hand()
	if hand < 0 or ready_cups.is_empty():
		return
	var mug: Node3D = ready_cups.pop_at(_next_cup())
	hands[hand]["drink"] = Drink.kind_of(mug)
	for index in range(ready_cups.size()):
		create_tween().tween_property(ready_cups[index], "position", _mug_slot(index), 0.2)
	Sfx.play("pegar", -4.0, 0.75)
	_play_waiter_action("pick_up")
	_put_in_hand(hand, mug, MUG_IN_HAND_SCALE)


## Se R devolve agora uma bebida da mão: perto do balcão, com vaga nele.
func _can_return_drink() -> bool:
	if shift_finished or player == null or task_time_left > 0.0 or _hand_with_drink() < 0:
		return false
	if ready_cups.size() >= MAX_READY_CUPS:
		return false
	var counter_x := clampf(player.global_position.x, KEG_SPOT.x, COUNTER_RIGHT_X)
	return _distance_to(Vector3(counter_x, 0.0, MUG_RACK_SPOT.z)) < INTERACTION_RANGE


## Devolve uma bebida da mão a uma vaga do balcão.
func _return_drink() -> void:
	var hand := _hand_with_drink()
	if hand < 0:
		return
	var mug: Node3D = hands[hand]["food"]
	var kind: String = hands[hand]["drink"]
	hands[hand]["food"] = null
	hands[hand]["drink"] = Drink.NONE
	Sfx.play("servir", -6.0, 0.8)
	_play_waiter_action("pick_up")
	if mug == null or not is_instance_valid(mug):
		_add_ready_drink(kind)
		return
	mug.reparent(self, true)
	ready_cups.append(mug)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(mug, "global_position", _mug_slot(ready_cups.size() - 1), 0.3)
	tween.tween_property(mug, "global_rotation", Vector3.ZERO, 0.3)
	tween.tween_property(mug, "scale", Vector3.ONE * MUG_DISPLAY_SCALE, 0.3)


## Leva a bebida da mão para a mesa e cobra a rodada.
func _serve_drink(table: Table) -> void:
	var hand := _hand_with_drink(table.wanted_drink)
	if hand < 0 or not table.waiting_for_drink():
		return
	var mug: Node3D = hands[hand]["food"]
	hands[hand]["food"] = null
	hands[hand]["drink"] = Drink.NONE
	if mug == null or not is_instance_valid(mug):
		mug = Drink.create(table.wanted_drink, self, Vector3.ZERO)
	mug.reparent(self, true)
	var spot := table.position_3d() + Vector3(0.25, Table.TOP, -0.2)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(mug, "global_position", spot, 0.4)
	tween.tween_property(mug, "global_rotation", Vector3.ZERO, 0.4)
	tween.tween_property(mug, "scale", Vector3.ONE * MUG_DISPLAY_SCALE, 0.4)
	_play_waiter_action("interact")
	var bill := table.drink_bill()
	table.serve_drink(mug)
	Sfx.play("servir", -2.0, 0.8)
	Sfx.play("moeda", -3.0)
	cash += bill
	if table.wanted_drink == Drink.TEA:
		teas_served += 1
	else:
		beers_served += 1
	var camera := get_viewport().get_camera_3d()
	if hud != null and camera != null:
		hud.pop_money(camera.unproject_position(table.position_3d() + Vector3(0.0, TABLE_BUBBLE_HEIGHT, 0.0)), bill, 0)


func _spawn_mess(spot: Vector3, kind: FloorMess.Kind) -> void:
	if messes.size() >= MAX_MESSES:
		return
	spot.x = clampf(spot.x, WALL_CLEARANCE + 0.3, room_width - WALL_CLEARANCE - 0.3)
	spot.z = clampf(spot.z, WALL_CLEARANCE + 0.3, ROOM_SIZE - WALL_CLEARANCE - 0.3)
	messes.append(FloorMess.spawn(self, spot, kind))


## Quem sai dá a nota do atendimento (um rostinho sobe da mesa) e às vezes
## deixa migalhas no chão, ao lado da mesa.
func _on_table_group_left(table: Table, group: GuestGroup) -> void:
	var score := Reputation.group_score(group.average_patience(), table.drink_served, _messes_near(table))
	shift_scores.append(score)
	if group == critic:
		critic = null
		for _index in range(DayPlan.CRITIC_WEIGHT - 1):
			shift_scores.append(score)
		if hud != null:
			hud.flash("O crítico deu nota %d!" % score)
	var camera := get_viewport().get_camera_3d()
	var spot := table.position_3d() + Vector3(0.0, TABLE_BUBBLE_HEIGHT, 0.0)
	if hud != null and camera != null and not camera.is_position_behind(spot):
		hud.pop_icon(camera.unproject_position(spot), Hud.face_for_score(score))
	if randf() >= CRUMBS_CHANCE:
		return
	var angle := randf() * TAU
	var offset := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(1.0, 1.5)
	_spawn_mess(table.position_3d() + offset, FloorMess.Kind.CRUMBS)


func _nearest_mess() -> FloorMess:
	var best: FloorMess = null
	var best_distance := INF
	for mess in messes:
		var distance := mess.ground_distance_to(player.global_position)
		if distance < best_distance:
			best_distance = distance
			best = mess
	return best


func _finish_scrub() -> void:
	if scrub_target != null and is_instance_valid(scrub_target):
		messes.erase(scrub_target)
		scrub_target.wipe()
		messes_cleaned += 1
	scrub_target = null


func _messes_near(table: Table) -> int:
	var count := 0
	for mess in messes:
		if mess.ground_distance_to(table.position_3d()) < FloorMess.TABLE_REACH:
			count += 1
	return count


## Sujeira perto da mesa corta a gorjeta.
## Quanto da gorjeta fica: a sujeira por perto corta, a avaliação da taverna
## aumenta ou diminui, e o conforto dos enfeites soma.
func _tip_factor(table: Table) -> float:
	return maxf(1.0 - MESS_TIP_CUT * float(_messes_near(table)), 0.0) * Reputation.tip_multiplier(GameState.rating()) * (1.0 + GameState.comfort(BuildSite.TAVERN))


func _on_spill() -> bool:
	for mess in messes:
		if mess.kind == FloorMess.Kind.SPILL and mess.ground_distance_to(player.global_position) < FloorMess.SLIP_RADIUS:
			return true
	return false


func _drop_dishes_in_sink() -> void:
	for hand in range(hands.size()):
		if hands[hand]["dishes"]:
			_empty_hand(hand)
	task_time_left = 0.0
	if sink_splash != null:
		sink_splash.emitting = false
	if _sink_foam != null:
		_sink_foam.visible = false
	if _sink_water != null:
		_sink_water.set_shader_parameter("agitation", 0.0)


func _deliver_held_food(hand: int, meal: Node3D, spot: Vector2, dish: RecipeData) -> void:
	var food_scale := Vector3.ONE * dish.model_scale * FOOD_DISPLAY_SCALE
	var delivered_food: Node3D = hands[hand]["food"]
	hands[hand]["food"] = null
	hands[hand]["order"] = null
	if delivered_food == null or not is_instance_valid(delivered_food):
		_add_model(meal, dish.model, Vector3(0.0, Table.TOP + 0.09, 0.0), food_scale)
		return
	delivered_food.reparent(self, true)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(delivered_food, "global_position", Vector3(spot.x, Table.TOP + 0.13, spot.y), 0.45)
	tween.tween_property(delivered_food, "global_rotation", Vector3.ZERO, 0.45)
	tween.tween_property(delivered_food, "scale", food_scale, 0.45)
	tween.finished.connect(func() -> void:
		if not is_instance_valid(delivered_food) or not is_instance_valid(meal):
			return
		delivered_food.reparent(meal, false)
		delivered_food.position = Vector3(0.0, Table.TOP + 0.09, 0.0)
		delivered_food.rotation = Vector3.ZERO
		delivered_food.scale = food_scale
	)


## Mostra no balcão um prato para cada pedido pronto, lado a lado, na ordem
## em que ficaram prontos.
func _refresh_counter_food() -> void:
	var ready_orders: Array[Order] = []
	for table in tables:
		if table.has_ready_order():
			ready_orders.append(table.order)
	var kept: Array[Node3D] = []
	for food in counter_foods:
		if not is_instance_valid(food):
			continue
		var order: Order = food.get_meta("order")
		if ready_orders.has(order):
			kept.append(food)
			ready_orders.erase(order)
		else:
			food.queue_free()
	counter_foods = kept
	for order in ready_orders:
		var food := _add_model(
			self,
			order.dish.model,
			_counter_food_position(counter_foods.size(), counter_foods.size() + ready_orders.size()),
			Vector3.ONE * order.dish.model_scale * FOOD_DISPLAY_SCALE,
			0.0
		)
		food.set_meta("order", order)
		counter_foods.append(food)
	_lay_out_counter_food()


## Onde fica a vaga `index` de `count` pratos. O primeiro prato fica à
## esquerda da tela, que é o +X do mundo para esta câmera.
func _counter_food_position(index: int, count: int) -> Vector3:
	var offset := (float(count - 1) * 0.5 - float(index)) * COUNTER_FOOD_SPACING
	return COUNTER_FOOD_CENTER + Vector3(offset, 0.0, 0.0)


## Desliza os pratos do balcão para as suas vagas, fechando o espaço
## quando um deles é retirado.
func _lay_out_counter_food() -> void:
	for index in range(counter_foods.size()):
		var food := counter_foods[index]
		var target := _counter_food_position(index, counter_foods.size())
		if food.position.is_equal_approx(target):
			continue
		create_tween().tween_property(food, "position", target, 0.25)


func _move_counter_food_to_hand(hand: int, order: Order) -> void:
	_refresh_counter_food()
	for food in counter_foods:
		if food.get_meta("order") == order:
			counter_foods.erase(food)
			_put_in_hand(hand, food, 0.18 * FOOD_DISPLAY_SCALE)
			return


## Moves a model into one of the waiter's hands, shrinking it to scale.
func _put_in_hand(hand: int, item: Node3D, item_scale: float) -> void:
	hands[hand]["food"] = item
	hands[hand]["item_scale"] = item_scale
	var place := _hand_place(hand, item_scale)
	item.reparent(place["parent"], true)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(item, "position", place["position"], 0.35)
	tween.tween_property(item, "rotation", place["rotation"], 0.35)
	tween.tween_property(item, "scale", Vector3.ONE * float(place["scale"]), 0.35)


## Onde fica o que a mão segura: no canto da tela (FollowCamera.hand_anchor).
## Devolve {"parent", "position", "rotation", "scale"}.
func _hand_place(hand: int, item_scale: float) -> Dictionary:
	if follow_camera != null and follow_camera.hand_anchor(hand) != null:
		# Perto da câmera tudo parece maior: encolhe e inclina para mostrar o topo.
		return {
			"parent": follow_camera.hand_anchor(hand),
			"position": Vector3.ZERO,
			"rotation": Vector3(deg_to_rad(18.0), 0.0, 0.0),
			"scale": item_scale * FP_ITEM_SCALE,
		}
	# Before the camera exists, the item floats in front of the waiter.
	var side := -0.25 if hand == 0 else 0.25
	return {"parent": player, "position": Vector3(side, 1.0, 0.28), "rotation": Vector3.ZERO, "scale": item_scale}


func _spawn_waiting_group() -> void:
	var is_critic := critic_in == 0
	critic_in = maxi(critic_in - 1, -1)
	if guest_queue.is_full() and not is_critic:
		_count_lost(1)
		return
	# Metade dos grupos é barulhenta e com pressa, metade silenciosa e tranquila;
	# só um evento do dia muda isso.
	var event := plan.event()
	var profile := GuestGroup.PROFILE_HURRIED if randf() < Traffic.noisy_chance(plan) else GuestGroup.PROFILE_RELAXED
	var party_size := _random_party_size(event.get("sizes", PARTY_SIZE_WEIGHTS))
	var models := GuestGroup.models_for(profile)
	if profile == GuestGroup.PROFILE_HURRIED and event.has("models"):
		models.clear()
		for file_name: String in event["models"]:
			models.append(GuestGroup.CHARACTER_DIR + file_name)
	if is_critic:
		profile = GuestGroup.PROFILE_RELAXED
		party_size = 1
		models = [GuestGroup.CHARACTER_DIR + "Mage.glb"]
	var group := GuestGroup.new(next_group_id, profile, party_size, models, customer_animations)
	if is_critic:
		group.critic = true
		critic = group
		if hud != null:
			hud.flash("O crítico gastronômico chegou!")
	group.enter_queue(self)
	next_group_id += 1
	guest_queue.join(group)
	Sfx.play_at("chegou", Vector3(0.0, 1.4, ENTRANCE_Z), 2.0)


func _random_party_size(weights: Array) -> int:
	var roll := randf()
	for index in range(weights.size()):
		roll -= float(weights[index])
		if roll <= 0.0:
			return index + 1
	return weights.size()


func _load_customer_animations() -> void:
	var animation_files := [
		"Rig_Medium_General.glb",
		"Rig_Medium_MovementBasic.glb",
		"Rig_Medium_MovementAdvanced.glb",
		"Rig_Medium_Simulation.glb",
	]
	for file_name in animation_files:
		var animation_scene := load(CUSTOMER_ANIMATION_DIR + file_name) as PackedScene
		if animation_scene == null:
			push_error("Could not load customer animation pack: " + file_name)
			continue
		var source_root := animation_scene.instantiate()
		var players := source_root.find_children("*", "AnimationPlayer", true, false)
		if players.is_empty():
			push_warning("No AnimationPlayer found in " + file_name)
			source_root.free()
			continue
		var source_player := players[0] as AnimationPlayer
		for animation_name in source_player.get_animation_list():
			var name_parts := String(animation_name).split("/")
			var short_name := String(name_parts[name_parts.size() - 1])
			if short_name == "RESET" or customer_animations.has(short_name):
				continue
			customer_animations[short_name] = source_player.get_animation(animation_name)
		source_root.free()
	for required_animation in ["Idle_A", "Sit_Chair_Down", "Sit_Chair_Idle", "Sit_Chair_StandUp"]:
		if not customer_animations.has(required_animation):
			push_warning("Customer animation is missing: " + required_animation)


func _restart_shift() -> void:
	for hand in range(hands.size()):
		_empty_hand(hand)
	for food in counter_foods:
		if is_instance_valid(food):
			food.queue_free()
	counter_foods.clear()
	for mug in ready_cups:
		if is_instance_valid(mug):
			mug.queue_free()
	ready_cups.clear()
	for mess in messes:
		if is_instance_valid(mess):
			mess.queue_free()
	messes.clear()
	scrub_target = null
	task_kind = ""
	task_chance = false
	interact_buffered = false
	Sfx.stop_chore()
	streak.reset()
	beers_served = 0
	teas_served = 0
	messes_cleaned = 0
	guest_queue.clear()
	if escorted != null:
		escorted.leave()
		escorted = null
	for table in tables:
		table.reset()
	shift_time_left = SHIFT_DURATION
	plan = GameState.day_plan
	arrivals.clear()
	critic = null
	critic_in = -1
	in_rush = false
	hot_served = 0
	cash = 0
	tips = 0
	served_groups = 0
	lost_groups = 0
	cleaned_tables = 0
	shift_finished = false
	planning = true
	wilds.refresh()
	closing = false
	closing_time = 0.0
	sent_home_groups = 0
	shift_scores.clear()
	waiter_action_lock = 0.0
	task_time_left = 0.0
	dash_time_left = 0.0
	dash_cooldown = 0.0
	if sink_splash != null:
		sink_splash.emitting = false
	player.position = WAITER_START
	player.rotation.y = 0.0
	player.reset_physics_interpolation()
	if follow_camera != null:
		follow_camera.snap()
	player.velocity = Vector3.ZERO
	_set_waiter_animation("idle")
	if tavern_scene != null:
		tavern_scene.set_door_open(true)
	if hud != null:
		hud.hide_summary()
	day_accounts = {}
	letter_panel.show_pending()


## A KayKit Dungeon model with a box collider the size of what it shows.
func _make_dungeon_static(asset_name: String, position: Vector3, yaw: float, model_scale: Vector3, model_yaw := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = asset_name
	body.position = position
	body.rotation.y = yaw
	add_child(body)
	var model := DungeonTavern._load(asset_name)
	Weathering.apply(model)
	model.scale = model_scale
	model.rotation.y = model_yaw
	body.add_child(model)
	var bounds := Transform3D(Basis(Vector3.UP, model_yaw), Vector3.ZERO) * DungeonTavern.mesh_bounds(model)
	_add_collision_box(body, bounds.get_center(), bounds.size)
	return body


func _add_model(
	parent: Node3D,
	asset_name: String,
	position: Vector3 = Vector3.ZERO,
	model_scale: Vector3 = Vector3.ONE,
	yaw: float = 0.0
) -> Node3D:
	var model: Node3D
	if asset_name == HerbPie.MODEL or asset_name == HerbPie.BERRY_MODEL:
		model = HerbPie.create(asset_name == HerbPie.BERRY_MODEL)
	elif asset_name == KingBanquet.MODEL:
		model = KingBanquet.create()
	else:
		var path := ASSET_DIR + asset_name + ".gltf"
		var packed_scene := load(path) as PackedScene
		if packed_scene == null:
			push_error("Could not load restaurant asset: " + path)
			return Node3D.new()
		model = packed_scene.instantiate() as Node3D
	model.position = position
	model.rotation.y = yaw
	model.scale = model_scale
	parent.add_child(model)
	Weathering.apply(model)
	return model


## Gives a decorative model a box collider the size of what it shows, so the
## waiter bumps into it instead of walking through.
func _add_solid(model: Node3D) -> void:
	var bounds := _visual_bounds(model)
	if bounds.size == Vector3.ZERO:
		return
	var body := StaticBody3D.new()
	body.name = model.name + "Collider"
	add_child(body)
	body.global_position = model.global_position
	var local_bounds := Transform3D(Basis(), model.global_position).affine_inverse() * bounds
	_add_collision_box(body, local_bounds.get_center(), local_bounds.size)


## The model's meshes as one box, in world coordinates.
func _visual_bounds(model: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		var box := mesh_instance.global_transform * mesh_instance.get_aabb()
		if first:
			bounds = box
			first = false
		else:
			bounds = bounds.merge(box)
	return bounds


func _add_collision_box(parent: Node3D, position: Vector3, size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = position
	parent.add_child(collision)


func _add_box(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	size: Vector3,
	color: Color,
	with_collision: bool = true
) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _material(color)
	mesh_instance.position = position
	parent.add_child(mesh_instance)

	if with_collision:
		var body := StaticBody3D.new()
		body.name = node_name.replace(" ", "") + "Collider"
		body.position = position
		parent.add_child(body)
		_add_collision_box(body, Vector3.ZERO, size)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


# --- Posicionar mesas -----------------------------------------------------

## Pegou uma mesa comprada no baú: ela aparece à frente do garçom até ele
## escolher o lugar. Só é paga quando ele a deixa.
func _start_buying_table(upgrade: UpgradeData) -> void:
	var rig := _make_table_rig(upgrade.table_capacity)
	_begin_placement(rig, upgrade.table_capacity, -1, upgrade, Vector2.ZERO)


## E perto de uma mesa antes do turno: o garçom a levanta para mudar de lugar.
func _start_moving_table(table: Table) -> void:
	var index := tables.find(table)
	if index < 0:
		return
	_begin_placement(table_rigs[index], table.capacity, index, null, table.position)


func _begin_placement(rig: Node3D, capacity: int, index: int, upgrade: UpgradeData, origin: Vector2) -> void:
	_set_rig_solid(rig, false)
	placing = {"rig": rig, "capacity": capacity, "index": index, "upgrade": upgrade, "origin": origin, "valid": false, "spot": origin}
	if _placement_marker == null:
		_placement_marker = MeshInstance3D.new()
		_placement_marker.name = "PlacementMarker"
		_placement_material = StandardMaterial3D.new()
		_placement_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_placement_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_placement_marker.material_override = _placement_material
		add_child(_placement_marker)
	var footprint := _rig_footprint(rig)
	placing["footprint"] = footprint
	var marker_mesh := BoxMesh.new()
	marker_mesh.size = Vector3(footprint.size.x, 0.02, footprint.size.z)
	_placement_marker.mesh = marker_mesh
	_placement_marker.visible = true
	_update_placement()


## A mesa fica logo à frente do garçom, para o lado (dos quatro) para onde ele
## está virado, andando de PLACE_SNAP em PLACE_SNAP. O chão embaixo dela fica
## verde onde ela cabe e vermelho onde não cabe.
func _update_placement() -> void:
	var footprint: AABB = placing["footprint"]
	var yaw := player.rotation.y
	var axis := Vector2(sin(yaw), cos(yaw))
	var reach := PLACE_REACH
	if absf(axis.x) >= absf(axis.y):
		axis = Vector2(signf(axis.x), 0.0)
		reach += footprint.size.x * 0.5
	else:
		axis = Vector2(0.0, signf(axis.y))
		reach += footprint.size.z * 0.5
	var feet := Vector2(player.global_position.x, player.global_position.z)
	var ahead := feet + axis * reach
	var spot := Vector2(snappedf(ahead.x, PLACE_SNAP), snappedf(ahead.y, PLACE_SNAP))
	var problem := _placement_problem(spot, footprint)
	placing["spot"] = spot
	placing["valid"] = problem == ""
	placing["problem"] = problem
	var rig: Node3D = placing["rig"]
	rig.position = Vector3(spot.x, 0.0, spot.y)
	_placement_marker.position = Vector3(spot.x + footprint.get_center().x, 0.02, spot.y + footprint.get_center().z)
	_placement_material.albedo_color = Color(0.35, 0.85, 0.4, 0.45) if problem == "" else Color(0.95, 0.3, 0.25, 0.45)


## A caixa (no espaço da mesa, sem a altura) que a mesa ocupa com as cadeiras,
## tirada das próprias caixas de colisão: é o que o garçom e os outros móveis
## sentem de verdade.
func _rig_footprint(rig: Node3D) -> AABB:
	var inverse := rig.global_transform.affine_inverse()
	var footprint := AABB()
	var first := true
	for node in rig.find_children("*", "CollisionShape3D", true, false):
		var shape := node as CollisionShape3D
		var box := shape.shape as BoxShape3D
		if box == null:
			continue
		var local := inverse * shape.global_transform * AABB(-box.size * 0.5, box.size)
		footprint = local if first else footprint.merge(local)
		first = false
	if first:
		return AABB(Vector3(-0.75, 0.0, -0.75), Vector3(1.5, 1.0, 1.5))
	return footprint


## Por que a mesa não cabe em `spot`, ou "" se cabe. Ela não pode atravessar
## paredes nem móveis, precisa deixar PLACE_GAP de corredor para as outras
## mesas e móveis (encostar na parede pode) e não pode tapar a porta, o
## corredor do balcão, o baú nem a lousa.
func _placement_problem(spot: Vector2, footprint: AABB) -> String:
	var area := Rect2(spot.x + footprint.position.x, spot.y + footprint.position.z, footprint.size.x, footprint.size.z)
	if area.position.x < PLACE_MIN or area.end.x > room_width - PLACE_MIN or area.position.y < PLACE_MIN:
		return "A mesa não passa da parede."
	if area.end.y > PLACE_MAX_Z:
		return "Deixe livre o corredor do balcão."
	var blocked := _keep_free_problem(area)
	if blocked != "":
		return blocked
	var feet := Vector2(player.global_position.x, player.global_position.z)
	if area.grow(0.35).has_point(feet):
		return "O garçom ficaria preso na mesa."
	var center := Vector3(area.get_center().x, 0.6, area.get_center().y)
	if not _solid_hits(center, Vector3(area.size.x, 1.0, area.size.y), true).is_empty():
		return "A mesa bate em outra coisa."
	if not _solid_hits(center, Vector3(area.size.x + PLACE_GAP * 2.0, 1.0, area.size.y + PLACE_GAP * 2.0), false).is_empty():
		return "Deixe espaço para o garçom passar."
	return ""


## O que não se pode tapar no salão: a porta, o baú, a lousa e o manequim.
func _keep_free_problem(area: Rect2) -> String:
	var keep_free := [
		[Rect2(0.0, ENTRANCE_Z - 1.9, 2.6, 3.8), "Não tape a porta da fila."],
		[Rect2(UPGRADE_CHEST_SPOT.x - 1.2, 0.0, 2.4, 2.6), "Deixe livre a frente do baú."],
		[Rect2(0.0, MENU_BOARD_SPOT.z - 1.1, 2.3, 2.2), "Deixe livre a frente da lousa."],
		[Rect2(MANNEQUIN_SPOT.x - 0.8, 0.0, 1.6, 1.9), "Deixe livre a frente do manequim."],
	]
	for entry in keep_free:
		if area.intersects(entry[0]):
			return entry[1]
	return ""


## Os corpos sólidos dentro de uma caixa no salão (sem o garçom e sem o chão).
## Sem `with_walls`, as paredes não contam.
func _solid_hits(center: Vector3, size: Vector3, with_walls: bool) -> Array[Node]:
	var box := BoxShape3D.new()
	box.size = size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.exclude = [player.get_rid()]
	var found: Array[Node] = []
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body := hit["collider"] as CollisionObject3D
		if body == null:
			continue
		if not with_walls and (body.collision_layer & DungeonTavern.WALL_LAYER) != 0:
			continue
		found.append(body)
	return found


func _confirm_placement() -> void:
	if not placing["valid"]:
		if hud != null:
			hud.flash(String(placing.get("problem", "A mesa não cabe aí.")))
		return
	var spot: Vector2 = placing["spot"]
	var rig: Node3D = placing["rig"]
	var index := int(placing["index"])
	if not GameState.building(BuildSite.TAVERN).is_empty():
		# Com paredes no salão, a mesa pode tapar a única passagem.
		var footprint: AABB = placing["footprint"]
		var area := Rect2(spot.x + footprint.position.x, spot.y + footprint.position.z, footprint.size.x, footprint.size.z)
		var cut := _path_problem([area] as Array[Rect2])
		if cut != "":
			if hud != null:
				hud.flash(cut)
			return
	if index < 0:
		var upgrade: UpgradeData = placing["upgrade"]
		if not GameState.buy_table(upgrade, spot):
			if hud != null:
				hud.flash("Não deu para comprar a mesa.")
			_cancel_placement()
			return
		rig.queue_free()
		_add_table(spot, upgrade.table_capacity)
	else:
		GameState.move_table(index, spot)
		tables[index].position = spot
		_set_rig_solid(rig, true)
	_end_placement()
	_play_waiter_action("interact")


func _cancel_placement() -> void:
	var rig: Node3D = placing["rig"]
	var index := int(placing["index"])
	if index < 0:
		rig.queue_free()
	else:
		var origin: Vector2 = placing["origin"]
		rig.position = Vector3(origin.x, 0.0, origin.y)
		_set_rig_solid(rig, true)
	_end_placement()


func _end_placement() -> void:
	placing = {}
	if _placement_marker != null:
		_placement_marker.visible = false


## Enquanto é carregada, a mesa não esbarra no garçom.
func _set_rig_solid(rig: Node3D, solid: bool) -> void:
	for node in rig.find_children("*", "StaticBody3D", true, false):
		var body := node as StaticBody3D
		if not body.has_meta("collision_layer"):
			body.set_meta("collision_layer", body.collision_layer)
		body.collision_layer = int(body.get_meta("collision_layer")) if solid else 0
