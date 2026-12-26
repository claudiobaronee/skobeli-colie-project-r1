extends Node3D

const ASSET_DIR := "res://assets/kaykit_restaurant/"
const DUNGEON_DIR := DungeonTavern.DIR
const CUSTOMER_CHARACTER_DIR := "res://assets/kaykit_customers/characters/"
const CUSTOMER_ANIMATION_DIR := "res://assets/kaykit_customers/animations/"
## O lado do terreno do restaurante (veja GameState.PLOT).
const PLOT := GameState.PLOT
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
## A porta da rua, na parede oeste (BuildRules.ENTRANCE); a fila espera do lado de fora.
const ENTRANCE_Z := 3.0
## Onde o garçom fica para descer à masmorra: na frente da boca de caverna,
## no morro da borda oeste do vilarejo, em frente à porta
## (DungeonTavern.cave_center(ENTRANCE_Z) fica em x = -10, z = 3,5).
const DUNGEON_CAVE_SPOT := Vector3(-8.6, 0.0, 3.5)
## Até onde o garçom anda lá fora, antes da floresta e do morro da caverna.
const HALL_EDGE := 0.8
const DUNGEON_SCENE := "res://dungeon.tscn"
## A bancada de trabalho, do lado de fora, entre a porta e a caverna: onde o
## garçom fica para usar (a bancada fica logo atrás, de frente para o caminho).
const WORKBENCH_SPOT := Vector3(-4.6, 0.0, 6.4)
const WORKBENCH_CENTER := Vector3(-4.6, 0.0, 7.4)
## Um móvel ao alcance do braço conta como se estivesse a isto do meio dele, para
## se comparar com os lugares em que se chega perto a pé.
const ARM_OFFSET := 0.9
## Altura, acima da mesa, da ponta do balão que mostra o que ela precisa.
const TABLE_BUBBLE_HEIGHT := 2.0
## Quanto um grupo que acha a fila cheia espera por uma vaga antes de desistir.
const FULL_QUEUE_WAIT := 6.0
## A música anda um pouco mais depressa na hora do rush.
const MUSIC_BUSY := 1.07
## No balcão da cozinha, ao longo dele: as bebidas prontas numa ponta e os pratos no
## resto (veja _counter_spot).
const COUNTER_FOOD_CENTER := -0.75
const COUNTER_FOOD_SPACING := 0.7
const COUNTER_FOOD_WIDTH := 2.0
const MUG_RACK_START := 1.75
const MUG_RACK_SPACING := -0.4
## Onde ele começa cada turno: logo dentro da porta, que fica sempre livre.
const WAITER_START := Vector3(0.8, 0.0, ENTRANCE_Z)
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
## receita é conhecida, sai da chaleira e divide as mesmas vagas.
const MAX_READY_CUPS := 4
const FILL_TIME := 1.0
## As canecas aparecem maiores que o natural, como os pratos.
const MUG_DISPLAY_SCALE := 1.6
const MUG_IN_HAND_SCALE := 1.2
## Sujeira: chance de um grupo deixar migalhas ao sair e o máximo de manchas
## no chão ao mesmo tempo. O garçom limpa a que está a CLEAN_RANGE dele.
const CRUMBS_CHANCE := 0.5
const MAX_MESSES := 8
const CLEAN_RANGE := 1.0
## Quanto da paciência cheia um grupo perde quando lhe oferecem a coisa errada, e
## quantos segundos até ele recusar de novo.
const WRONG_FOOD_PATIENCE := 0.25
const REFUSE_PAUSE := 0.8
const CLOSING_HINT_HEIGHT := 100.0
## Fechar sem arrumar: quanto custa cada coisa que ficou para outra pessoa limpar.
const CHORE_PRICE := 3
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
var armor_panel: ArmorPanel
var workbench_panel: WorkbenchPanel
## A tela de personagem e inventário (Tab).
var inventory_panel: InventoryPanel
## A escolha do nível da masmorra, na boca da caverna.
var level_panel: DungeonLevelPanel
## Os vendedores do vilarejo e a banca deles.
var town: Town
var shop_panel: ShopPanel
## O terreno com o que o jogador construiu, e o modo de construir.
var site: BuildSite
var build: BuildMode
var letter_panel: LetterPanel
## O boneco do garçom (veste a armadura escolhida no manequim).
var waiter_model: Node3D
## O vilarejo em volta.
var tavern_scene: DungeonTavern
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
## O dash apertado um pouco cedo demais.
var _dash_buffer := InputBuffer.new()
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
## O cardápio de hoje tem menos pratos do que a fama pede.
var short_menu := false
## O que ficou por arrumar quando ele fechou com Enter.
var chores_left := 0
var _refuse_time := 0.0
## O que o resumo conta além dos números: o que estragou e a fama nova.
var day_notes: Array[String] = []
var teas_served := 0
var messes_cleaned := 0
var _steps := Sfx.Steps.new()
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	# Fontes, madeira e pergaminho em toda a interface (antes de montar o HUD).
	UiTheme.install()
	_setup_input()
	# Only the waiter is drawn between physics steps (see _build_player); the
	# rest of the scene moves in _process and must not be interpolated.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	tavern_scene = DungeonTavern.new(PLOT, PLOT, ENTRANCE_Z)
	add_child(tavern_scene)
	_load_customer_animations()
	_build_workbench()
	site = BuildSite.new()
	add_child(site)
	# O dia começa: a porta abre (quem volta da masmorra já a encontra aberta).
	site.set_door_open(false, false)
	site.set_door_open(true, GameState.expedition_note.is_empty())
	_sync_tables()
	site.rebuilt.connect(_sync_tables)
	_build_player()
	_build_camera()
	_build_hud()
	_build_pause_menu()
	_build_tavern_panels()
	_build_wilds()
	town = Town.new(PLOT, PLOT)
	add_child(town)
	_build_build_mode()
	_arrive_from_dungeon()
	letter_panel.show_pending()
	_update_hud()
	_update_sound()


func _process(delta: float) -> void:
	_update_sound()
	_update_waiter_hands(delta)
	var free := not _panel_open() and task_time_left <= 0.0
	belt.update(delta, planning and not build.is_active(), free)
	wilds.update(delta, planning and not _panel_open() and not build.is_active() and FirstDays.is_open("floresta"))
	if FirstDays.news != "" and hud != null and not _panel_open() and not build.is_active():
		hud.flash(FirstDays.news)
		Sfx.play("moeda")
		FirstDays.news = ""
	if shift_finished or planning:
		_update_hud()
		return

	if closing:
		closing_time += delta
	else:
		shift_time_left = maxf(shift_time_left - delta, 0.0)
		_update_arrivals()

	_refuse_time = maxf(_refuse_time - delta, 0.0)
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
		site.set_door_open(false)
		Sfx.play("fim_do_turno")
		_finish_day()
	_update_hud()


## Fecha o dia e junta o que o resumo tem a dizer.
func _finish_day() -> void:
	var fame := Reputation.fame_level(GameState.reputation)
	GameState.finish_day(cash, Reputation.day_stars(shift_scores))
	day_notes.clear()
	if not GameState.last_spoiled.is_empty():
		day_notes.append("Estragou na despensa: %s." % GameState.items_text(GameState.last_spoiled))
	if chores_left > 0:
		day_notes.append("A arrumação ficou para outra pessoa: -$%d." % (chores_left * CHORE_PRICE))
	if short_menu:
		day_notes.append("O cardápio curto tirou um ponto de cada nota.")
	if Reputation.fame_level(GameState.reputation) > fame:
		var now := Reputation.fame(GameState.reputation)
		day_notes.append("Sua fama cresceu: %s. Gorjetas maiores e clientes mais exigentes." % now["name"])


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
	return Traffic.new(plan, GameState.rating(), GameState.reputation, tables.size())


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


## O que ainda segura o fim do dia, em frases curtas.
func _left_to_do() -> PackedStringArray:
	var guests := 0
	var dirty := 0
	for table in tables:
		if table.group != null:
			guests += 1
		elif table.state == Table.State.DIRTY:
			dirty += 1
	var parts: PackedStringArray = []
	if guests > 0:
		parts.append("%d %s com gente" % [guests, "mesa" if guests == 1 else "mesas"])
	if dirty > 0:
		parts.append("recolher %d %s" % [dirty, "mesa" if dirty == 1 else "mesas"])
	if _hands_with_dishes() > 0:
		parts.append("lavar a louça da mão")
	if not messes.is_empty():
		parts.append("limpar %d %s no chão" % [messes.size(), "sujeira" if messes.size() == 1 else "sujeiras"])
	return parts


## Enter com o tempo esgotado: fecha já. Quem ainda não comeu vai para casa, quem
## está comendo sai com a nota que daria, e a arrumação que falta é paga.
func _close_now() -> void:
	chores_left = messes.size() + _hands_with_dishes()
	for table in tables:
		if table.state == Table.State.DIRTY:
			chores_left += 1
		elif table.group != null and table.state in [Table.State.WAITING_TO_ORDER, Table.State.WAITING_FOR_FOOD]:
			sent_home_groups += 1
			shift_scores.append(Reputation.SENT_HOME_SCORE)
			var was_critic := table.group == critic
			table.group.leave()
			if was_critic:
				_lose_critic(Reputation.SENT_HOME_SCORE)
		elif table.group != null:
			chores_left += 1
			_rate_group(table, table.group)
			table.group.leave()
		# O grupo já saiu; a mesa só se esvazia.
		table.group = null
		table.reset()
	for hand in range(hands.size()):
		_empty_hand(hand)
	for mess in messes:
		mess.queue_free()
	messes.clear()
	scrub_target = null
	if task_time_left > 0.0:
		task_time_left = 0.0
		task_kind = ""
		Sfx.stop_chore()
		_wash_effects(false)
	_refresh_counter_food()
	cash = maxi(cash - chores_left * CHORE_PRICE, 0)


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
	if key_event.is_action_pressed("debug_mode"):
		var on := GameState.toggle_debug()
		if hud != null:
			hud.flash("Modo debug ligado: tudo liberado e sem limite." if on else "Modo debug desligado.")
		return
	if key_event.is_action_pressed("start_day") and planning:
		_try_open_restaurant()
	elif key_event.is_action_pressed("start_day") and closing and not shift_finished:
		_close_now()
	elif key_event.is_action_pressed("build_mode") and planning:
		if FirstDays.is_open("construir"):
			_start_building()
		elif hud != null:
			hud.flash(FirstDays.closed_text("construir"))
	elif key_event.is_action_pressed("interact"):
		_perform_interaction()
	elif key_event.is_action_pressed("dash"):
		if not _start_dash():
			_dash_buffer.press(&"dash")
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
	if _panel_open() or build.is_active():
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
	if _dash_buffer.wants(&"dash") and not _panel_open() and not build.is_active() and _start_dash():
		_dash_buffer.clear()
	_dash_buffer.update(delta)
	var dashing := dash_time_left > 0.0
	if dashing:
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
	if dashing and dash_time_left <= 0.0:
		GameFeel.dash_land(self, player.global_position, dash_direction, follow_camera)
	if dash_time_left <= 0.0:
		var walked := Vector2(player.global_position.x - before.x, player.global_position.z - before.z).length()
		_steps.walk(walked if moving else 0.0, running, _ground_under_player())


## O chão que ele pisa, para o som dos passos.
func _ground_under_player() -> String:
	return site.ground_at(player.global_position)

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


## As paredes param o garçom, e pela porta ele sai para o
## vilarejo e o lado de fora (Wilds); isto o segura antes da floresta fechada (e
## do morro da caverna, a oeste) e fora da água do rio. `before` é onde ele
## estava.
func _keep_player_in_room(before: Vector3) -> void:
	var spot := player.global_position
	var area := WildsMap.whole(PLOT, PLOT).grow(-HALL_EDGE)
	spot.x = clampf(spot.x, area.position.x, area.end.x)
	spot.z = clampf(spot.z, area.position.y, area.end.y)
	player.global_position = WildsMap.keep_dry(PLOT, before, spot)


## As teclas padrão ficam em GameSettings.DEFAULT_KEYS, que a masmorra também usa.
func _setup_input() -> void:
	GameSettings.add_default_actions()


## As mesas do turno, como estão na construção. Só muda antes de abrir, com todas livres.
func _sync_tables() -> void:
	for table in tables:
		if hud != null:
			hud.hide_bubble("table_%d" % table.number())
	tables.clear()
	for entry in GameState.building:
		var piece := BuildRules.piece_of(entry)
		if piece.seats == 0:
			continue
		var table := Table.new(tables.size(), BuildRules.at(entry), piece.seats)
		table.yaw = BuildRules.yaw(entry)
		table.area = BuildRules.footprint(piece, entry)
		table.group_gave_up.connect(_on_table_group_gave_up)
		table.group_left.connect(_on_table_group_left)
		table.order_ready.connect(_on_table_order_ready)
		tables.append(table)


## Um ponto do balcão da cozinha: `along` metros do meio dele, em cima do tampo.
func _counter_spot(along: float, height := 0.0) -> Vector3:
	var entry := site.find_role("cozinha")
	var spot := BuildRules.at(entry)
	var side := BuildRules.facing(int(entry["turn"]) + 1)
	return Vector3(spot.x + side.x * along, PieceModels.COUNTER_TOP + height, spot.y + side.y * along)


## A parte do balcão entre dois pontos ao longo dele.
func _counter_area(from: float, to: float) -> Rect2:
	var a := _counter_spot(from)
	var b := _counter_spot(to)
	return Rect2(Vector2(a.x, a.z), Vector2.ZERO).expand(Vector2(b.x, b.z)).grow(0.3)


## A que distância o garçom está de poder usar o móvel com este papel (INF com uma
## parede no meio).
func _distance_to_role(role: String) -> float:
	var entry := site.find_role(role)
	if entry.is_empty():
		return INF
	var piece := BuildRules.piece_of(entry)
	if piece.kind == PieceData.Kind.HANG:
		var front := BuildRules.at(entry) + BuildRules.facing(int(entry["turn"])) * 0.4
		return _distance_to_area(Rect2(front - Vector2.ONE * 0.05, Vector2.ONE * 0.1))
	return _distance_to_area(BuildRules.footprint(piece, entry))


func _distance_to_area(area: Rect2) -> float:
	var feet := Vector2(player.global_position.x, player.global_position.z)
	var distance := feet.distance_to(feet.clamp(area.position, area.end)) + ARM_OFFSET
	if distance >= INTERACTION_RANGE or BuildRules.wall_between(GameState.building, feet, feet.clamp(area.position + area.size * 0.2, area.end - area.size * 0.2)):
		return INF
	return distance


## O meio do móvel, para o garçom se virar para ele.
func _role_spot(role: String) -> Vector3:
	var spot := BuildRules.at(site.find_role(role))
	return Vector3(spot.x, 0.0, spot.y)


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


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Walkable_Test_Character"
	player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	player.position = WAITER_START
	player.rotation.y = PI * 0.5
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
	CharacterLook.polish(waiter)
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
	pause_menu.first_days_skipped.connect(func() -> void:
		FirstDays.skip()
		if hud != null:
			hud.flash("Tudo aberto: lojas, construção, floresta e masmorra."))
	pause_menu.keys_changed.connect(func() -> void:
		if hud != null:
			hud.refresh_controls())
	_apply_camera_settings()
	if hud != null:
		hud.refresh_controls()


## Os painéis que o garçom abre com E, antes de abrir o salão.
func _build_tavern_panels() -> void:
	menu_panel = MenuPanel.new()
	menu_panel.name = "MenuPanel"
	add_child(menu_panel)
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
	inventory_panel.can_open = func() -> bool: return not _panel_open() and not build.is_active()
	add_child(inventory_panel)
	inventory_panel.changed.connect(_dress_waiter)
	level_panel = DungeonLevelPanel.new()
	level_panel.name = "DungeonLevelPanel"
	add_child(level_panel)
	level_panel.level_chosen.connect(_descend)
	letter_panel = LetterPanel.new()
	letter_panel.name = "LetterPanel"
	add_child(letter_panel)
	shop_panel = ShopPanel.new()
	shop_panel.name = "ShopPanel"
	add_child(shop_panel)


## A floresta e o rio, com a barra do que ele tem na mão.
func _build_wilds() -> void:
	belt = ToolBelt.new(player, follow_camera, hud, waiter_hands)
	add_child(belt)
	wilds = Wilds.new(PLOT, PLOT)
	wilds.attach(belt)
	add_child(wilds)


func _build_build_mode() -> void:
	build = BuildMode.new(player, site)
	add_child(build)
	build.said.connect(func(text: String) -> void:
		if hud != null:
			hud.flash(text))
	build.stopped.connect(_stop_building)


## B antes do turno: a vista sobe e o jogador mexe no restaurante todo.
func _start_building() -> void:
	follow_camera.visible = false
	build.start()


## De volta aos olhos dele. Se construiu algo em cima de si mesmo, ele vai para a porta.
func _stop_building() -> void:
	follow_camera.visible = true
	var feet := Vector2(player.global_position.x, player.global_position.z)
	for entry in GameState.building:
		for area in BuildRules.blockers(BuildRules.piece_of(entry), entry):
			if area.grow(BuildRules.BODY).has_point(feet):
				player.position = WAITER_START
				player.reset_physics_interpolation()
				return


func _panel_open() -> bool:
	return (menu_panel != null and menu_panel.is_open()) \
			or (armor_panel != null and armor_panel.is_open()) or (inventory_panel != null and inventory_panel.is_open()) \
			or (level_panel != null and level_panel.is_open()) or (workbench_panel != null and workbench_panel.is_open()) \
			or (shop_panel != null and shop_panel.is_open()) or (letter_panel != null and letter_panel.is_open())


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
		# O objetivo cumprido lá embaixo entra no mesmo aviso.
		hud.flash((GameState.expedition_note + " " + FirstDays.news).strip_edges())
		FirstDays.news = ""
	GameState.expedition_note = ""


## Enter antes do turno: abre o salão se o cardápio tem o que servir.
func _try_open_restaurant() -> void:
	if not site.missing.is_empty():
		if hud != null:
			hud.flash("Para abrir, %s." % site.missing[0])
		return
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
		if GameState.take_basket():
			hud.flash("Dona Rosa soube do aperto e deixou uma cesta com comida para 5 pratos executivos.")
		else:
			hud.flash("A despensa não dá nenhuma porção do cardápio. Compre ingredientes dos vendedores da vila.")


## Monta o cardápio com os pratos do quadro e começa o relógio do turno.
func _open_restaurant() -> void:
	menu = Menu.from_board(GameState.board_recipes())
	if wilds.is_outside():
		# Da floresta à porta é longe: ele já começa o turno no salão.
		player.position = WAITER_START
		player.reset_physics_interpolation()
	planning = false
	var ready := GameState.board_recipes().filter(func(recipe: RecipeData) -> bool: return GameState.portions_available(recipe) > 0).size()
	var expected := int(Reputation.fame(GameState.reputation)["dishes"])
	short_menu = ready < expected
	if short_menu and hud != null:
		hud.flash("Com a sua fama, os clientes esperavam %d pratos. As notas vão cair." % expected)
	chores_left = 0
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
	if build.is_active():
		return build.hints()
	if planning:
		if wilds.enabled:
			return wilds.hints()
		var parts: Array = [[GameSettings.key_text("start_day"), "abrir o salão"]]
		if wilds.is_outside():
			parts.append([FirstDays.day_text("floresta"), FirstDays.step("floresta")["opens"]])
		if player != null and _distance_to(DUNGEON_CAVE_SPOT) < INTERACTION_RANGE:
			parts.append(_hint_for("masmorra", "descer à masmorra"))
		if player != null and _distance_to_role("manequim") < INTERACTION_RANGE:
			parts.append(_hint_for("masmorra", "vestir a armadura"))
		if player != null and _distance_to(WORKBENCH_SPOT) < INTERACTION_RANGE:
			parts.append(_hint_for("floresta", "usar a bancada de trabalho"))
		var place := town.place_near(player.global_position, INTERACTION_RANGE) if player != null else ""
		if place != "":
			parts.append(_hint_for("lojas", "comprar de %s" % Town.owner_name(place)))
		if player != null and BuildSite.near(player.global_position) and FirstDays.is_open("construir"):
			parts.append([GameSettings.key_text("build_mode"), "construir"])
		return parts
	if closing and not shift_finished:
		return [["Falta", ", ".join(_left_to_do())], [GameSettings.key_text("start_day"), "fechar assim mesmo"]]
	return []


## A dica do E, ou o dia em que aquilo abre.
func _hint_for(area: String, text: String) -> Array:
	if FirstDays.is_open(area):
		return [GameSettings.key_text("interact"), text]
	return [FirstDays.day_text(area), FirstDays.step(area)["opens"]]


## A ação, ou o aviso de que aquilo ainda não abriu.
func _if_open(area: String, action: Dictionary) -> Dictionary:
	if FirstDays.is_open(area):
		return action
	return {"kind": "closed", "text": FirstDays.closed_text(area), "icon": action["icon"]}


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
	follow_camera.shake_scale = settings.camera_shake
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
			"notes": day_notes,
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
	var noted := planning and not _panel_open() and not wilds.enabled and not build.is_active()
	var traffic := _traffic()
	hud.show_day_note(plan if noted else null, traffic.groups_today(), traffic.needs_tables())
	var camera := get_viewport().get_camera_3d()
	if camera == null or player == null:
		return
	var action := _get_available_action()
	_update_table_bubbles(camera, action.get("mesa"))
	_update_queue_bubbles(camera)
	_update_mess_bubbles(camera)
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
			hud.show_action(head, action.get("icon"), action.get("kind") in ["blocked", "closed"])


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
	if closing:
		# A faixa do que falta para fechar ocupa o alto da tela.
		top += CLOSING_HINT_HEIGHT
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


## Com o tempo esgotado, a sujeira do chão segura o fim do dia: um balão mostra onde
## ela está, mesmo fora da tela.
func _update_mess_bubbles(camera: Camera3D) -> void:
	var keep: Array[String] = []
	if closing:
		for mess in messes:
			var key := "mess_%d" % mess.get_instance_id()
			keep.append(key)
			var bubble := hud.bubble(key)
			bubble.show_state(UiIcons.MOP)
			bubble.visible = true
			bubble.place_at(_bubble_point(camera, mess.global_position + Vector3(0.0, 0.6, 0.0), bubble.size))
	hud.prune_bubbles("mess_", keep)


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


## A mão com a comida desta mesa: o pedido dela ou, senão, o mesmo prato feito para
## outra (-1: nenhuma).
func _hand_with_food_for(table: Table) -> int:
	if table.state != Table.State.WAITING_FOR_FOOD:
		return -1
	var exact := _hand_holding(table.order)
	if exact >= 0:
		return exact
	for index in range(hands.size()):
		var held: Order = hands[index]["order"]
		if held != null and held.dish.id == table.order.dish.id:
			return index
	return -1


## O ícone do que ele oferece por engano a esta mesa, ou null se não traz nada que ela
## recusaria: a comida de outra mesa ou a bebida que ela não pediu.
func _wrong_offer(table: Table) -> Texture2D:
	if table.group == null or table.state not in [Table.State.WAITING_FOR_FOOD, Table.State.EATING]:
		return null
	for hand in hands:
		var held: Order = hand["order"]
		if held != null and table.state == Table.State.WAITING_FOR_FOOD:
			return held.dish.icon
		if hand["drink"] != Drink.NONE and table.waiting_for_drink():
			return Drink.icon(hand["drink"])
	return null


## A mesa recusa o que não pediu e perde paciência; o prato continua na mão.
func _refuse(table: Table) -> void:
	if _refuse_time > 0.0 or table.group == null:
		return
	_refuse_time = REFUSE_PAUSE
	table.group.refuse(WRONG_FOOD_PATIENCE)
	Sfx.play("bloqueio")
	if streak.lose():
		Sfx.play("combo_perdido", -4.0)
	if hud == null:
		return
	hud.flash("Não foi isso que esta mesa pediu!")
	var camera := get_viewport().get_camera_3d()
	var spot := table.position_3d() + Vector3(0.0, TABLE_BUBBLE_HEIGHT, 0.0)
	if camera != null and not camera.is_position_behind(spot):
		hud.pop_icon(camera.unproject_position(spot), UiIcons.FACE_ANGRY)


func _get_available_action() -> Dictionary:
	if shift_finished or player == null or _panel_open():
		return {}
	if build.is_active():
		return {}
	if wilds != null and wilds.enabled:
		return wilds.action()
	var best_action: Dictionary = {}
	var best_distance := INTERACTION_RANGE

	if planning:
		# Antes de abrir o salão: a lousa, o manequim, a bancada e os vendedores.
		var board_distance := _distance_to_role("lousa")
		if board_distance < best_distance:
			best_distance = board_distance
			best_action = {"kind": "menu_board", "icon": UiIcons.NOTEPAD}
		var mannequin_distance := _distance_to_role("manequim")
		if mannequin_distance < best_distance:
			best_distance = mannequin_distance
			best_action = _if_open("masmorra", {"kind": "armor", "icon": UiIcons.MANNEQUIN})
		var bench_distance := _distance_to(WORKBENCH_SPOT)
		if bench_distance < best_distance:
			best_distance = bench_distance
			best_action = _if_open("floresta", {"kind": "workbench", "icon": UiIcons.HAMMER})
		var cave_distance := _distance_to(DUNGEON_CAVE_SPOT)
		if cave_distance < best_distance:
			best_distance = cave_distance
			best_action = _if_open("masmorra", {"kind": "dungeon", "icon": UiIcons.STAIRS})
		var place := town.place_near(player.global_position, best_distance)
		if place != "":
			best_distance = _distance_to(town.talk_spot(place))
			best_action = _if_open("lojas", {"kind": "talk", "place": place, "icon": UiIcons.PERSON})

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
			var free_distance := _distance_to_area(table.area)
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
		var keg_distance := _distance_to_role("barril")
		if keg_distance < best_distance:
			best_distance = keg_distance
			if _free_hand() >= 0:
				best_action = {"kind": "fill", "icon": UiIcons.KEG}
			else:
				best_action = {"kind": "blocked", "icon": UiIcons.KEG}
		# A chaleira: uma rodada de chá, se há ervas.
		var kettle_distance := _distance_to_role("chaleira")
		if GameState.knows(Drink.TEA_RECIPE) and kettle_distance < best_distance:
			best_distance = kettle_distance
			if _free_hand() >= 0 and GameState.portions_available(Drink.tea()) > 0:
				best_action = {"kind": "brew", "icon": UiIcons.KETTLE}
			else:
				best_action = {"kind": "blocked", "icon": UiIcons.KETTLE}
		elif planning and not GameState.knows(Drink.TEA_RECIPE) and kettle_distance < best_distance:
			best_distance = kettle_distance
			best_action = {"kind": "closed", "text": "Falta a receita do chá: ela está num baú da Biblioteca afundada, no fundo da masmorra.", "icon": UiIcons.KETTLE}

	# As bebidas prontas: E pega uma (R devolve, ver _can_return_drink).
	var rack_distance := _distance_to_area(_counter_area(MUG_RACK_START, MUG_RACK_START + MUG_RACK_SPACING * 3.0))
	if rack_distance < best_distance and not ready_cups.is_empty() and _free_hand() >= 0:
		best_distance = rack_distance
		best_action = {"kind": "take_drink", "icon": Drink.icon(Drink.kind_of(ready_cups[_next_cup()]))}

	if _hands_with_dishes() > 0:
		var sink_distance := _distance_to_role("pia")
		if sink_distance < best_distance:
			best_distance = sink_distance
			best_action = {"kind": "sink", "icon": UiIcons.SINK}

	if _free_hand() >= 0:
		var ready_table := _find_ready_table()
		if ready_table != null:
			var counter_distance := _distance_to_area(_counter_area(COUNTER_FOOD_CENTER - 1.0, COUNTER_FOOD_CENTER + 1.0))
			if counter_distance < best_distance:
				best_distance = counter_distance
				best_action = {"kind": "pickup", "mesa": ready_table, "icon": ready_table.order.dish.icon}

	for table in tables:
		var icon: Texture2D = null
		match table.state:
			Table.State.WAITING_TO_ORDER:
				icon = UiIcons.NOTEPAD
			Table.State.WAITING_FOR_FOOD:
				if _hand_with_food_for(table) >= 0:
					icon = table.order.dish.icon
			Table.State.DIRTY:
				icon = UiIcons.DIRTY
		if icon == null and table.waiting_for_drink() and _hand_with_drink(table.wanted_drink) >= 0:
			icon = Drink.icon(table.wanted_drink)
		if icon == null:
			continue
		var table_distance := _distance_to_area(table.area)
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
	if not best_action.is_empty():
		return best_action
	# Nada certo por perto: ele ainda pode oferecer o que traz à mesa errada.
	for table in tables:
		var offered := _wrong_offer(table)
		var offer_distance := _distance_to_area(table.area)
		if offered != null and offer_distance < best_distance:
			best_distance = offer_distance
			best_action = {"kind": "wrong", "mesa": table, "icon": offered}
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
			_start_task("fill", FILL_TIME, _role_spot("barril"))
			Sfx.start_chore("encher")
		"brew":
			_start_task("brew", Drink.tea().prep_time, _role_spot("chaleira"))
			Sfx.start_chore("encher")
		"take_drink":
			_take_drink()
		"scrub":
			scrub_target = action["mess"]
			_start_task("scrub", FloorMess.SCRUB_TIME, scrub_target.global_position)
			Sfx.start_chore("esfregar")
		"table":
			_interact_with_table(action["mesa"])
		"wrong":
			_refuse(action["mesa"])
		"menu_board":
			menu_panel.open()
		"armor":
			armor_panel.open()
		"workbench":
			workbench_panel.open()
		"talk":
			shop_panel.talk(String(action["place"]))
		"dungeon":
			_enter_dungeon()
		"closed":
			if hud != null:
				hud.flash(String(action["text"]))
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
	group.sit_at(self, table.position_3d(), table.yaw)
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
		if other.position.distance_to(table.position) < NOISE_RANGE and not BuildRules.wall_between(GameState.building, other.position, table.position):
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
			var hand := _hand_with_food_for(table)
			if hand < 0:
				_serve_drink(table)
				return
			_claim_food(hand, table)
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
			if served_groups >= FirstDays.GROUPS_TO_SERVE:
				FirstDays.complete("servir")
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


## O prato da mão vira o desta mesa. Se era o de outra, que pediu o mesmo, as duas
## trocam de lugar na cozinha.
func _claim_food(hand: int, table: Table) -> void:
	var held: Order = hands[hand]["order"]
	if held == table.order:
		return
	var other_hand := _hand_holding(table.order)
	held.swap_progress(table.order)
	hands[hand]["order"] = table.order
	if other_hand >= 0:
		hands[other_hand]["order"] = held
	_refresh_counter_food()


func _on_table_group_gave_up(table: Table) -> void:
	_count_lost(1)
	# Quem desiste esperando a comida deixa o pedido para trás.
	var hand := _hand_holding(table.order)
	if hand >= 0:
		_empty_hand(hand)
	_refresh_counter_food()


func _on_table_order_ready(_table: Table) -> void:
	Sfx.play_at("prato_pronto", _counter_spot(COUNTER_FOOD_CENTER), 2.0)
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
## Devolve false se ainda não dá.
func _start_dash() -> bool:
	if shift_finished or player == null or dash_cooldown > 0.0 or task_time_left > 0.0 or waiter_action_lock > 0.0:
		return false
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
		var feet := Vector2(player.global_position.x, player.global_position.z)
		var spill := feet + Vector2(dash_direction.x, dash_direction.z) * 0.6
		if not _is_clear(feet, spill):
			spill = feet
		_spawn_mess(Vector3(spill.x, 0.0, spill.y), FloorMess.Kind.SPILL)
		Sfx.play("derramar")
	dash_time_left = DASH_TIME
	dash_cooldown = DASH_TIME + DASH_COOLDOWN
	_play_waiter_action("dash")
	Sfx.play("dash", -4.0)
	waiter_action_lock = minf(waiter_action_lock, DASH_TIME + 0.15)
	GameFeel.dash_start(self, player.global_position, dash_direction)
	return true


## The dirty dishes go into the tub and the waiter washes them for a while,
## longer when both hands bring dishes.
func _start_washing() -> void:
	var loads := _hands_with_dishes()
	if loads <= 0:
		return
	_start_task("wash", WASH_TIME_PER_LOAD * float(loads), _role_spot("pia"))
	Sfx.start_chore("lavar")
	_wash_effects(true)


## A espuma, os respingos e a água mexida da tina.
func _wash_effects(on: bool) -> void:
	var tub := site.node_of(site.find_role("pia"))
	if tub == null:
		return
	(tub.find_child("SinkSplash", true, false) as CPUParticles3D).emitting = on
	(tub.find_child("Foam", true, false) as Node3D).visible = on
	((tub.find_child("SinkWater", true, false) as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("agitation", 1.0 if on else 0.0)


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
	return _counter_spot(MUG_RACK_START + MUG_RACK_SPACING * float(index))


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
	return minf(_distance_to_role("cozinha"), _distance_to_role("barril")) < INTERACTION_RANGE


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
	messes.append(FloorMess.spawn(self, spot, kind))


## Quem sai dá a nota do atendimento (um rostinho sobe da mesa) e às vezes
## deixa migalhas no chão, ao lado da mesa.
func _on_table_group_left(table: Table, group: GuestGroup) -> void:
	_rate_group(table, group)
	if randf() >= CRUMBS_CHANCE:
		return
	# Num lugar em que ele alcance: sem parede no meio nem móvel em cima.
	for _try in range(8):
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(1.0, 1.5)
		var crumbs := table.position + offset
		if _is_clear(table.position, crumbs):
			_spawn_mess(Vector3(crumbs.x, 0.0, crumbs.y), FloorMess.Kind.CRUMBS)
			return


## A nota de um grupo que comeu, com o rostinho em cima da mesa.
func _rate_group(table: Table, group: GuestGroup) -> void:
	var score := Reputation.group_score(group.average_patience(), table.drink_served, _messes_near(table), short_menu)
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


## Dá para ir de `from` a `to` sem parede no meio, e nada barra `to`?
func _is_clear(from: Vector2, to: Vector2) -> bool:
	if BuildRules.wall_between(GameState.building, from, to):
		return false
	for entry in GameState.building:
		for area in BuildRules.blockers(BuildRules.piece_of(entry), entry):
			if area.grow(0.15).has_point(to):
				return false
	return true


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
	return maxf(1.0 - MESS_TIP_CUT * float(_messes_near(table)), 0.0) * Reputation.tip_multiplier(GameState.rating()) * float(Reputation.fame(GameState.reputation)["tip"]) * (1.0 + GameState.comfort())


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
	_wash_effects(false)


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


## Onde fica a vaga `index` de `count` pratos; com muitos, eles se apertam.
func _counter_food_position(index: int, count: int) -> Vector3:
	var spacing := minf(COUNTER_FOOD_SPACING, COUNTER_FOOD_WIDTH / maxf(count - 1, 1.0))
	return _counter_spot(COUNTER_FOOD_CENTER + (float(count - 1) * 0.5 - float(index)) * spacing, 0.05)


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
	# Ninguém traz mais gente do que cabe na maior mesa.
	var party_size := mini(_random_party_size(event.get("sizes", PARTY_SIZE_WEIGHTS)), _largest_table())
	var models := GuestGroup.models_for(profile)
	if profile == GuestGroup.PROFILE_HURRIED and event.has("models"):
		models.clear()
		for file_name: String in event["models"]:
			models.append(GuestGroup.CHARACTER_DIR + file_name)
	if is_critic:
		profile = GuestGroup.PROFILE_RELAXED
		party_size = 1
		models = [GuestGroup.CHARACTER_DIR + "Mage.glb"]
	var group := GuestGroup.new(next_group_id, profile, party_size, models, customer_animations, float(Reputation.fame(GameState.reputation)["patience"]))
	if is_critic:
		group.critic = true
		critic = group
		if hud != null:
			hud.flash("O crítico gastronômico chegou!")
	group.enter_queue(self)
	next_group_id += 1
	guest_queue.join(group)
	Sfx.play_at("chegou", Vector3(0.0, 1.4, ENTRANCE_Z), 2.0)


func _largest_table() -> int:
	var largest := 1
	for table in tables:
		largest = maxi(largest, table.capacity)
	return largest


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
	_wash_effects(false)
	player.position = WAITER_START
	player.rotation.y = PI * 0.5
	player.reset_physics_interpolation()
	if follow_camera != null:
		follow_camera.snap()
	player.velocity = Vector3.ZERO
	_set_waiter_animation("idle")
	site.set_door_open(true)
	if hud != null:
		hud.hide_summary()
	letter_panel.show_pending()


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
	Weathering.apply(model, false)
	return model


func _add_collision_box(parent: Node3D, position: Vector3, size: Vector3) -> void:
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = position
	parent.add_child(collision)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material
