extends Node3D

const ASSET_DIR := "res://assets/kaykit_restaurant/"
const DUNGEON_DIR := DungeonTavern.DIR
const CUSTOMER_CHARACTER_DIR := "res://assets/kaykit_customers/characters/"
const CUSTOMER_ANIMATION_DIR := "res://assets/kaykit_customers/animations/"
const SKELETON_CHARACTER_DIR := "res://assets/kaykit_skeletons/"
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
## an order to deliver or the dirty dishes from a table, which go to the sink.
## {"attachment": BoneAttachment3D or null, "pedido": Pedido or null,
##  "louca": bool, "food": Node3D or null (what the hand shows)}.
var hands: Array[Dictionary] = []
## Pratos prontos esperando no balcão, lado a lado, do mais antigo ao mais
## novo. Cada um guarda o seu Order no meta "order".
var counter_foods: Array[Node3D] = []
var hud: Hud
var tables: Array[Table] = []
## The entrance is on the side wall near the front; the queue waits outside it,
## in the dungeon hall.
const ENTRANCE_Z := 3.0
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
## Os pratos prontos ficam enfileirados no balcão de retirada, centralizados nele.
const COUNTER_FOOD_CENTER := Vector3(ROOM_SIZE * 0.5, COUNTER_TOP + 0.05, 14.15)
const COUNTER_FOOD_SPACING := 0.85
## Where the waiter starts each shift, between the two rows of tables.
const WAITER_START := Vector3(ROOM_SIZE * 0.5, 0.0, 6.0)
## Roughly how tall the waiter is, for the action icon over his head.
const WAITER_HEIGHT := 1.4
## How close to the walls the waiter can walk (the door has no wall to stop him).
const WALL_CLEARANCE := 0.4
## How quickly the waiter turns to face where he walks (higher is snappier).
const WAITER_TURN_SPEED := 10.0
## How quickly the waiter reaches walking speed and stops again.
const WALK_EASE := 12.0
## Holding Shift runs this many times faster than walking.
const RUN_MULTIPLIER := 1.8
## Space: a short burst forward, then a pause before the next one.
const DASH_SPEED := 13.0
const DASH_TIME := 0.2
const DASH_COOLDOWN := 0.7
## Seconds of washing for each hand that brings dirty dishes to the sink.
const WASH_TIME_PER_LOAD := 2.0
## Space a bubble keeps from the screen edges when its table is off screen.
const BUBBLE_EDGE_MARGIN := 70.0
## Height of the bottom panel with the hands, which bubbles stay above.
const BOTTOM_PANEL_HEIGHT := 140.0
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
	SKELETON_CHARACTER_DIR + "Skeleton_Minion.glb",
	SKELETON_CHARACTER_DIR + "Skeleton_Warrior.glb",
	SKELETON_CHARACTER_DIR + "Skeleton_Mage.glb",
	SKELETON_CHARACTER_DIR + "Skeleton_Rogue.glb",
]
var shift_time_left := SHIFT_DURATION
var spawn_timer := 2.0
var cash := 0
var tips := 0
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
var follow_camera: FollowCamera
var settings := GameSettings.new()
var pause_menu: PauseMenu
var dash_time_left := 0.0
var dash_cooldown := 0.0
var dash_direction := Vector3.ZERO
## While above zero the waiter is washing dishes at the sink and can't move.
var washing_time_left := 0.0
var washing_total := 0.0
var sink_splash: CPUParticles3D
var _sink_water: ShaderMaterial
var _sink_foam: Node3D
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	_setup_input()
	# Only the waiter is drawn between physics steps (see _build_player); the
	# rest of the scene moves in _process and must not be interpolated.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(DungeonTavern.new(ROOM_SIZE, ENTRANCE_Z))
	_load_customer_animations()
	_build_tables()
	_build_service_counter()
	_build_player()
	_build_camera()
	_build_hud()
	_build_pause_menu()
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
	elif key_event.is_action_pressed("dash"):
		_start_dash()
	elif key_event.is_action_pressed("toggle_camera") and pause_menu != null:
		pause_menu.toggle_camera_mode()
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

	# Third-person controls: W A S D walk relative to the camera (the mouse or
	# the arrow keys turn the camera), and the waiter turns smoothly to face
	# where he is walking.
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var direction := Vector3.ZERO
	if follow_camera != null:
		direction = follow_camera.ground_right() * input.x + follow_camera.ground_forward() * input.y
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	if washing_time_left > 0.0:
		# Washing: the waiter stays at the sink until the dishes are clean.
		direction = Vector3.ZERO
		_update_washing(delta)
	var moving := direction.length_squared() > 0.001
	if follow_camera != null and follow_camera.first_person and washing_time_left <= 0.0 and dash_time_left <= 0.0:
		# First person: the waiter looks where the camera looks, and A/D strafe.
		player.rotation.y = follow_camera.facing_yaw()
	elif moving:
		var facing := atan2(direction.x, direction.z)
		player.rotation.y = lerp_angle(player.rotation.y, facing, 1.0 - exp(-WAITER_TURN_SPEED * delta))
	var running := moving and Input.is_action_pressed("run")
	var speed := walk_speed * (RUN_MULTIPLIER if running else 1.0)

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
	if washing_time_left > 0.0:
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
	player.move_and_slide()
	_keep_player_in_room()


## The walls stop the waiter, but the door has no wall: this keeps him inside
## the tavern (the queue comes to him at the door).
func _keep_player_in_room() -> void:
	var spot := player.global_position
	spot.x = clampf(spot.x, WALL_CLEARANCE, ROOM_SIZE - WALL_CLEARANCE)
	spot.z = clampf(spot.z, WALL_CLEARANCE, ROOM_SIZE - WALL_CLEARANCE)
	player.global_position = spot


func _setup_input() -> void:
	_add_key_action("move_forward", KEY_W)
	_add_key_action("move_back", KEY_S)
	_add_key_action("move_left", KEY_A)
	_add_key_action("move_right", KEY_D)
	_add_key_action("interact", KEY_E)
	_add_key_action("run", KEY_SHIFT)
	_add_key_action("dash", KEY_SPACE)
	_add_key_action("restart_shift", KEY_R)
	_add_key_action("toggle_camera", KEY_V)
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
		var capacity := TABLE_CAPACITIES[index]
		# Mesa quadrada de madeira com toalha (quatro lugares) ou mesinha
		# simples (dois lugares), do KayKit Dungeon Remastered.
		var table_model: StaticBody3D
		if capacity >= 4:
			table_model = _make_dungeon_static("table_medium_tablecloth", Vector3(spot.x, 0.0, spot.y), 0.0, Vector3(0.65, Table.TOP, 0.65))
		else:
			table_model = _make_dungeon_static("table_small", Vector3(spot.x, 0.0, spot.y), 0.0, Vector3(1.0, Table.TOP, 1.0))
		DungeonTavern.add_table_candle(self, Vector3(spot.x, Table.TOP, spot.y), capacity >= 4)
		table_model.name = "DiningTable_%02d" % (index + 1)
		var table := Table.new(index, spot, capacity)
		table.group_gave_up.connect(_on_table_group_gave_up)
		table.order_ready.connect(_on_table_order_ready)
		tables.append(table)

		_add_chair(Vector3(spot.x, 0.0, spot.y - 1.05), 0.0, index)
		_add_chair(Vector3(spot.x, 0.0, spot.y + 1.05), PI, index + 1)
		if capacity >= 4:
			_add_chair(Vector3(spot.x - 1.05, 0.0, spot.y), PI * 0.5, index + 1)
			_add_chair(Vector3(spot.x + 1.05, 0.0, spot.y), -PI * 0.5, index)


func _add_chair(position: Vector3, yaw: float, _variation: int) -> void:
	# The KayKit Dungeon chair faces -X (backrest on +X); turned a quarter so
	# it faces +Z like the seats in GuestGroup.SEATS.
	_make_dungeon_static("chair", position, yaw, Vector3.ONE * CHAIR_SCALE, PI * 0.5)


## The pickup counter is two long tavern tables end to end in front of the
## kitchen wall; a keg stands where the fridge was and a water barrel is the sink.
func _build_service_counter() -> void:
	for x in [ROOM_SIZE * 0.5 - 2.0, ROOM_SIZE * 0.5 + 2.0]:
		_make_dungeon_static("table_long", Vector3(x, 0.0, 14.4), PI * 0.5, Vector3(0.72, COUNTER_TOP, 1.0))
	DungeonTavern.add_table_candle(self, Vector3(ROOM_SIZE * 0.5 - 3.6, COUNTER_TOP, 14.6), false)
	_make_dungeon_static("keg_decorated", Vector3(2.1, 0.0, 14.6), PI, Vector3.ONE * 0.6)
	_build_wash_tub(SINK_SPOT + Vector3(0.0, 0.0, 1.9))
	_make_dungeon_static("plate_stack", SINK_SPOT + Vector3(-1.1, 0.0, 1.9), 0.0, Vector3.ONE * 0.5)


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
	follow_camera = FollowCamera.new(player)
	follow_camera.name = "FollowCamera"
	add_child(follow_camera)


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


func _apply_camera_settings() -> void:
	if follow_camera == null:
		return
	follow_camera.mouse_sensitivity = settings.mouse_sensitivity
	follow_camera.invert_y = settings.invert_y
	follow_camera.set_fov(settings.fov)
	if follow_camera.first_person != settings.first_person:
		follow_camera.set_first_person(settings.first_person)
		follow_camera.snap()


func _update_hud() -> void:
	if hud == null:
		return
	if shift_finished:
		hud.show_summary({
			"cash": cash,
			"tips": tips,
			"served": served_groups,
			"lost": lost_groups,
			"sent_home": sent_home_groups,
			"cleaned": cleaned_tables,
			"closing_time": closing_time,
		})
		return
	hud.update_stats(shift_time_left, shift_time_left / SHIFT_DURATION, closing, closing_time, cash, tips, served_groups, lost_groups)
	hud.update_hands(_hand_icons())
	var camera := get_viewport().get_camera_3d()
	if camera == null or player == null:
		return
	var action := _get_available_action()
	_update_table_bubbles(camera, action.get("mesa"))
	_update_queue_bubbles(camera)
	var head := camera.unproject_position(player.global_position + Vector3(0.0, WAITER_HEIGHT + 0.3, 0.0))
	if follow_camera != null and follow_camera.first_person:
		# In first person the waiter's head is the camera: the action shows
		# a little below the middle of the screen.
		head = get_viewport().get_visible_rect().size * Vector2(0.5, 0.62)
	if washing_time_left > 0.0:
		# While washing: the sink icon over his head with how much is left.
		hud.show_action(head, null)
		var washing := hud.bubble("washing")
		washing.show_state(UiIcons.SINK, null, 1.0 - washing_time_left / maxf(washing_total, 0.01))
		washing.visible = true
		washing.place_at(head)
	else:
		hud.hide_bubble("washing")
		hud.show_action(head, action.get("icon"), action.get("kind") == "blocked")


## O ícone do que cada mão carrega (o prato ou a louça suja), ou null se ela está livre.
func _hand_icons() -> Array:
	var icons := []
	for hand in hands:
		var order: Order = hand["order"]
		if order != null:
			icons.append(order.dish.icon)
		elif hand["dishes"]:
			icons.append(UiIcons.DIRTY)
		else:
			icons.append(null)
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
			Table.State.WAITING_TO_ORDER:
				icon = UiIcons.NOTEPAD
			Table.State.WAITING_FOR_FOOD:
				icon = table.order.dish.icon
				match table.order.state:
					Order.State.PREPARING:
						progress = 1.0 - table.order.prep_time_left / table.order.dish.prep_time
					Order.State.READY:
						badge = UiIcons.CHECK
					Order.State.IN_HAND:
						badge = UiIcons.HAND
			Table.State.DIRTY:
				icon = UiIcons.DIRTY
		if icon == null:
			hud.hide_bubble(key)
			continue
		if table.group != null and table.state in [Table.State.WAITING_TO_ORDER, Table.State.WAITING_FOR_FOOD]:
			patience = table.group.patience_fraction()
		var bubble := hud.bubble(key)
		bubble.highlighted = target == table
		bubble.show_state(icon, badge, progress, patience)
		bubble.visible = true
		bubble.place_at(_bubble_point(camera, table.position_3d() + Vector3(0.0, TABLE_BUBBLE_HEIGHT, 0.0), bubble.size))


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
		var badge: Texture2D = UiIcons.LOST if _find_table_for(group) == null else null
		var bubble := hud.bubble(key)
		bubble.show_group(group.size, guest_queue.position_of(group), group.patience_fraction(), group == selected, badge)
		bubble.visible = true
		bubble.place_at(_bubble_point(camera, point, bubble.size))
	hud.prune_bubbles("group_", keep)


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
			var target_table := _find_table_for(selected_group)
			if target_table != null:
				best_action = {"kind": "seat", "grupo": selected_group, "icon": UiIcons.PERSON}
			else:
				# O grupo escolhido não cabe em nenhuma mesa livre: Q troca de grupo.
				best_action = {"kind": "blocked", "icon": UiIcons.PERSON}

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
	if washing_time_left > 0.0:
		return
	var action := _get_available_action()
	if action.is_empty():
		return
	match String(action["kind"]):
		"seat":
			_seat_group(action["grupo"])
		"pickup":
			_pick_up_order(action["mesa"])
		"sink":
			_start_washing()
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
			served_groups += 1
			var camera := get_viewport().get_camera_3d()
			if hud != null and camera != null:
				hud.pop_money(camera.unproject_position(table.position_3d() + Vector3(0.0, TABLE_BUBBLE_HEIGHT, 0.0)), bill, tip)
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
						part.position.y -= Table.TOP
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


## Space: a quick burst toward where the waiter is walking, or where he
## faces when standing still. Not while washing or in the middle of serving.
func _start_dash() -> void:
	if shift_finished or player == null or dash_cooldown > 0.0 or washing_time_left > 0.0 or waiter_action_lock > 0.0:
		return
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var direction := Vector3.ZERO
	if follow_camera != null:
		direction = follow_camera.ground_right() * input.x + follow_camera.ground_forward() * input.y
	if direction.length_squared() < 0.01:
		direction = Vector3(sin(player.rotation.y), 0.0, cos(player.rotation.y))
	dash_direction = direction.normalized()
	player.rotation.y = atan2(dash_direction.x, dash_direction.z)
	dash_time_left = DASH_TIME
	dash_cooldown = DASH_TIME + DASH_COOLDOWN
	_play_waiter_action("dash")
	waiter_action_lock = minf(waiter_action_lock, DASH_TIME + 0.15)


## The dirty dishes go into the tub and the waiter washes them for a while,
## longer when both hands bring dishes.
func _start_washing() -> void:
	var loads := _hands_with_dishes()
	if loads <= 0:
		return
	washing_total = WASH_TIME_PER_LOAD * float(loads)
	washing_time_left = washing_total
	dash_time_left = 0.0
	player.velocity = Vector3.ZERO
	# Face the tub while washing.
	var tub := SINK_SPOT + Vector3(0.0, 0.0, 1.9) - player.global_position
	player.rotation.y = atan2(tub.x, tub.z)
	if sink_splash != null:
		sink_splash.emitting = true
	if _sink_foam != null:
		_sink_foam.visible = true
	if _sink_water != null:
		_sink_water.set_shader_parameter("agitation", 1.0)


func _update_washing(delta: float) -> void:
	washing_time_left = maxf(washing_time_left - delta, 0.0)
	# Interact is a short gesture: repeat it so he keeps scrubbing.
	if waiter_animation_player != null and not waiter_animation_player.is_playing():
		waiter_animation_player.play(WAITER_ANIMATIONS["wash"])
	if washing_time_left <= 0.0:
		_drop_dishes_in_sink()


func _drop_dishes_in_sink() -> void:
	for hand in range(hands.size()):
		if hands[hand]["dishes"]:
			_empty_hand(hand)
	washing_time_left = 0.0
	if sink_splash != null:
		sink_splash.emitting = false
	if _sink_foam != null:
		_sink_foam.visible = false
	if _sink_water != null:
		_sink_water.set_shader_parameter("agitation", 0.0)


func _deliver_held_food(hand: int, meal: Node3D, spot: Vector2, dish: Dish) -> void:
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
	guest_queue.clear()
	for table in tables:
		table.reset()
	shift_time_left = SHIFT_DURATION
	spawn_timer = 2.0
	cash = 0
	tips = 0
	served_groups = 0
	lost_groups = 0
	cleaned_tables = 0
	shift_finished = false
	closing = false
	closing_time = 0.0
	sent_home_groups = 0
	waiter_action_lock = 0.0
	washing_time_left = 0.0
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
	if hud != null:
		hud.hide_summary()


## A KayKit Dungeon model with a box collider the size of what it shows.
func _make_dungeon_static(asset_name: String, position: Vector3, yaw: float, model_scale: Vector3, model_yaw := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = asset_name
	body.position = position
	body.rotation.y = yaw
	add_child(body)
	var model := DungeonTavern._load(asset_name)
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
