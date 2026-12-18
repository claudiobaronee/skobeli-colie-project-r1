class_name FollowCamera
extends Node3D
## Câmera em terceira pessoa, atrás e um pouco acima do garçom. Quem gira a
## câmera é o jogador (mouse ou setas ← →); o garçom anda em relação a ela e
## vira sozinho para onde está andando. A câmera fica sempre centrada nele e
## chega mais perto quando uma parede ficaria entre os dois (SpringArm3D, só
## contra a camada das paredes).
##
## Clique na janela para prender o mouse; Esc solta.

## Altura do ponto que a câmera segue, mais ou menos no peito do garçom.
const PIVOT_HEIGHT := 1.1
## Distância da câmera até o garçom quando nada atrapalha.
const DISTANCE := 5.4
## Quanto a câmera olha para baixo, em graus (o mouse mexe entre os limites).
const PITCH_DEGREES := -30.0
const PITCH_MIN_DEGREES := -60.0
const PITCH_MAX_DEGREES := -10.0
const FOV := 60.0
## Quão rápido a câmera alcança a posição do garçom (alto = colada nele).
const FOLLOW_SPEED := 16.0
## Radianos de giro por pixel de mouse.
const MOUSE_SENSITIVITY := 0.0035
## Giro com as setas, em radianos por segundo, com aceleração suave.
const KEY_TURN_SPEED := 2.4
const KEY_TURN_EASE := 10.0
## Quão rápido a câmera se aproxima quando uma parede entra no caminho, e
## quão rápido volta para a distância normal quando a parede sai.
const ARM_IN_SPEED := 14.0
const ARM_OUT_SPEED := 3.0
## Quanto a câmera pode ficar além do ponto livre enquanto se aproxima.
const ARM_SLACK := 0.3

var target: Node3D
var _arm: SpringArm3D
var _camera: Camera3D
var _arm_length := DISTANCE
var _key_turn_velocity := 0.0


func _init(p_target: Node3D) -> void:
	target = p_target


func _ready() -> void:
	# A câmera faz a própria suavização a cada quadro; a interpolação da
	# física não deve mexer nela.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_add_key_action("camera_left", KEY_LEFT)
	_add_key_action("camera_right", KEY_RIGHT)

	# O braço só mede até onde a câmera pode ir sem entrar na parede; quem
	# posiciona a câmera é este script, para a aproximação ser suave.
	_arm = SpringArm3D.new()
	_arm.name = "Arm"
	_arm.spring_length = DISTANCE
	_arm.collision_mask = DungeonTavern.WALL_LAYER
	_arm.margin = 0.25
	var probe := SphereShape3D.new()
	probe.radius = 0.25
	_arm.shape = probe
	_arm.rotation_degrees.x = PITCH_DEGREES
	add_child(_arm)

	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.fov = FOV
	_camera.near = 0.1
	add_child(_camera)
	_camera.current = true
	snap()


## Vai direto para trás do garçom, sem suavizar (início do turno).
func snap() -> void:
	if target == null:
		return
	global_position = _target_position()
	rotation.y = target.rotation.y + PI
	_arm.rotation_degrees.x = PITCH_DEGREES
	_arm_length = DISTANCE
	_key_turn_velocity = 0.0
	_place_camera()


## Para onde é "frente" na tela, no chão (o garçom anda em relação a isto).
func ground_forward() -> Vector3:
	return Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))


func ground_right() -> Vector3:
	return Vector3(cos(rotation.y), 0.0, -sin(rotation.y))


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= motion.relative.x * MOUSE_SENSITIVITY
		var pitch := _arm.rotation.x - motion.relative.y * MOUSE_SENSITIVITY
		_arm.rotation.x = clampf(pitch, deg_to_rad(PITCH_MIN_DEGREES), deg_to_rad(PITCH_MAX_DEGREES))
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	var key := event as InputEventKey
	if key != null and key.pressed and key.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var key_turn := Input.get_axis("camera_right", "camera_left")
	_key_turn_velocity = lerpf(_key_turn_velocity, key_turn * KEY_TURN_SPEED, 1.0 - exp(-KEY_TURN_EASE * delta))
	rotation.y = wrapf(rotation.y + _key_turn_velocity * delta, -PI, PI)

	global_position = global_position.lerp(_target_position(), 1.0 - exp(-FOLLOW_SPEED * delta))

	var free_length := _arm.get_hit_length()
	var speed := ARM_IN_SPEED if free_length < _arm_length else ARM_OUT_SPEED
	_arm_length = lerpf(_arm_length, free_length, 1.0 - exp(-speed * delta))
	_arm_length = minf(_arm_length, free_length + ARM_SLACK)
	_place_camera()


func _place_camera() -> void:
	_camera.transform = _arm.transform * Transform3D(Basis(), Vector3(0.0, 0.0, _arm_length))


func _target_position() -> Vector3:
	var origin := target.global_position
	if target.is_inside_tree() and target.is_physics_interpolated_and_enabled():
		origin = target.get_global_transform_interpolated().origin
	return origin + Vector3(0.0, PIVOT_HEIGHT, 0.0)


func _add_key_action(action_name: String, key: Key) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action_name, event)
