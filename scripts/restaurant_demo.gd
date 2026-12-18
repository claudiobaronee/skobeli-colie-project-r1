extends Node3D

const ASSET_DIR := "res://assets/kaykit_restaurant/"
const FURNITURE_DIR := "res://assets/kaykit_furniture/"
const CUSTOMER_CHARACTER_DIR := "res://assets/kaykit_customers/characters/"
const CUSTOMER_ANIMATION_DIR := "res://assets/kaykit_customers/animations/"
const ROOM_SIZE := 16.0
const SHIFT_DURATION := 120.0
const INTERACTION_RANGE := 2.0
const MAX_QUEUE_SIZE := 3
## Lugares de cada mesa, na ordem de _build_tables: a fileira da frente tem
## mesas de dois lugares e a do fundo, de quatro.
const TABLE_CAPACITIES: Array[int] = [2, 2, 2, 4, 4, 4]
## Chance de cada tamanho de grupo (1 a 4 pessoas) chegar.
const PARTY_SIZE_WEIGHTS: Array[float] = [0.3, 0.4, 0.15, 0.15]
const WAITER_CHARACTER := CUSTOMER_CHARACTER_DIR + "Knight.glb"
const WAITER_SCALE := 0.55
## Aumenta a comida além da proporção real para o jogador enxergá-la de
## longe. Vale para o balcão, a mão do atendente e a mesa.
const FOOD_DISPLAY_SCALE := 2.5
## O prato cresce menos que a comida para não tomar a mesa inteira.
const PLATE_DISPLAY_SCALE := 2.0
const WAITER_HIDDEN_PARTS: Array[String] = ["_Helmet", "_HelmetVisor", "_Cape"]
## Game action name -> KayKit animation clip.
const WAITER_ANIMATIONS := {
	"idle": "Idle_A",
	"walk": "Walking_A",
	"pick_up": "PickUp",
	"interact": "Interact",
}

var player: CharacterBody3D
var waiter_animation_player: AnimationPlayer
var waiter_action_lock := 0.0
var food_hand_attachment: BoneAttachment3D
var held_food: Node3D
var counter_food: Node3D
var hud_label: Label
var mesas: Array[Mesa] = []
## The entrance is on the side wall near the front; the queue waits outside it.
const ENTRANCE_Z := ROOM_SIZE / 6.0
const CAMERA_SHIFT := 1.8
var fila := Fila.new(MAX_QUEUE_SIZE, Vector3(-1.6, 0.0, ENTRANCE_Z))
var cardapio := Cardapio.padrao()
var customer_animations: Dictionary = {}
var customer_character_paths: Array[String] = [
	CUSTOMER_CHARACTER_DIR + "Barbarian.glb",
	CUSTOMER_CHARACTER_DIR + "Knight.glb",
	CUSTOMER_CHARACTER_DIR + "Mage.glb",
	CUSTOMER_CHARACTER_DIR + "Ranger.glb",
	CUSTOMER_CHARACTER_DIR + "Rogue.glb",
	CUSTOMER_CHARACTER_DIR + "Rogue_Hooded.glb",
]
var shift_time_left := SHIFT_DURATION
var spawn_timer := 2.0
var pedido_em_maos: Pedido
var cash := 0
var tips := 0
var last_tip := -1
var served_groups := 0
var lost_groups := 0
var cleaned_tables := 0
var next_group_id := 1
var shift_finished := false
var walk_speed := 4.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	_setup_input()
	_build_world()
	_load_customer_animations()
	_build_room()
	_build_tables()
	_build_service_counter()
	_build_player()
	_build_camera()
	_build_hud()
	_update_hud()


func _process(delta: float) -> void:
	if shift_finished:
		_update_hud()
		return

	shift_time_left = maxf(shift_time_left - delta, 0.0)
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		_spawn_waiting_group()
		spawn_timer = 12.0

	lost_groups += fila.atualizar(delta)
	fila.atualizar_marcadores(_selected_group())
	for mesa in mesas:
		mesa.atualizar(delta)
	if shift_time_left <= 0.0:
		shift_finished = true
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.is_action_pressed("interact"):
		_perform_interaction()
	elif key_event.is_action_pressed("select_next_group") and not shift_finished:
		fila.selecionar_seguinte(_selected_group())
	elif key_event.is_action_pressed("restart_shift") and shift_finished:
		_restart_shift()
	else:
		for slot in range(1, MAX_QUEUE_SIZE + 1):
			if key_event.is_action_pressed("select_group_%d" % slot) and not shift_finished:
				fila.selecionar_posicao(slot)
				return


func _physics_process(delta: float) -> void:
	if player == null:
		return

	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Map movement to screen directions for the camera at the open front of the room.
	# The camera's screen-right points toward world -X, and screen-up toward world +Z.
	var direction := Vector3(-input_vector.x, 0.0, -input_vector.y)
	if direction.length_squared() > 1.0:
		direction = direction.normalized()

	player.velocity.x = direction.x * walk_speed
	player.velocity.z = direction.z * walk_speed
	if direction.length_squared() > 0.001:
		player.rotation.y = atan2(direction.x, direction.z)
	if waiter_action_lock > 0.0:
		waiter_action_lock = maxf(waiter_action_lock - delta, 0.0)
		if waiter_action_lock <= 0.0:
			_set_waiter_animation("walk" if direction.length_squared() > 0.001 else "idle")
	else:
		_set_waiter_animation("walk" if direction.length_squared() > 0.001 else "idle")

	if not player.is_on_floor():
		player.velocity.y -= gravity * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()


func _setup_input() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("interact", KEY_E)
	_add_key_action("restart_shift", KEY_R)
	_add_key_action("select_next_group", KEY_Q)
	_add_key_action("select_next_group", KEY_TAB)
	for slot in range(1, MAX_QUEUE_SIZE + 1):
		_add_key_action("select_group_%d" % slot, (KEY_0 + slot) as Key)


func _add_key_action(action_name: String, key: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for existing_event in InputMap.action_get_events(action_name):
		if existing_event is InputEventKey and existing_event.physical_keycode == key:
			return
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action_name, event)


func _build_world() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	# Blend the far ground with the restaurant floor so no blue-gray void frames the scene.
	environment.background_color = Color("dfc99e")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("fff0d8")
	environment.ambient_light_energy = 0.65
	world.environment = environment
	add_child(world)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sunlight.light_color = Color("fff0db")
	sunlight.light_energy = 1.15
	sunlight.shadow_enabled = true
	add_child(sunlight)
	_add_restaurant_lights()


func _add_restaurant_lights() -> void:
	for light_position in [Vector3(4.0, 3.5, 5.5), Vector3(8.0, 3.5, 5.5), Vector3(12.0, 3.5, 5.5), Vector3(8.0, 3.5, 10.5)]:
		var light := OmniLight3D.new()
		light.position = light_position
		light.light_color = Color("ffe2b6")
		light.light_energy = 1.0
		light.omni_range = 8.0
		light.shadow_enabled = false
		add_child(light)


func _build_room() -> void:
	_add_box(
		self,
		"Warm tile floor",
		Vector3(ROOM_SIZE * 0.5, -0.15, ROOM_SIZE * 0.5),
		Vector3(ROOM_SIZE + 32.0, 0.3, ROOM_SIZE + 32.0),
		Color("dfc99e")
	)
	_add_box(
		self,
		"Welcome mat",
		Vector3(0.5, 0.025, ENTRANCE_Z),
		Vector3(1.0, 0.05, 3.0),
		Color("71968b"),
		false
	)
	_add_furniture_model(self, "cactus_medium_A", Vector3(1.25, 0.0, 0.9), Vector3.ONE, 0.0)
	_add_furniture_model(self, "cactus_medium_B", Vector3(14.75, 0.0, 1.7), Vector3.ONE, 0.0)
	_add_furniture_model(self, "cactus_medium_B", Vector3(1.25, 0.0, 12.4), Vector3.ONE, 0.0)
	_add_furniture_model(self, "cactus_medium_A", Vector3(14.75, 0.0, 12.4), Vector3.ONE, 0.0)
	_add_furniture_model(self, "lamp_standing", Vector3(1.4, 0.0, 6.0), Vector3.ONE, 0.0)
	_add_furniture_model(self, "lamp_standing", Vector3(14.6, 0.0, 6.0), Vector3.ONE, 0.0)
	_add_furniture_model(self, "shelf_B_large_decorated", Vector3(3.0, 0.0, 15.15), Vector3.ONE, 0.0)

	# The back and front walls frame the restaurant; the entrance is on the side wall
	# at the screen's right, near the front, so the queue can wait outside it.
	for x in [ROOM_SIZE / 6.0, ROOM_SIZE / 2.0, ROOM_SIZE * 5.0 / 6.0]:
		var back_piece := "wall"
		if is_equal_approx(x, ROOM_SIZE * 0.5):
			back_piece = "wall_window_open"
		_add_wall(back_piece, Vector3(x, 0.0, ROOM_SIZE), 0.0)
		_add_wall("wall", Vector3(x, 0.0, 0.0), 0.0)

	for z in [ROOM_SIZE / 6.0, ROOM_SIZE / 2.0, ROOM_SIZE * 5.0 / 6.0]:
		var side_piece := "wall"
		if is_equal_approx(z, ROOM_SIZE * 0.5):
			side_piece = "wall_decorated"
		elif is_equal_approx(z, ENTRANCE_Z):
			side_piece = "wall_doorway"
		_add_wall(side_piece, Vector3(0.0, 0.0, z), PI * 0.5)
		_add_wall("wall", Vector3(ROOM_SIZE, 0.0, z), PI * 0.5)


func _add_wall(asset_name: String, position: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Wall_" + asset_name
	body.position = position
	body.rotation.y = yaw
	body.scale = Vector3(ROOM_SIZE / 12.0, 0.65, 1.0)
	add_child(body)
	_add_model(body, asset_name)
	if asset_name != "wall_doorway":
		_add_collision_box(body, Vector3(0.0, 2.0, 0.0), Vector3(4.0, 4.0, 0.5))


func _build_tables() -> void:
	var table_spots: Array[Vector2] = [
		Vector2(4.0, 3.3),
		Vector2(8.0, 3.3),
		Vector2(12.0, 3.3),
		Vector2(4.0, 8.8),
		Vector2(8.0, 8.8),
		Vector2(12.0, 8.8),
	]

	for index in range(table_spots.size()):
		var spot := table_spots[index]
		var table_name := "table_round_A_small"
		if index == 0 or index == 5:
			table_name = "table_round_A_small_decorated"
		var table := _make_static_model(
			table_name,
			Vector3(spot.x, 0.0, spot.y),
			0.0,
			Vector3(1.0, 1.0, 1.0),
			Vector3(1.45, 1.0, 1.45),
			Vector3(0.0, 0.5, 0.0)
		)
		table.name = "DiningTable_%02d" % (index + 1)
		var marker := Label3D.new()
		marker.name = "ServiceStatus"
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.font_size = 48
		marker.pixel_size = 0.01
		marker.outline_size = 8
		marker.position = Vector3(spot.x, 2.15, spot.y)
		add_child(marker)
		var capacity := TABLE_CAPACITIES[index]
		var mesa := Mesa.new(index, spot, capacity, marker)
		mesa.grupo_desistiu.connect(_on_mesa_grupo_desistiu)
		mesa.pedido_ficou_pronto.connect(_on_mesa_pedido_ficou_pronto)
		mesas.append(mesa)

		_add_chair(Vector3(spot.x, 0.0, spot.y - 1.05), 0.0, index)
		_add_chair(Vector3(spot.x, 0.0, spot.y + 1.05), PI, index + 1)
		if capacity >= 4:
			_add_chair(Vector3(spot.x - 1.05, 0.0, spot.y), PI * 0.5, index + 1)
			_add_chair(Vector3(spot.x + 1.05, 0.0, spot.y), -PI * 0.5, index)
		# Afastados do centro para não ficarem embaixo do prato servido.
		_add_model(self, "ketchup", Vector3(spot.x - 0.6, 1.02, spot.y), Vector3(0.22, 0.22, 0.22))
		_add_model(self, "mustard", Vector3(spot.x + 0.6, 1.02, spot.y), Vector3(0.22, 0.22, 0.22))


func _add_chair(position: Vector3, yaw: float, variation: int) -> void:
	var chair_name := "chair_A"
	if variation % 2 == 1:
		chair_name = "chair_B"
	_make_static_model(
		chair_name,
		position,
		yaw,
		Vector3.ONE,
		Vector3(0.72, 1.15, 0.72),
		Vector3(0.0, 0.58, 0.0)
	)


func _build_service_counter() -> void:
	_add_box(
		self,
		"Kitchen floor",
		Vector3(ROOM_SIZE * 0.5, 0.035, 14.35),
		Vector3(ROOM_SIZE, 0.07, 3.3),
		Color("9aa6a4"),
		false
	)
	for x in [5.0, 7.0, 9.0, 11.0]:
		_make_static_model(
			"kitchencounter_straight_A",
			Vector3(x, 0.0, 14.4),
			0.0,
			Vector3.ONE,
			Vector3(2.0, 1.0, 1.55),
			Vector3(0.0, 0.5, 0.0)
		)

	# The far end reads as a kitchen, while the center remains the pickup station.
	_add_model(self, "menu", Vector3(5.0, 1.05, 14.25), Vector3(1.0, 1.0, 1.0), 0.0)
	_make_static_model(
		"fridge_A",
		Vector3(2.1, 0.0, 14.5),
		0.0,
		Vector3(1.2, 1.2, 1.2),
		Vector3(1.4, 2.0, 1.4),
		Vector3(0.0, 1.0, 0.0)
	)
	_make_static_model(
		"kitchencounter_sink",
		Vector3(13.9, 0.0, 14.5),
		0.0,
		Vector3.ONE,
		Vector3(2.0, 1.0, 1.55),
		Vector3(0.0, 0.5, 0.0)
	)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Walkable_Test_Character"
	player.position = Vector3(ROOM_SIZE * 0.5, 0.0, 1.9)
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
	for mesh in waiter.find_children("*", "MeshInstance3D", true, false):
		for hidden_part in WAITER_HIDDEN_PARTS:
			if String(mesh.name).ends_with(hidden_part):
				mesh.visible = false
	var skeleton_nodes := waiter.find_children("*", "Skeleton3D", true, false)
	if not skeleton_nodes.is_empty():
		var skeleton := skeleton_nodes[0] as Skeleton3D
		var hand_bone_index := skeleton.find_bone("handslot.r")
		if hand_bone_index >= 0:
			food_hand_attachment = BoneAttachment3D.new()
			food_hand_attachment.name = "FoodHandAttachment"
			food_hand_attachment.bone_name = skeleton.get_bone_name(hand_bone_index)
			skeleton.add_child(food_hand_attachment)
		else:
			push_warning("The waiter right hand bone was not found; food will not attach to the hand.")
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
	var camera := Camera3D.new()
	camera.name = "ObliqueOverviewCamera"
	# Shifted toward the entrance side so the queue outside the door fits on screen.
	camera.position = Vector3(ROOM_SIZE * 0.5 - CAMERA_SHIFT, 18.0, -4.0)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 70.0
	add_child(camera)
	camera.look_at(Vector3(ROOM_SIZE * 0.5 - CAMERA_SHIFT, 0.6, ROOM_SIZE * 0.5), Vector3.UP)
	camera.current = true


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.position = Vector2(20.0, 18.0)
	panel.add_theme_stylebox_override("panel", _hud_panel_style())
	canvas.add_child(panel)

	hud_label = Label.new()
	hud_label.add_theme_color_override("font_color", Color("fff8e9"))
	hud_label.add_theme_font_size_override("font_size", 20)
	hud_label.add_theme_constant_override("line_spacing", 7)
	hud_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	panel.add_child(hud_label)


func _update_hud() -> void:
	if hud_label == null:
		return
	if shift_finished:
		hud_label.text = "TURNO ENCERRADO\nCaixa: $%d (gorjetas $%d)  |  Grupos atendidos: %d\nClientes perdidos: %d  |  Mesas limpas: %d\nR — começar outro turno" % [cash, tips, served_groups, lost_groups, cleaned_tables]
		return

	var total_seconds := int(ceil(shift_time_left))
	var minutes := total_seconds / 60
	var seconds := total_seconds % 60
	var order_text := "Mãos livres"
	if pedido_em_maos != null:
		order_text = "%s da mesa %d" % [pedido_em_maos.prato.nome, pedido_em_maos.numero_mesa]
	var action := _get_available_action()
	var prompt := "WASD mover  |  E interagir  |  Q ou 1-%d escolher grupo da fila" % MAX_QUEUE_SIZE
	if not action.is_empty():
		prompt = String(action["message"])
	elif not fila.esta_vazia() and _next_seatable_group() == null:
		prompt = "Nenhuma mesa livre comporta a fila — limpe ou libere uma mesa"
	var tip_text := "Gorjetas: $%d" % tips
	if last_tip >= 0:
		tip_text += " (última +$%d)" % last_tip
	hud_label.text = "TURNO DE TESTE  |  %02d:%02d\nCaixa: $%d  |  %s  |  Atendidos: %d\nPerdidos: %d  |  %s\n%s\n%s\n%s" % [minutes, seconds, cash, tip_text, served_groups, lost_groups, order_text, _queue_text(), _menu_text(), prompt]


## Cada grupo da fila com posição, tamanho, perfil e segundos de paciência;
## o grupo escolhido para sentar aparece entre » «.
func _queue_text() -> String:
	if fila.esta_vazia():
		return "Fila 0/%d: vazia" % MAX_QUEUE_SIZE
	var selected := _selected_group()
	var items := PackedStringArray()
	for grupo in fila.grupos():
		var item := "%d) %d %s, %s, %ds" % [
			fila.posicao_de(grupo),
			grupo.tamanho,
			"pessoa" if grupo.tamanho == 1 else "pessoas",
			grupo.perfil.to_lower(),
			ceili(maxf(grupo.paciencia, 0.0)),
		]
		if _find_table_for(grupo) == null:
			item += " (sem mesa)"
		items.append(("» %s «" % item) if grupo == selected else item)
	return "Fila %d/%d: %s" % [fila.tamanho(), MAX_QUEUE_SIZE, "   ".join(items)]


func _menu_text() -> String:
	var items := PackedStringArray()
	for prato in cardapio.pratos:
		items.append("%s %ds $%d" % [prato.nome, roundi(prato.tempo_de_preparo), prato.preco])
	return "Cardápio (por pessoa): " + "  ·  ".join(items)


func _get_available_action() -> Dictionary:
	if shift_finished or player == null:
		return {}
	var best_action: Dictionary = {}
	var best_distance := INTERACTION_RANGE

	var selected_group := _selected_group()
	if selected_group != null:
		var queue_distance := _distance_to(Vector3(0.8, 0.0, ENTRANCE_Z))
		if queue_distance < best_distance:
			best_distance = queue_distance
			var slot := fila.posicao_de(selected_group)
			var target_table := _find_table_for(selected_group)
			if target_table != null:
				best_action = {"kind": "seat", "grupo": selected_group, "message": "E — acomodar o grupo %d (%d) na mesa %d  |  Q troca de grupo" % [slot, selected_group.tamanho, target_table.numero()]}
			else:
				best_action = {"kind": "blocked", "message": "O grupo %d (%d) não cabe em nenhuma mesa livre  |  Q troca de grupo" % [slot, selected_group.tamanho]}

	if pedido_em_maos == null:
		var ready_table := _find_ready_table()
		if ready_table != null:
			var counter_distance := _distance_to(Vector3(ROOM_SIZE * 0.5, 0.0, 12.6))
			if counter_distance < best_distance:
				best_distance = counter_distance
				best_action = {"kind": "pickup", "mesa": ready_table, "message": "E — retirar %s da mesa %d" % [ready_table.pedido.prato.nome, ready_table.numero()]}

	for mesa in mesas:
		var message := ""
		match mesa.estado:
			Mesa.Estado.AGUARDANDO_PEDIDO:
				message = "E — anotar pedido da mesa %d" % mesa.numero()
			Mesa.Estado.AGUARDANDO_COMIDA:
				if pedido_em_maos != null and mesa.pedido == pedido_em_maos:
					message = "E — servir %s à mesa %d" % [pedido_em_maos.prato.nome, mesa.numero()]
			Mesa.Estado.SUJA:
				message = "E — limpar a mesa %d" % mesa.numero()
		if message.is_empty():
			continue
		var table_distance := _distance_to(mesa.posicao_3d())
		if table_distance < best_distance:
			best_distance = table_distance
			best_action = {"kind": "table", "mesa": mesa, "message": message}
	return best_action


func _distance_to(point: Vector3) -> float:
	return Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(point.x, point.z))


## A menor mesa livre em que o grupo cabe, para guardar as grandes para grupos grandes.
func _find_table_for(grupo: GrupoDeClientes) -> Mesa:
	var best: Mesa = null
	for mesa in mesas:
		if mesa.cabe(grupo) and (best == null or mesa.capacidade < best.capacidade):
			best = mesa
	return best


## O primeiro grupo da fila que cabe numa mesa livre.
func _next_seatable_group() -> GrupoDeClientes:
	return fila.primeiro_que(func(grupo: GrupoDeClientes) -> bool: return _find_table_for(grupo) != null)


## O grupo que E vai acomodar: o que o jogador escolheu ou, se ele não
## escolheu nenhum, o primeiro que cabe numa mesa livre (ou o primeiro da fila).
func _selected_group() -> GrupoDeClientes:
	if fila.selecionado != null:
		return fila.selecionado
	var seatable := _next_seatable_group()
	if seatable != null:
		return seatable
	return fila.primeiro_que(func(_grupo: GrupoDeClientes) -> bool: return true)


func _find_ready_table() -> Mesa:
	for mesa in mesas:
		if mesa.tem_pedido_pronto():
			return mesa
	return null


func _perform_interaction() -> void:
	var action := _get_available_action()
	if action.is_empty():
		return
	match String(action["kind"]):
		"seat":
			_seat_group(action["grupo"])
		"pickup":
			_pick_up_order(action["mesa"])
		"table":
			_interact_with_table(action["mesa"])


func _seat_group(grupo: GrupoDeClientes) -> void:
	if grupo == null or fila.posicao_de(grupo) == 0:
		return
	var mesa := _find_table_for(grupo)
	if mesa == null:
		return
	fila.chamar(grupo)
	grupo.sentar(self, mesa.posicao_3d())
	mesa.acomodar(grupo)


func _pick_up_order(mesa: Mesa) -> void:
	if mesa == null or pedido_em_maos != null:
		return
	if not mesa.tem_pedido_pronto():
		return
	pedido_em_maos = mesa.pedido
	_play_waiter_action("pick_up")
	_move_counter_food_to_hand()
	mesa.retirar_pedido()
	_refresh_counter_food()


func _interact_with_table(mesa: Mesa) -> void:
	match mesa.estado:
		Mesa.Estado.AGUARDANDO_PEDIDO:
			mesa.anotar_pedido(cardapio.escolher_para(mesa.grupo.perfil))
		Mesa.Estado.AGUARDANDO_COMIDA:
			if pedido_em_maos == null or mesa.pedido != pedido_em_maos:
				return
			var prato := pedido_em_maos.prato
			var bill := pedido_em_maos.valor()
			pedido_em_maos = null
			var meal := _create_table_meal(mesa.posicao)
			_play_waiter_action("interact")
			_deliver_held_food(meal, mesa.posicao, prato)
			var tip := mesa.servir(meal)
			cash += bill + tip
			tips += tip
			last_tip = tip
			served_groups += 1
		Mesa.Estado.SUJA:
			mesa.limpar()
			cleaned_tables += 1


func _on_mesa_grupo_desistiu(mesa: Mesa) -> void:
	lost_groups += 1
	# Quem desiste esperando a comida deixa o pedido para trás.
	if pedido_em_maos != null and mesa.pedido == pedido_em_maos:
		pedido_em_maos = null
		if held_food != null and is_instance_valid(held_food):
			held_food.queue_free()
		held_food = null
	_refresh_counter_food()


func _on_mesa_pedido_ficou_pronto(_mesa: Mesa) -> void:
	_refresh_counter_food()


func _create_table_meal(spot: Vector2) -> Node3D:
	var meal := Node3D.new()
	meal.name = "ServedMeal"
	meal.position = Vector3(spot.x, 0.0, spot.y)
	add_child(meal)
	_add_model(meal, "plate", Vector3(0.0, 1.01, 0.0), Vector3.ONE * 0.48 * PLATE_DISPLAY_SCALE)
	return meal


func _deliver_held_food(meal: Node3D, spot: Vector2, prato: Prato) -> void:
	var food_scale := Vector3.ONE * prato.escala_modelo * FOOD_DISPLAY_SCALE
	if held_food == null or not is_instance_valid(held_food):
		_add_model(meal, prato.modelo, Vector3(0.0, 1.10, 0.0), food_scale)
		return
	var delivered_food := held_food
	held_food = null
	delivered_food.reparent(self, true)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(delivered_food, "global_position", Vector3(spot.x, 1.14, spot.y), 0.45)
	tween.tween_property(delivered_food, "global_rotation", Vector3.ZERO, 0.45)
	tween.tween_property(delivered_food, "scale", food_scale, 0.45)
	tween.finished.connect(func() -> void:
		if not is_instance_valid(delivered_food) or not is_instance_valid(meal):
			return
		delivered_food.reparent(meal, false)
		delivered_food.position = Vector3(0.0, 1.10, 0.0)
		delivered_food.rotation = Vector3.ZERO
		delivered_food.scale = food_scale
	)


## Mostra no balcão o prato do próximo pedido pronto (o mesmo que "retirar" pega).
func _refresh_counter_food() -> void:
	var ready_table := _find_ready_table()
	var counter_has_food := counter_food != null and is_instance_valid(counter_food)
	if counter_has_food and ready_table != null and counter_food.get_meta("pedido") == ready_table.pedido:
		return
	if counter_has_food:
		counter_food.queue_free()
	counter_food = null
	if ready_table == null:
		return
	var prato := ready_table.pedido.prato
	counter_food = _add_model(
		self,
		prato.modelo,
		Vector3(ROOM_SIZE * 0.5, 1.08, 14.15),
		Vector3.ONE * prato.escala_modelo * FOOD_DISPLAY_SCALE,
		0.0
	)
	counter_food.set_meta("pedido", ready_table.pedido)


func _move_counter_food_to_hand() -> void:
	if counter_food == null or not is_instance_valid(counter_food):
		_refresh_counter_food()
	if counter_food == null or not is_instance_valid(counter_food):
		return
	held_food = counter_food
	counter_food = null
	var target_parent: Node3D = food_hand_attachment if food_hand_attachment != null else player
	held_food.reparent(target_parent, true)
	var hand_position := Vector3(0.0, 0.1, 0.0) if food_hand_attachment != null else Vector3(0.0, 1.0, 0.28)
	# The hand bone sits inside the scaled waiter, so undo that scale for the food.
	var hand_scale := 0.18 * FOOD_DISPLAY_SCALE
	if food_hand_attachment != null:
		hand_scale /= WAITER_SCALE
	var tween := create_tween().set_parallel(true)
	tween.tween_property(held_food, "position", hand_position, 0.35)
	tween.tween_property(held_food, "rotation", Vector3.ZERO, 0.35)
	tween.tween_property(held_food, "scale", Vector3.ONE * hand_scale, 0.35)


func _spawn_waiting_group() -> void:
	if fila.esta_cheia():
		lost_groups += 1
		return
	var profile := GrupoDeClientes.PERFIL_COM_PRESSA if randf() < 0.5 else GrupoDeClientes.PERFIL_TRANQUILO
	var party_size := _random_party_size()
	var grupo := GrupoDeClientes.new(next_group_id, profile, party_size, customer_character_paths, customer_animations)
	grupo.entrar_na_fila(self)
	next_group_id += 1
	fila.entrar(grupo)


func _random_party_size() -> int:
	var roll := randf()
	for index in range(PARTY_SIZE_WEIGHTS.size()):
		roll -= PARTY_SIZE_WEIGHTS[index]
		if roll <= 0.0:
			return index + 1
	return PARTY_SIZE_WEIGHTS.size()


func _load_customer_animations() -> void:
	var animation_files := [
		"Rig_Medium_General.glb",
		"Rig_Medium_MovementBasic.glb",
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
	if held_food != null and is_instance_valid(held_food):
		held_food.queue_free()
	held_food = null
	if counter_food != null and is_instance_valid(counter_food):
		counter_food.queue_free()
	counter_food = null
	fila.esvaziar()
	for mesa in mesas:
		mesa.resetar()
	shift_time_left = SHIFT_DURATION
	spawn_timer = 2.0
	pedido_em_maos = null
	cash = 0
	tips = 0
	last_tip = -1
	served_groups = 0
	lost_groups = 0
	cleaned_tables = 0
	shift_finished = false
	waiter_action_lock = 0.0
	player.position = Vector3(ROOM_SIZE * 0.5, 0.0, 1.9)
	player.velocity = Vector3.ZERO
	_set_waiter_animation("idle")


func _hud_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.18, 0.2, 0.86)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_left = 12
	style.corner_radius_bottom_right = 12
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 12.0
	style.content_margin_bottom = 12.0
	return style


func _make_static_model(
	asset_name: String,
	position: Vector3,
	yaw: float,
	model_scale: Vector3,
	collider_size: Vector3,
	collider_position: Vector3
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = position
	body.rotation.y = yaw
	add_child(body)
	_add_model(body, asset_name, Vector3.ZERO, model_scale, 0.0)
	_add_collision_box(body, collider_position, collider_size)
	return body


func _add_model(
	parent: Node3D,
	asset_name: String,
	position: Vector3 = Vector3.ZERO,
	model_scale: Vector3 = Vector3.ONE,
	yaw: float = 0.0
) -> Node3D:
	var path := ASSET_DIR + asset_name + ".gltf"
	var packed_scene := load(path) as PackedScene
	if packed_scene == null:
		push_error("Could not load restaurant asset: " + path)
		return Node3D.new()
	var model := packed_scene.instantiate() as Node3D
	model.position = position
	model.rotation.y = yaw
	model.scale = model_scale
	parent.add_child(model)
	return model


func _add_furniture_model(
	parent: Node3D,
	asset_name: String,
	position: Vector3,
	model_scale: Vector3,
	yaw: float
) -> Node3D:
	var path := FURNITURE_DIR + asset_name + ".gltf"
	var packed_scene := load(path) as PackedScene
	if packed_scene == null:
		push_error("Could not load furniture asset: " + path)
		return Node3D.new()
	var model := packed_scene.instantiate() as Node3D
	model.position = position
	model.scale = model_scale
	model.rotation.y = yaw
	parent.add_child(model)
	return model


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
