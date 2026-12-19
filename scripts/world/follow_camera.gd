class_name FollowCamera
extends Node3D
## Câmera em terceira pessoa, atrás e um pouco acima do garçom. Quem gira a
## câmera é o jogador (mouse ou setas ← →); o garçom anda em relação a ela e
## vira sozinho para onde está andando. A câmera fica sempre centrada nele e
## chega mais perto quando uma parede ficaria entre os dois (SpringArm3D, só
## contra a camada das paredes).
##
## Em primeira pessoa a câmera fica nos olhos do garçom, o corpo dele some da
## vista (só a câmera deixa de desenhar a camada BODY_LAYER; a sombra fica) e
## ele olha sempre para onde a câmera aponta.
##
## Clique na janela para prender o mouse; o menu do Esc solta.
##
## Em primeira pessoa o que o garçom segura fica preso à câmera, no canto de
## baixo da tela (hand_anchor), como nos jogos de tiro, com um leve balanço
## ao andar. Fica perto da câmera e pequeno, então não entra na parede.

## Trocou entre primeira e terceira pessoa.
signal view_changed(first_person: bool)

## Altura do ponto que a câmera segue, mais ou menos no peito do garçom.
const PIVOT_HEIGHT := 1.1
## Distância da câmera até o garçom quando nada atrapalha.
const DISTANCE := 5.4
## Quanto a câmera olha para baixo, em graus (o mouse mexe entre os limites).
const PITCH_DEGREES := -30.0
const PITCH_MIN_DEGREES := -60.0
const PITCH_MAX_DEGREES := -10.0
const FOV := 60.0
## Primeira pessoa: altura dos olhos, quanto a câmera fica à frente do rosto e
## os limites para olhar para baixo e para cima.
const EYE_HEIGHT := 1.28
const EYE_FORWARD := 0.18
const FP_PITCH_DEGREES := -12.0
const FP_PITCH_MIN_DEGREES := -80.0
const FP_PITCH_MAX_DEGREES := 70.0
## Camada em que fica o corpo do garçom, escondida da câmera em primeira pessoa.
const BODY_LAYER := 1 << 19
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
## Primeira pessoa: onde ficam as mãos em relação à câmera (0 = direita,
## 1 = esquerda, como os ossos handslot.r e handslot.l). O garçom fica a pelo
## menos 0,4 m da parede e os olhos 0,18 m à frente, então a 0,34 m as mãos
## nunca chegam na parede.
const FP_HAND_OFFSETS: Array[Vector3] = [Vector3(0.19, -0.17, -0.36), Vector3(-0.19, -0.17, -0.36)]
## Balanço das mãos ao andar: passos por segundo na velocidade de caminhada
## e o tamanho do balanço em metros.
const FP_BOB_SPEED := 9.0
const FP_BOB_SIZE := 0.012

var target: Node3D
var _arm: SpringArm3D
var _camera: Camera3D
var _arm_length := DISTANCE
var _key_turn_velocity := 0.0
var first_person := false
## Multiplica MOUSE_SENSITIVITY (vem do menu).
var mouse_sensitivity := 1.0
var invert_y := false
var _hand_anchors: Array[Node3D] = []
var _bob_time := 0.0
var _bob_amount := 0.0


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
	for index in range(FP_HAND_OFFSETS.size()):
		var anchor := Node3D.new()
		anchor.name = "FirstPersonHand%d" % index
		anchor.position = FP_HAND_OFFSETS[index]
		_camera.add_child(anchor)
		_hand_anchors.append(anchor)
	_put_body_on_hidden_layer()
	snap()


## Onde pôr o que a mão `index` segura em primeira pessoa.
func hand_anchor(index: int) -> Node3D:
	return _hand_anchors[index] if index < _hand_anchors.size() else null


## O corpo do garçom vai para BODY_LAYER; o que ele segura depois (pratos,
## louça) entra com a camada normal e continua aparecendo em primeira pessoa.
func _put_body_on_hidden_layer() -> void:
	if target == null:
		return
	for visual in target.find_children("*", "VisualInstance3D", true, false):
		(visual as VisualInstance3D).layers = BODY_LAYER


## Troca entre terceira e primeira pessoa e volta a inclinação padrão do modo.
func set_first_person(enabled: bool) -> void:
	first_person = enabled
	if _camera == null:
		return
	_camera.cull_mask = (0xFFFFF & ~BODY_LAYER) if first_person else 0xFFFFF
	_arm.rotation_degrees.x = FP_PITCH_DEGREES if first_person else PITCH_DEGREES
	_arm_length = DISTANCE
	_place_camera()
	view_changed.emit(first_person)


func set_fov(degrees: float) -> void:
	if _camera != null:
		_camera.fov = degrees


## Para onde o garçom olha em primeira pessoa (rotation.y dele).
func facing_yaw() -> float:
	return rotation.y + PI


## Vai direto para trás do garçom, sem suavizar (início do turno).
func snap() -> void:
	if target == null:
		return
	global_position = _target_position()
	rotation.y = target.rotation.y + PI
	_arm.rotation_degrees.x = FP_PITCH_DEGREES if first_person else PITCH_DEGREES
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
		var sensitivity := MOUSE_SENSITIVITY * mouse_sensitivity
		rotation.y -= motion.relative.x * sensitivity
		var vertical := -motion.relative.y if invert_y else motion.relative.y
		var pitch := _arm.rotation.x - vertical * sensitivity
		var low := FP_PITCH_MIN_DEGREES if first_person else PITCH_MIN_DEGREES
		var high := FP_PITCH_MAX_DEGREES if first_person else PITCH_MAX_DEGREES
		_arm.rotation.x = clampf(pitch, deg_to_rad(low), deg_to_rad(high))
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var key_turn := Input.get_axis("camera_right", "camera_left")
	_key_turn_velocity = lerpf(_key_turn_velocity, key_turn * KEY_TURN_SPEED, 1.0 - exp(-KEY_TURN_EASE * delta))
	rotation.y = wrapf(rotation.y + _key_turn_velocity * delta, -PI, PI)

	if first_person:
		# Nos olhos: sem atraso, senão a vista balança atrás do corpo.
		global_position = _target_position()
		_place_camera()
		_bob_hands(delta)
		return

	global_position = global_position.lerp(_target_position(), 1.0 - exp(-FOLLOW_SPEED * delta))

	var free_length := _arm.get_hit_length()
	var speed := ARM_IN_SPEED if free_length < _arm_length else ARM_OUT_SPEED
	_arm_length = lerpf(_arm_length, free_length, 1.0 - exp(-speed * delta))
	_arm_length = minf(_arm_length, free_length + ARM_SLACK)
	_place_camera()


func _place_camera() -> void:
	if first_person:
		_camera.transform = Transform3D(Basis(Vector3.RIGHT, _arm.rotation.x), Vector3(0.0, 0.0, -EYE_FORWARD))
		return
	_camera.transform = _arm.transform * Transform3D(Basis(), Vector3(0.0, 0.0, _arm_length))


## As mãos sobem e descem a cada passo e balançam de leve para os lados,
## mais forte quanto mais rápido o garçom anda.
func _bob_hands(delta: float) -> void:
	var speed := 0.0
	var body := target as CharacterBody3D
	if body != null:
		speed = Vector2(body.velocity.x, body.velocity.z).length()
	_bob_amount = lerpf(_bob_amount, clampf(speed / 3.0, 0.0, 1.5), 1.0 - exp(-8.0 * delta))
	_bob_time += delta * FP_BOB_SPEED * maxf(_bob_amount, 0.2)
	for index in range(_hand_anchors.size()):
		var side := 1.0 if index == 0 else -1.0
		var sway := Vector3(
			sin(_bob_time * 0.5) * FP_BOB_SIZE * 0.8 * side,
			-absf(sin(_bob_time)) * FP_BOB_SIZE,
			0.0
		)
		_hand_anchors[index].position = FP_HAND_OFFSETS[index] + sway * _bob_amount


func _target_position() -> Vector3:
	var origin := target.global_position
	if target.is_inside_tree() and target.is_physics_interpolated_and_enabled():
		origin = target.get_global_transform_interpolated().origin
	return origin + Vector3(0.0, EYE_HEIGHT if first_person else PIVOT_HEIGHT, 0.0)


func _add_key_action(action_name: String, key: Key) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action_name, event)
