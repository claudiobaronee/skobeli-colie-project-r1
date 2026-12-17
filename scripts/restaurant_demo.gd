extends Node3D

const ASSET_DIR := "res://assets/kaykit_restaurant/"
const FURNITURE_DIR := "res://assets/kaykit_furniture/"
const CUSTOMER_CHARACTER_DIR := "res://assets/kaykit_customers/characters/"
const CUSTOMER_ANIMATION_DIR := "res://assets/kaykit_customers/animations/"
const ROOM_SIZE := 16.0
const SHIFT_DURATION := 120.0
const INTERACTION_RANGE := 2.0
const MAX_QUEUE_SIZE := 3

var player: CharacterBody3D
var waiter_animation_player: AnimationPlayer
var waiter_action_lock := 0.0
var food_hand_attachment: BoneAttachment3D
var held_food: Node3D
var counter_food: Node3D
var hud_label: Label
var table_data: Array[Dictionary] = []
var waiting_groups: Array[Dictionary] = []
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
var player_holds_order := -1
var cash := 0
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

	_update_waiting_groups(delta)
	_update_tables(delta)
	if shift_time_left <= 0.0:
		shift_finished = true
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.is_action_pressed("interact"):
		_perform_interaction()
	elif key_event.is_action_pressed("restart_shift") and shift_finished:
		_restart_shift()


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
		Vector3(ROOM_SIZE * 0.5, 0.025, 0.5),
		Vector3(3.0, 0.05, 1.0),
		Color("71968b"),
		false
	)
	_add_furniture_model(self, "cactus_medium_A", Vector3(1.25, 0.0, 1.7), Vector3.ONE, 0.0)
	_add_furniture_model(self, "cactus_medium_B", Vector3(14.75, 0.0, 1.7), Vector3.ONE, 0.0)
	_add_furniture_model(self, "cactus_medium_B", Vector3(1.25, 0.0, 12.4), Vector3.ONE, 0.0)
	_add_furniture_model(self, "cactus_medium_A", Vector3(14.75, 0.0, 12.4), Vector3.ONE, 0.0)
	_add_furniture_model(self, "lamp_standing", Vector3(1.4, 0.0, 6.0), Vector3.ONE, 0.0)
	_add_furniture_model(self, "lamp_standing", Vector3(14.6, 0.0, 6.0), Vector3.ONE, 0.0)
	_add_furniture_model(self, "shelf_B_large_decorated", Vector3(3.0, 0.0, 15.15), Vector3.ONE, 0.0)

	# The back wall and sides frame the restaurant; the front has a proper entrance.
	for x in [ROOM_SIZE / 6.0, ROOM_SIZE / 2.0, ROOM_SIZE * 5.0 / 6.0]:
		var back_piece := "wall"
		if is_equal_approx(x, ROOM_SIZE * 0.5):
			back_piece = "wall_window_open"
		_add_wall(back_piece, Vector3(x, 0.0, ROOM_SIZE), 0.0)
		var front_piece := "wall"
		if is_equal_approx(x, ROOM_SIZE * 0.5):
			front_piece = "wall_doorway"
		_add_wall(front_piece, Vector3(x, 0.0, 0.0), 0.0)

	for z in [ROOM_SIZE / 6.0, ROOM_SIZE / 2.0, ROOM_SIZE * 5.0 / 6.0]:
		var side_piece := "wall"
		if is_equal_approx(z, ROOM_SIZE * 0.5):
			side_piece = "wall_decorated"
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
		table_data.append({
			"position": spot,
			"state": "free",
			"profile": "",
			"patience": 0.0,
			"timer": 0.0,
			"party_size": 1,
			"guest_visual": null,
			"meal_visual": null,
			"marker": marker,
		})
		_update_table_marker(index)

		_add_chair(Vector3(spot.x, 0.0, spot.y - 1.05), 0.0, index)
		_add_chair(Vector3(spot.x, 0.0, spot.y + 1.05), PI, index + 1)
		_add_chair(Vector3(spot.x - 1.05, 0.0, spot.y), PI * 0.5, index + 1)
		_add_chair(Vector3(spot.x + 1.05, 0.0, spot.y), -PI * 0.5, index)
		_add_model(self, "ketchup", Vector3(spot.x - 0.34, 1.02, spot.y), Vector3(0.22, 0.22, 0.22))
		_add_model(self, "mustard", Vector3(spot.x + 0.34, 1.02, spot.y), Vector3(0.22, 0.22, 0.22))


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

	var waiter_scene := load("res://assets/diner_waiter.glb") as PackedScene
	if waiter_scene == null:
		push_error("Could not load the diner waiter GLB.")
		return
	var waiter := waiter_scene.instantiate() as Node3D
	waiter.name = "DinerWaiter"
	# Keep the imported forward axis aligned with the movement controller.
	waiter.rotation.y = 0.0
	player.add_child(waiter)
	var skeleton_nodes := waiter.find_children("*", "Skeleton3D", true, false)
	if not skeleton_nodes.is_empty():
		var skeleton := skeleton_nodes[0] as Skeleton3D
		var hand_bone_index := skeleton.find_bone("mixamorig:RightHand")
		if hand_bone_index >= 0:
			food_hand_attachment = BoneAttachment3D.new()
			food_hand_attachment.name = "FoodHandAttachment"
			food_hand_attachment.bone_name = skeleton.get_bone_name(hand_bone_index)
			skeleton.add_child(food_hand_attachment)
		else:
			push_warning("The waiter right hand bone was not found; food will not attach to the hand.")
	var animation_nodes := waiter.find_children("*", "AnimationPlayer", true, false)
	if not animation_nodes.is_empty():
		waiter_animation_player = animation_nodes[0] as AnimationPlayer
		_set_waiter_animation("idle")
	else:
		push_warning("The waiter model loaded without an AnimationPlayer.")


func _set_waiter_animation(animation_name: String) -> void:
	if waiter_animation_player == null:
		return
	var selected_animation := ""
	for available_animation in waiter_animation_player.get_animation_list():
		if available_animation.to_lower() == animation_name.to_lower() or available_animation.to_lower().ends_with("/" + animation_name.to_lower()):
			selected_animation = available_animation
			break
	if selected_animation.is_empty():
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
	camera.position = Vector3(ROOM_SIZE * 0.5, 18.0, -4.0)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 70.0
	add_child(camera)
	camera.look_at(Vector3(ROOM_SIZE * 0.5, 0.6, ROOM_SIZE * 0.5), Vector3.UP)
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
		hud_label.text = "TURNO ENCERRADO\nCaixa: $%d  |  Grupos atendidos: %d\nClientes perdidos: %d  |  Mesas limpas: %d\nR — começar outro turno" % [cash, served_groups, lost_groups, cleaned_tables]
		return

	var total_seconds := int(ceil(shift_time_left))
	var minutes := total_seconds / 60
	var seconds := total_seconds % 60
	var order_text := "Mãos livres"
	if player_holds_order >= 0:
		order_text = "Pedido da mesa %d" % (player_holds_order + 1)
	var action := _get_available_action()
	var prompt := "WASD mover  |  E interagir"
	if not action.is_empty():
		prompt = String(action["message"])
	elif not waiting_groups.is_empty() and _find_free_table() < 0:
		prompt = "Salão cheio — limpe uma mesa para acomodar a fila"
	hud_label.text = "TURNO DE TESTE  |  %02d:%02d\nCaixa: $%d  |  Atendidos: %d\nFila: %d/%d  |  Perdidos: %d  |  %s\n%s" % [minutes, seconds, cash, served_groups, waiting_groups.size(), MAX_QUEUE_SIZE, lost_groups, order_text, prompt]


func _get_available_action() -> Dictionary:
	if shift_finished or player == null:
		return {}
	var best_action: Dictionary = {}
	var best_distance := INTERACTION_RANGE

	if not waiting_groups.is_empty() and _find_free_table() >= 0:
		var queue_distance := _distance_to(Vector3(ROOM_SIZE * 0.5, 0.0, 0.8))
		if queue_distance < best_distance:
			best_distance = queue_distance
			best_action = {"kind": "seat", "message": "E — acomodar grupo na fila"}

	if player_holds_order < 0:
		var ready_table := _find_ready_table()
		if ready_table >= 0:
			var counter_distance := _distance_to(Vector3(ROOM_SIZE * 0.5, 0.0, 12.6))
			if counter_distance < best_distance:
				best_distance = counter_distance
				best_action = {"kind": "pickup", "index": ready_table, "message": "E — retirar pedido da mesa %d" % (ready_table + 1)}

	for index in range(table_data.size()):
		var table: Dictionary = table_data[index]
		var message := ""
		match String(table["state"]):
			"needs_order":
				message = "E — anotar pedido da mesa %d" % (index + 1)
			"carrying":
				if player_holds_order == index:
					message = "E — servir a mesa %d" % (index + 1)
			"dirty":
				message = "E — limpar a mesa %d" % (index + 1)
		if message.is_empty():
			continue
		var spot: Vector2 = table["position"]
		var table_distance := _distance_to(Vector3(spot.x, 0.0, spot.y))
		if table_distance < best_distance:
			best_distance = table_distance
			best_action = {"kind": "table", "index": index, "message": message}
	return best_action


func _distance_to(point: Vector3) -> float:
	return Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(point.x, point.z))


func _find_free_table() -> int:
	for index in range(table_data.size()):
		if table_data[index]["state"] == "free":
			return index
	return -1


func _find_ready_table() -> int:
	for index in range(table_data.size()):
		if table_data[index]["state"] == "ready":
			return index
	return -1


func _perform_interaction() -> void:
	var action := _get_available_action()
	if action.is_empty():
		return
	match String(action["kind"]):
		"seat":
			_seat_next_group()
		"pickup":
			_pick_up_order(int(action["index"]))
		"table":
			_interact_with_table(int(action["index"]))


func _seat_next_group() -> void:
	var table_index := _find_free_table()
	if table_index < 0 or waiting_groups.is_empty():
		return
	var group: Dictionary = waiting_groups.pop_front()
	_remove_guest_visual(group["visual"])
	var table: Dictionary = table_data[table_index]
	var spot: Vector2 = table["position"]
	table["profile"] = group["profile"]
	table["party_size"] = group["party_size"]
	table["patience"] = 22.0 if group["profile"] == "Com pressa" else 34.0
	table["guest_visual"] = _make_guest_group(
		Vector3(spot.x, 0.0, spot.y),
		String(group["profile"]),
		true,
		int(group["party_size"])
	)
	_set_table_state(table_index, "needs_order")
	_refresh_queue_positions()


func _pick_up_order(table_index: int) -> void:
	if table_index < 0 or table_index >= table_data.size() or player_holds_order >= 0:
		return
	if table_data[table_index]["state"] != "ready":
		return
	player_holds_order = table_index
	_play_waiter_action("pick_up")
	_move_counter_food_to_hand()
	_set_table_state(table_index, "carrying")
	_ensure_counter_food_available()


func _interact_with_table(table_index: int) -> void:
	var table: Dictionary = table_data[table_index]
	match String(table["state"]):
		"needs_order":
			table["timer"] = 5.0
			_set_table_state(table_index, "preparing")
		"carrying":
			if player_holds_order != table_index:
				return
			player_holds_order = -1
			table["timer"] = 8.0
			table["meal_visual"] = _create_table_meal(table["position"])
			_play_waiter_action("interact")
			_deliver_held_food(table["meal_visual"], table["position"])
			cash += 20
			served_groups += 1
			_set_table_state(table_index, "eating")
		"dirty":
			_remove_guest_visual(table["meal_visual"])
			table["meal_visual"] = null
			cleaned_tables += 1
			_set_table_state(table_index, "free")


func _create_table_meal(spot: Vector2) -> Node3D:
	var meal := Node3D.new()
	meal.name = "ServedMeal"
	meal.position = Vector3(spot.x, 0.0, spot.y)
	add_child(meal)
	_add_model(meal, "plate", Vector3(0.0, 1.01, 0.0), Vector3(0.48, 0.48, 0.48))
	return meal


func _deliver_held_food(meal: Node3D, spot: Vector2) -> void:
	if held_food == null or not is_instance_valid(held_food):
		_add_model(meal, "food_burger", Vector3(0.0, 1.10, 0.0), Vector3(0.22, 0.22, 0.22))
		return
	var delivered_food := held_food
	held_food = null
	delivered_food.reparent(self, true)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(delivered_food, "global_position", Vector3(spot.x, 1.14, spot.y), 0.45)
	tween.tween_property(delivered_food, "global_rotation", Vector3.ZERO, 0.45)
	tween.tween_property(delivered_food, "scale", Vector3(0.22, 0.22, 0.22), 0.45)
	tween.finished.connect(func() -> void:
		if not is_instance_valid(delivered_food) or not is_instance_valid(meal):
			return
		delivered_food.reparent(meal, false)
		delivered_food.position = Vector3(0.0, 1.10, 0.0)
		delivered_food.rotation = Vector3.ZERO
		delivered_food.scale = Vector3(0.22, 0.22, 0.22)
	)


func _ensure_counter_food_available() -> void:
	if _find_ready_table() < 0 or (counter_food != null and is_instance_valid(counter_food)):
		return
	counter_food = _add_model(
		self,
		"food_burger",
		Vector3(ROOM_SIZE * 0.5, 1.08, 14.15),
		Vector3(0.22, 0.22, 0.22),
		0.0
	)


func _move_counter_food_to_hand() -> void:
	if counter_food == null or not is_instance_valid(counter_food):
		_ensure_counter_food_available()
	if counter_food == null or not is_instance_valid(counter_food):
		return
	held_food = counter_food
	counter_food = null
	var target_parent: Node3D = food_hand_attachment if food_hand_attachment != null else player
	held_food.reparent(target_parent, true)
	var hand_position := Vector3(0.0, 0.02, 0.04) if food_hand_attachment != null else Vector3(0.0, 1.0, 0.28)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(held_food, "position", hand_position, 0.35)
	tween.tween_property(held_food, "rotation", Vector3.ZERO, 0.35)
	tween.tween_property(held_food, "scale", Vector3(0.18, 0.18, 0.18), 0.35)


func _spawn_waiting_group() -> void:
	if waiting_groups.size() >= MAX_QUEUE_SIZE:
		lost_groups += 1
		return
	var profile := "Com pressa" if randf() < 0.5 else "Tranquilo"
	var party_size := randi_range(1, 2)
	var visual := _make_guest_group(Vector3.ZERO, profile, false, party_size)
	var group := {
		"id": next_group_id,
		"profile": profile,
		"party_size": party_size,
		"patience": 22.0 if profile == "Com pressa" else 34.0,
		"visual": visual,
	}
	next_group_id += 1
	waiting_groups.append(group)
	_refresh_queue_positions()


func _refresh_queue_positions() -> void:
	for index in range(waiting_groups.size()):
		var group: Dictionary = waiting_groups[index]
		var visual: Node3D = group["visual"]
		var x_offset := -0.58 if index % 2 == 0 else 0.58
		var row := floori(float(index) / 2.0)
		visual.position = Vector3(ROOM_SIZE * 0.5 + x_offset, 0.0, 0.65 + float(row) * 0.75)


func _make_guest_group(position: Vector3, profile: String, seated: bool, party_size: int) -> Node3D:
	var group_root := Node3D.new()
	group_root.name = "GuestGroup"
	group_root.position = position
	add_child(group_root)
	var members: Array[Dictionary] = []
	for member_index in range(party_size):
		var character_path := customer_character_paths[randi_range(0, customer_character_paths.size() - 1)]
		var character_scene := load(character_path) as PackedScene
		if character_scene == null:
			push_error("Could not load customer character: " + character_path)
			continue
		var character := character_scene.instantiate() as Node3D
		character.name = "Customer_%02d" % member_index
		character.scale = Vector3(0.55, 0.55, 0.55)
		if seated:
			if member_index == 0:
				character.position = Vector3(0.0, 0.0, 1.04)
				character.rotation.y = PI
			else:
				character.position = Vector3(0.0, 0.0, -1.04)
				character.rotation.y = 0.0
		else:
			var x_offset := (float(member_index) - (float(party_size) - 1.0) * 0.5) * 0.55
			character.position = Vector3(x_offset, 0.0, 0.0)
		group_root.add_child(character)
		var animation_player := AnimationPlayer.new()
		animation_player.name = "CustomerAnimationPlayer"
		animation_player.root_node = NodePath("..")
		var library := AnimationLibrary.new()
		for animation_name in customer_animations:
			library.add_animation(String(animation_name), customer_animations[animation_name])
		animation_player.add_animation_library("", library)
		character.add_child(animation_player)
		var member := {"character": character, "animation_player": animation_player, "eat_timer": randf_range(0.8, 2.5)}
		members.append(member)
		_set_customer_animation(member, "Sit_Chair_Down" if seated else "Idle_A")
	group_root.set_meta("members", members)
	return group_root


func _update_waiting_groups(delta: float) -> void:
	var queue_changed := false
	for index in range(waiting_groups.size() - 1, -1, -1):
		var group: Dictionary = waiting_groups[index]
		group["patience"] = float(group["patience"]) - delta
		if float(group["patience"]) <= 0.0:
			_remove_guest_visual(group["visual"])
			waiting_groups.remove_at(index)
			lost_groups += 1
			queue_changed = true
	if queue_changed:
		_refresh_queue_positions()


func _update_tables(delta: float) -> void:
	for index in range(table_data.size()):
		var table: Dictionary = table_data[index]
		match String(table["state"]):
			"needs_order":
				table["patience"] = float(table["patience"]) - delta
				if float(table["patience"]) <= 0.0:
					_remove_guest_visual(table["guest_visual"])
					table["guest_visual"] = null
					lost_groups += 1
					_set_table_state(index, "free")
			"preparing", "eating", "leaving":
				table["timer"] = float(table["timer"]) - delta
				if table["state"] == "eating":
					_animate_customer_meal(table["guest_visual"], delta)
				if float(table["timer"]) <= 0.0:
					if table["state"] == "preparing":
						_set_table_state(index, "ready")
						_ensure_counter_food_available()
					elif table["state"] == "eating":
						table["timer"] = 0.8
						_set_table_state(index, "leaving")
					else:
						_remove_guest_visual(table["guest_visual"])
						table["guest_visual"] = null
						_set_table_state(index, "dirty")


func _set_table_state(index: int, new_state: String) -> void:
	var table: Dictionary = table_data[index]
	table["state"] = new_state
	_update_table_marker(index)
	if new_state == "eating":
		_set_guest_group_animation(table["guest_visual"], "Sit_Chair_Idle")
	elif new_state == "leaving":
		_set_guest_group_animation(table["guest_visual"], "Sit_Chair_StandUp")
	elif new_state == "needs_order":
		_set_guest_group_animation(table["guest_visual"], "Sit_Chair_Down")


func _update_table_marker(index: int) -> void:
	var table: Dictionary = table_data[index]
	var marker: Label3D = table["marker"]
	var text := ""
	var color := Color("ffffff")
	match String(table["state"]):
		"needs_order":
			text = "PEDIDO"
			color = Color("ffe08a")
		"preparing":
			text = "PREPARANDO"
			color = Color("c5e6ff")
		"ready":
			text = "PRONTO"
			color = Color("b5f0b0")
		"carrying":
			text = "ENTREGAR"
			color = Color("ffe08a")
		"eating":
			text = "COMENDO"
			color = Color("b5f0b0")
		"leaving":
			text = "SAINDO"
			color = Color("b5f0b0")
		"dirty":
			text = "LIMPAR"
			color = Color("ffb09c")
	marker.text = text
	marker.modulate = color
	marker.visible = not text.is_empty()


func _remove_guest_visual(visual: Variant) -> void:
	if visual is Node and is_instance_valid(visual):
		visual.queue_free()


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


func _set_customer_animation(member: Dictionary, animation_name: String) -> void:
	var animation_player: AnimationPlayer = member["animation_player"]
	if animation_player.has_animation(animation_name):
		animation_player.play(animation_name)


func _set_guest_group_animation(guest_group: Variant, animation_name: String) -> void:
	if not guest_group is Node3D or not is_instance_valid(guest_group):
		return
	if not guest_group.has_meta("members"):
		return
	for member in guest_group.get_meta("members"):
		_set_customer_animation(member, animation_name)


func _animate_customer_meal(guest_group: Variant, delta: float) -> void:
	if not guest_group is Node3D or not is_instance_valid(guest_group) or not guest_group.has_meta("members"):
		return
	var members: Array = guest_group.get_meta("members")
	for member in members:
		member["eat_timer"] = float(member["eat_timer"]) - delta
		if float(member["eat_timer"]) <= 0.0:
			var player: AnimationPlayer = member["animation_player"]
			if player.has_animation("Interact"):
				player.play("Interact")
				player.queue("Sit_Chair_Idle")
			member["eat_timer"] = randf_range(2.0, 4.0)


func _restart_shift() -> void:
	if held_food != null and is_instance_valid(held_food):
		held_food.queue_free()
	held_food = null
	if counter_food != null and is_instance_valid(counter_food):
		counter_food.queue_free()
	counter_food = null
	for group in waiting_groups:
		_remove_guest_visual(group["visual"])
	waiting_groups.clear()
	for index in range(table_data.size()):
		var table: Dictionary = table_data[index]
		_remove_guest_visual(table["guest_visual"])
		_remove_guest_visual(table["meal_visual"])
		table["guest_visual"] = null
		table["meal_visual"] = null
		table["patience"] = 0.0
		table["timer"] = 0.0
		_set_table_state(index, "free")
	shift_time_left = SHIFT_DURATION
	spawn_timer = 2.0
	player_holds_order = -1
	cash = 0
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
