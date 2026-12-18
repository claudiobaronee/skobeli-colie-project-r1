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
## Size of a table's dirty dishes (plate and leftovers) in the waiter's hand.
const DISHES_IN_HAND_SCALE := 0.5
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
## The waiter's two hands, right first. Each hand carries one thing at a time:
## an order to deliver or the dirty dishes from a table, which go to the sink.
## {"attachment": BoneAttachment3D or null, "pedido": Pedido or null,
##  "louca": bool, "food": Node3D or null (what the hand shows)}.
var hands: Array[Dictionary] = []
## Pratos prontos esperando no balcão, lado a lado, do mais antigo ao mais
## novo. Cada um guarda o seu Order no meta "order".
var counter_foods: Array[Node3D] = []
var hud_label: Label
var tables: Array[Table] = []
## The entrance is on the side wall near the front; the queue waits outside it.
const ENTRANCE_Z := ROOM_SIZE / 6.0
## Outside the building: a sidewalk all around and a street beyond it.
const SIDEWALK_WIDTH := 3.2
const ROAD_WIDTH := 6.0
const GRASS_COLOR := Color("47783a")
const ROAD_COLOR := Color("4b4f57")
const LANE_COLOR := Color("f2e6c2")
const SIDEWALK_COLOR := Color("b3ada2")
const CURB_COLOR := Color("85807a")
## Where the waiter stands to drop dirty dishes in the sink.
const SINK_SPOT := Vector3(13.9, 0.0, 12.6)
## The HUD is a column on the left edge of the screen.
const HUD_WIDTH := 252.0
const HUD_MARGIN := 16.0
const CAMERA_SHIFT := 1.0
## Os pratos prontos ficam enfileirados no balcão de retirada, centralizados nele.
const COUNTER_FOOD_CENTER := Vector3(ROOM_SIZE * 0.5, 1.08, 14.15)
const COUNTER_FOOD_SPACING := 0.85
## How far from the screen edges the waiter must stay, in pixels.
const SCREEN_EDGE_MARGIN := 24.0
## Roughly how tall the waiter is, so his head stays on screen too.
const WAITER_HEIGHT := 1.4
var guest_queue := GuestQueue.new(MAX_QUEUE_SIZE, Vector3(-1.6, 0.0, ENTRANCE_Z))
var menu := Menu.create_default()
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
var cash := 0
var tips := 0
var last_tip := -1
var served_groups := 0
var lost_groups := 0
var cleaned_tables := 0
var next_group_id := 1
var shift_finished := false
## After the shift time runs out the restaurant closes: no new groups, the queue
## goes home, and the waiter finishes the tables that are already seated.
var closing := false
var closing_time := 0.0
var sent_home_groups := 0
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

	if closing:
		closing_time += delta
	else:
		shift_time_left = maxf(shift_time_left - delta, 0.0)
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			_spawn_waiting_group()
			spawn_timer = 12.0

	lost_groups += guest_queue.update(delta)
	guest_queue.update_markers(_selected_group())
	for table in tables:
		table.update(delta)
	if not closing and shift_time_left <= 0.0:
		_start_closing()
	if closing and _service_done():
		shift_finished = true
	_update_hud()


## Time is up: nobody new comes in and the queue goes home. The groups still
## waiting are not counted as lost, since the restaurant sent them away.
func _start_closing() -> void:
	closing = true
	closing_time = 0.0
	sent_home_groups = guest_queue.size()
	guest_queue.clear()


## The service is over when every table is free and the waiter's hands are empty.
func _service_done() -> bool:
	for table in tables:
		if table.state != Table.State.FREE:
			return false
	for hand in hands:
		if hand["order"] != null or hand["dishes"]:
			return false
	return true


func _unhandled_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	if key_event.is_action_pressed("interact"):
		_perform_interaction()
	elif key_event.is_action_pressed("select_next_group") and not shift_finished:
		guest_queue.select_next(_selected_group())
	elif key_event.is_action_pressed("restart_shift") and shift_finished:
		_restart_shift()
	else:
		for slot in range(1, MAX_QUEUE_SIZE + 1):
			if key_event.is_action_pressed("select_group_%d" % slot) and not shift_finished:
				guest_queue.select_position(slot)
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
	var before := player.global_position
	player.move_and_slide()
	_keep_player_on_screen(before)


## Keeps the waiter inside what the camera shows and out from under the side
## panel. If a step would take him off screen, he keeps only the part of the
## step that stays on it, so he slides along the edge.
func _keep_player_on_screen(before: Vector3) -> void:
	var after := player.global_position
	if _on_screen(after):
		return
	for candidate in [Vector3(before.x, after.y, after.z), Vector3(after.x, after.y, before.z), before]:
		if _on_screen(candidate):
			player.global_position = candidate
			return


func _on_screen(spot: Vector3) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return true
	var area := get_viewport().get_visible_rect()
	area.position.x += HUD_MARGIN + HUD_WIDTH
	area.size.x -= HUD_MARGIN + HUD_WIDTH
	area = area.grow(-SCREEN_EDGE_MARGIN)
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		return true  # Window too small to judge (e.g. headless runs).
	for height in [0.0, WAITER_HEIGHT]:
		var point := spot + Vector3(0.0, height, 0.0)
		if camera.is_position_behind(point) or not area.has_point(camera.unproject_position(point)):
			return false
	return true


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
	# Blend the far ground with the grass outside so no blue-gray void frames the scene.
	environment.background_color = GRASS_COLOR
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
		Vector3(ROOM_SIZE, 0.3, ROOM_SIZE),
		Color("dfc99e")
	)
	_build_street()
	_add_box(
		self,
		"Welcome mat",
		Vector3(0.5, 0.025, ENTRANCE_Z),
		Vector3(1.0, 0.05, 3.0),
		Color("71968b"),
		false
	)
	_add_solid(_add_furniture_model(self, "cactus_medium_A", Vector3(1.25, 0.0, 1.3), Vector3.ONE, 0.0))
	_add_solid(_add_furniture_model(self, "cactus_medium_B", Vector3(14.75, 0.0, 1.3), Vector3.ONE, 0.0))
	_add_solid(_add_furniture_model(self, "cactus_medium_B", Vector3(1.25, 0.0, 12.4), Vector3.ONE, 0.0))
	_add_solid(_add_furniture_model(self, "cactus_medium_A", Vector3(14.75, 0.0, 12.4), Vector3.ONE, 0.0))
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
		if is_equal_approx(z, ENTRANCE_Z):
			side_piece = "wall_doorway"
		_add_wall(side_piece, Vector3(0.0, 0.0, z), PI * 0.5)
		_add_wall("wall", Vector3(ROOM_SIZE, 0.0, z), PI * 0.5)


## The outside of the restaurant: grass, a sidewalk all around the building
## (where the queue waits) and a street with lane markings and a crosswalk on
## the entrance side and in front. Made of plain boxes and the KayKit plants
## already in the project, so it needs no new assets.
func _build_street() -> void:
	var outer := ROOM_SIZE + 2.0 * (SIDEWALK_WIDTH + ROAD_WIDTH)
	_add_box(
		self,
		"Grass",
		Vector3(ROOM_SIZE * 0.5, -0.151, ROOM_SIZE * 0.5),
		Vector3(ROOM_SIZE + 80.0, 0.3, ROOM_SIZE + 80.0),
		GRASS_COLOR
	)
	# Roads: one along the entrance side, one along the front.
	var road_center := -SIDEWALK_WIDTH - ROAD_WIDTH * 0.5
	_add_box(self, "Side road", Vector3(road_center, 0.0, ROOM_SIZE * 0.5), Vector3(ROAD_WIDTH, 0.02, outer + 40.0), ROAD_COLOR, false)
	_add_box(self, "Front road", Vector3(ROOM_SIZE * 0.5, 0.0, road_center), Vector3(outer + 40.0, 0.02, ROAD_WIDTH), ROAD_COLOR, false)
	# Dashed center lines.
	var dash := 1.4
	var z := -SIDEWALK_WIDTH - ROAD_WIDTH
	while z < ROOM_SIZE + 24.0:
		_add_box(self, "Side lane dash", Vector3(road_center, 0.015, z), Vector3(0.14, 0.02, dash), LANE_COLOR, false)
		z += dash * 2.2
	var x := -SIDEWALK_WIDTH - ROAD_WIDTH
	while x < ROOM_SIZE + 24.0:
		_add_box(self, "Front lane dash", Vector3(x, 0.015, road_center), Vector3(dash, 0.02, 0.14), LANE_COLOR, false)
		x += dash * 2.2
	# Crosswalk across the side road, a little behind the queue.
	var crosswalk_z := ENTRANCE_Z + 7.0
	for stripe in range(-3, 4):
		_add_box(self, "Crosswalk stripe", Vector3(road_center, 0.016, crosswalk_z + float(stripe) * 0.5), Vector3(ROAD_WIDTH * 0.8, 0.02, 0.26), LANE_COLOR, false)
	# Sidewalk ring around the building.
	var walk := SIDEWALK_WIDTH
	var span := ROOM_SIZE + 2.0 * walk
	_add_box(self, "Sidewalk side", Vector3(-walk * 0.5, 0.02, ROOM_SIZE * 0.5), Vector3(walk, 0.04, span), SIDEWALK_COLOR, false)
	_add_box(self, "Sidewalk far side", Vector3(ROOM_SIZE + walk * 0.5, 0.02, ROOM_SIZE * 0.5), Vector3(walk, 0.04, span), SIDEWALK_COLOR, false)
	_add_box(self, "Sidewalk front", Vector3(ROOM_SIZE * 0.5, 0.02, -walk * 0.5), Vector3(ROOM_SIZE, 0.04, walk), SIDEWALK_COLOR, false)
	_add_box(self, "Sidewalk back", Vector3(ROOM_SIZE * 0.5, 0.02, ROOM_SIZE + walk * 0.5), Vector3(ROOM_SIZE, 0.04, walk), SIDEWALK_COLOR, false)
	# Curbs: a thin darker edge where the sidewalk meets the road.
	_add_box(self, "Curb side", Vector3(-walk, 0.03, ROOM_SIZE * 0.5), Vector3(0.12, 0.06, span), CURB_COLOR, false)
	_add_box(self, "Curb front", Vector3(ROOM_SIZE * 0.5, 0.03, -walk), Vector3(span, 0.06, 0.12), CURB_COLOR, false)
	# Plants along the sidewalk on the entrance side, clear of the queue.
	for plant_z in [14.0, 16.0]:
		_add_solid(_add_furniture_model(self, "cactus_medium_B", Vector3(-walk + 0.45, 0.04, plant_z), Vector3.ONE, 0.0))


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
		var table_model := _make_static_model(
			table_name,
			Vector3(spot.x, 0.0, spot.y),
			0.0,
			Vector3(1.0, 1.0, 1.0),
			Vector3(1.45, 1.0, 1.45),
			Vector3(0.0, 0.5, 0.0)
		)
		table_model.name = "DiningTable_%02d" % (index + 1)
		var marker := Label3D.new()
		marker.name = "ServiceStatus"
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.font_size = 48
		marker.pixel_size = 0.01
		marker.outline_size = 8
		marker.position = Vector3(spot.x, 2.15, spot.y)
		add_child(marker)
		var capacity := TABLE_CAPACITIES[index]
		var table := Table.new(index, spot, capacity, marker)
		table.group_gave_up.connect(_on_table_group_gave_up)
		table.order_ready.connect(_on_table_order_ready)
		tables.append(table)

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
	# The collider follows the fridge's real size, so the waiter can't walk into it.
	_add_solid(_add_model(self, "fridge_A", Vector3(2.1, 0.0, 14.5), Vector3(1.2, 1.2, 1.2), 0.0))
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
	var skeleton: Skeleton3D = skeleton_nodes[0] as Skeleton3D if not skeleton_nodes.is_empty() else null
	hands = []
	for bone_name in ["handslot.r", "handslot.l"]:
		var attachment: BoneAttachment3D = null
		if skeleton != null and skeleton.find_bone(bone_name) >= 0:
			attachment = BoneAttachment3D.new()
			attachment.name = "FoodHand_" + bone_name
			attachment.bone_name = bone_name
			skeleton.add_child(attachment)
		else:
			push_warning("Waiter hand bone not found: %s; food will float in front of the waiter." % bone_name)
		hands.append({"attachment": attachment, "order": null, "dishes": false, "food": null})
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

	# A column on the left edge, the side opposite the queue, so it never
	# covers the queue, the counter or the sink.
	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = HUD_MARGIN
	panel.offset_right = HUD_MARGIN + HUD_WIDTH
	panel.offset_top = HUD_MARGIN
	panel.offset_bottom = -HUD_MARGIN
	panel.add_theme_stylebox_override("panel", _hud_panel_style())
	canvas.add_child(panel)

	hud_label = Label.new()
	hud_label.add_theme_color_override("font_color", Color("fff8e9"))
	hud_label.add_theme_font_size_override("font_size", 20)
	hud_label.add_theme_constant_override("line_spacing", 5)
	hud_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud_label.size_flags_vertical = Control.SIZE_FILL
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	panel.add_child(hud_label)


func _update_hud() -> void:
	if hud_label == null:
		return
	if shift_finished:
		hud_label.text = "TURNO ENCERRADO\n\nCaixa: $%d\nGorjetas: $%d\nGrupos atendidos: %d\nClientes perdidos: %d\nMandados para casa no fechamento: %d\nMesas limpas: %d\nTempo para fechar o salão: %ds\n\nR — começar outro turno" % [cash, tips, served_groups, lost_groups, sent_home_groups, cleaned_tables, roundi(closing_time)]
		return

	var total_seconds := int(ceil(shift_time_left))
	var minutes := total_seconds / 60
	var seconds := total_seconds % 60
	var order_text := _hands_text()
	var action := _get_available_action()
	var prompt := "WASD mover\nE interagir\nQ ou 1-%d escolher grupo da fila" % MAX_QUEUE_SIZE
	if not action.is_empty():
		prompt = String(action["message"])
	elif closing:
		prompt = "Sirva, recolha a louça e leve tudo à pia para encerrar"
	elif not guest_queue.is_empty() and _next_seatable_group() == null:
		prompt = "Nenhuma mesa livre comporta a fila — limpe ou libere uma mesa"
	var tip_text := "Gorjetas: $%d" % tips
	if last_tip >= 0:
		tip_text += " (última +$%d)" % last_tip
	var header := "TURNO DE TESTE  %02d:%02d" % [minutes, seconds]
	if closing:
		header = "FECHANDO O SALÃO  +%ds\nSem novos clientes: termine as mesas" % roundi(closing_time)
	hud_label.text = "%s\n\nCaixa: $%d\n%s\nAtendidos: %d  ·  Perdidos: %d\n\n%s\n\n%s\n\n%s\n\n%s" % [header, cash, tip_text, served_groups, lost_groups, order_text, _queue_text(), _menu_text(), prompt]


## O que cada mão carrega, por exemplo "Mão direita: Hambúrguer (mesa 2)  |  Mão esquerda: livre".
func _hands_text() -> String:
	var parts := PackedStringArray()
	for index in range(hands.size()):
		var order: Order = hands[index]["order"]
		var label := "Mão direita" if index == 0 else "Mão esquerda"
		var content := "livre"
		if order != null:
			content = "%s (mesa %d)" % [order.dish.name, order.table_number]
		elif hands[index]["dishes"]:
			content = "louça suja"
		parts.append("%s: %s" % [label, content])
	return "\n".join(parts)


func _free_hand() -> int:
	for index in range(hands.size()):
		if hands[index]["order"] == null and not hands[index]["dishes"]:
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


## Cada grupo da fila com posição, tamanho, perfil e segundos de paciência;
## o grupo escolhido para sentar aparece entre » «.
func _queue_text() -> String:
	if guest_queue.is_empty():
		return "Fila 0/%d: vazia" % MAX_QUEUE_SIZE
	var selected := _selected_group()
	var items := PackedStringArray()
	for group in guest_queue.groups():
		var item := "%d) %d %s, %s, %ds" % [
			guest_queue.position_of(group),
			group.size,
			"pessoa" if group.size == 1 else "pessoas",
			group.profile.to_lower(),
			ceili(maxf(group.patience, 0.0)),
		]
		if _find_table_for(group) == null:
			item += " (sem mesa)"
		items.append(("» %s «" % item) if group == selected else item)
	return "Fila %d/%d:\n%s" % [guest_queue.size(), MAX_QUEUE_SIZE, "\n".join(items)]


func _menu_text() -> String:
	var items := PackedStringArray()
	for dish in menu.dishes:
		items.append("%s %ds $%d" % [dish.name, roundi(dish.prep_time), dish.price])
	return "Cardápio (por pessoa):\n" + "\n".join(items)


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
			var slot := guest_queue.position_of(selected_group)
			var target_table := _find_table_for(selected_group)
			if target_table != null:
				best_action = {"kind": "seat", "grupo": selected_group, "message": "E — acomodar o grupo %d (%d) na mesa %d  |  Q troca de grupo" % [slot, selected_group.size, target_table.number()]}
			else:
				best_action = {"kind": "blocked", "message": "O grupo %d (%d) não cabe em nenhuma mesa livre  |  Q troca de grupo" % [slot, selected_group.size]}

	if _hands_with_dishes() > 0:
		var sink_distance := _distance_to(SINK_SPOT)
		if sink_distance < best_distance:
			best_distance = sink_distance
			best_action = {"kind": "sink", "message": "E — deixar a louça na pia"}

	if _free_hand() >= 0:
		var ready_table := _find_ready_table()
		if ready_table != null:
			var counter_distance := _distance_to(Vector3(ROOM_SIZE * 0.5, 0.0, 12.6))
			if counter_distance < best_distance:
				best_distance = counter_distance
				best_action = {"kind": "pickup", "mesa": ready_table, "message": "E — retirar %s da mesa %d" % [ready_table.order.dish.name, ready_table.number()]}

	for table in tables:
		var message := ""
		match table.state:
			Table.State.WAITING_TO_ORDER:
				message = "E — anotar pedido da mesa %d" % table.number()
			Table.State.WAITING_FOR_FOOD:
				if _hand_holding(table.order) >= 0:
					message = "E — servir %s à mesa %d" % [table.order.dish.name, table.number()]
			Table.State.DIRTY:
				message = "E — recolher a louça da mesa %d" % table.number()
		if message.is_empty():
			continue
		var table_distance := _distance_to(table.position_3d())
		if table_distance < best_distance:
			best_distance = table_distance
			if table.state == Table.State.DIRTY and _free_hand() < 0:
				best_action = {"kind": "blocked", "message": "Mãos cheias — entregue um pedido ou deixe a louça na pia para limpar a mesa %d" % table.number()}
			else:
				best_action = {"kind": "table", "mesa": table, "message": message}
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
	var action := _get_available_action()
	if action.is_empty():
		return
	match String(action["kind"]):
		"seat":
			_seat_group(action["grupo"])
		"pickup":
			_pick_up_order(action["mesa"])
		"sink":
			_drop_dishes_in_sink()
		"table":
			_interact_with_table(action["mesa"])


func _seat_group(group: GuestGroup) -> void:
	if group == null or guest_queue.position_of(group) == 0:
		return
	var table := _find_table_for(group)
	if table == null:
		return
	guest_queue.admit(group)
	group.sit_at(self, table.position_3d())
	table.seat(group)


func _pick_up_order(table: Table) -> void:
	var hand := _free_hand()
	if table == null or hand < 0:
		return
	if not table.has_ready_order():
		return
	hands[hand]["order"] = table.order
	_play_waiter_action("pick_up")
	_move_counter_food_to_hand(hand, table.order)
	table.pick_up_order()
	_refresh_counter_food()


func _interact_with_table(table: Table) -> void:
	match table.state:
		Table.State.WAITING_TO_ORDER:
			table.take_order(menu.choose_for(table.group.profile))
		Table.State.WAITING_FOR_FOOD:
			var hand := _hand_holding(table.order)
			if hand < 0:
				return
			var dish := table.order.dish
			var bill := table.order.total_price()
			var meal := _create_table_meal(table.position)
			_play_waiter_action("interact")
			_deliver_held_food(hand, meal, table.position, dish)
			var tip := table.serve(meal)
			cash += bill + tip
			tips += tip
			last_tip = tip
			served_groups += 1
		Table.State.DIRTY:
			var hand := _free_hand()
			if hand < 0:
				return
			# The dirty plate leaves the table in the waiter's free hand.
			var dishes := table.meal_visual
			table.meal_visual = null
			table.clear()
			cleaned_tables += 1
			hands[hand]["dishes"] = true
			_play_waiter_action("pick_up")
			if dishes != null and is_instance_valid(dishes):
				# The plate sits at table height inside the meal; bring it down to the hand.
				for part in dishes.get_children():
					if part is Node3D:
						part.position.y -= 1.01
				_put_in_hand(hand, dishes, DISHES_IN_HAND_SCALE)


func _on_table_group_gave_up(table: Table) -> void:
	lost_groups += 1
	# Quem desiste esperando a comida deixa o pedido para trás.
	var hand := _hand_holding(table.order)
	if hand >= 0:
		_empty_hand(hand)
	_refresh_counter_food()


func _on_table_order_ready(_table: Table) -> void:
	_refresh_counter_food()


func _create_table_meal(spot: Vector2) -> Node3D:
	var meal := Node3D.new()
	meal.name = "ServedMeal"
	meal.position = Vector3(spot.x, 0.0, spot.y)
	add_child(meal)
	_add_model(meal, "plate", Vector3(0.0, 1.01, 0.0), Vector3.ONE * 0.48 * PLATE_DISPLAY_SCALE)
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


func _drop_dishes_in_sink() -> void:
	for hand in range(hands.size()):
		if hands[hand]["dishes"]:
			_empty_hand(hand)
	_play_waiter_action("interact")


func _deliver_held_food(hand: int, meal: Node3D, spot: Vector2, dish: Dish) -> void:
	var food_scale := Vector3.ONE * dish.model_scale * FOOD_DISPLAY_SCALE
	var delivered_food: Node3D = hands[hand]["food"]
	hands[hand]["food"] = null
	hands[hand]["order"] = null
	if delivered_food == null or not is_instance_valid(delivered_food):
		_add_model(meal, dish.model, Vector3(0.0, 1.10, 0.0), food_scale)
		return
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
	var attachment: BoneAttachment3D = hands[hand]["attachment"]
	var target_parent: Node3D = attachment if attachment != null else player
	item.reparent(target_parent, true)
	# Without a hand bone, the item floats in front of the waiter, right or left.
	var side := -0.25 if hand == 0 else 0.25
	var hand_position := Vector3(0.0, 0.1, 0.0) if attachment != null else Vector3(side, 1.0, 0.28)
	# The hand bone sits inside the scaled waiter, so undo that scale.
	var hand_scale := item_scale
	if attachment != null:
		hand_scale /= WAITER_SCALE
	var tween := create_tween().set_parallel(true)
	tween.tween_property(item, "position", hand_position, 0.35)
	tween.tween_property(item, "rotation", Vector3.ZERO, 0.35)
	tween.tween_property(item, "scale", Vector3.ONE * hand_scale, 0.35)


func _spawn_waiting_group() -> void:
	if guest_queue.is_full():
		lost_groups += 1
		return
	var profile := GuestGroup.PROFILE_HURRIED if randf() < 0.5 else GuestGroup.PROFILE_RELAXED
	var party_size := _random_party_size()
	var group := GuestGroup.new(next_group_id, profile, party_size, customer_character_paths, customer_animations)
	group.enter_queue(self)
	next_group_id += 1
	guest_queue.join(group)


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
	for hand in range(hands.size()):
		_empty_hand(hand)
	for food in counter_foods:
		if is_instance_valid(food):
			food.queue_free()
	counter_foods.clear()
	guest_queue.clear()
	for table in tables:
		table.reset()
	shift_time_left = SHIFT_DURATION
	spawn_timer = 2.0
	cash = 0
	tips = 0
	last_tip = -1
	served_groups = 0
	lost_groups = 0
	cleaned_tables = 0
	shift_finished = false
	closing = false
	closing_time = 0.0
	sent_home_groups = 0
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
