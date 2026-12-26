class_name FollowCamera
extends Node3D
## Câmera em primeira pessoa, nos olhos do garçom (ou do explorador). Quem gira
## a câmera é o jogador (mouse ou setas ← →); o boneco olha sempre para onde a
## câmera aponta e anda em relação a ela (A/D andam de lado). O corpo dele some
## da vista, mas a sombra fica (_hide_body).
##
## Clique na janela para prender o mouse; o menu do Esc solta.
##
## O que o boneco segura fica preso à câmera, no canto de baixo da tela
## (hand_anchor), como nos jogos de tiro, com um leve balanço ao andar. Fica
## perto da câmera e pequeno, então não entra na parede.

const FOV := 60.0
## Altura dos olhos, quanto a câmera fica à frente do rosto e os limites para
## olhar para baixo e para cima.
const EYE_HEIGHT := 1.28
const EYE_FORWARD := 0.18
const PITCH_DEGREES := -12.0
const PITCH_MIN_DEGREES := -80.0
const PITCH_MAX_DEGREES := 70.0
## Camada em que fica o corpo do boneco, escondida da câmera.
const BODY_LAYER := 1 << 19
## Radianos de giro por pixel de mouse.
const MOUSE_SENSITIVITY := 0.0035
## Giro com as setas, em radianos por segundo, com aceleração suave.
const KEY_TURN_SPEED := 2.4
const KEY_TURN_EASE := 10.0
## Onde ficam as mãos em relação à câmera (0 = direita, 1 = esquerda, como os
## ossos handslot.r e handslot.l). O garçom fica a pelo menos 0,4 m da parede
## e os olhos 0,18 m à frente, então a 0,34 m as mãos nunca chegam na parede.
const HAND_OFFSETS: Array[Vector3] = [Vector3(0.19, -0.17, -0.36), Vector3(-0.19, -0.17, -0.36)]
## Balanço das mãos ao andar: passos por segundo na velocidade de caminhada
## e o tamanho do balanço em metros.
const BOB_SPEED := 9.0
const BOB_SIZE := 0.012

var target: Node3D
var _camera: Camera3D
## Até onde ela vê, em metros (o padrão do Godot; a masmorra encurta).
var view_distance := 4000.0
## Inclinação para cima e para baixo, em radianos.
var _pitch := deg_to_rad(PITCH_DEGREES)
var _key_turn_velocity := 0.0
## Multiplica MOUSE_SENSITIVITY (vem do menu).
var mouse_sensitivity := 1.0
var invert_y := false
var _hand_anchors: Array[Node3D] = []
var _bob_time := 0.0
var _bob_amount := 0.0
## Tremor da câmera (0 a 1), que cai sozinho; o quadrado dele dá o tamanho.
var _trauma := 0.0
var _shake_time := 0.0
## Quando o tremor foi atualizado: ele cai no tempo do relógio, para não ficar
## preso numa parada de impacto (GameFeel.hit_stop).
var _shake_clock := 0
## Quanto do tremor o jogador quer (0 a 1, do menu).
var shake_scale := 1.0
## Quanto a vista ainda está abaixada (o pouso do dash).
var _dip := 0.0
const DIP_EASE := 11.0


func _init(p_target: Node3D) -> void:
	target = p_target


func _ready() -> void:
	# A câmera vai presa aos olhos a cada quadro; a interpolação da física não
	# deve mexer nela.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_add_key_action("camera_left", KEY_LEFT)
	_add_key_action("camera_right", KEY_RIGHT)

	_camera = Camera3D.new()
	_camera.far = view_distance
	_camera.name = "Camera"
	_camera.fov = FOV
	_camera.near = 0.1
	_camera.cull_mask = 0xFFFFF & ~BODY_LAYER
	add_child(_camera)
	_camera.current = true
	for index in range(HAND_OFFSETS.size()):
		var anchor := Node3D.new()
		anchor.name = "Hand%d" % index
		anchor.position = HAND_OFFSETS[index]
		_camera.add_child(anchor)
		_hand_anchors.append(anchor)
	_hide_body()
	visibility_changed.connect(_show_body_from_outside)
	_shake_clock = Time.get_ticks_usec()
	snap()


## Onde pôr o que a mão `index` segura.
func hand_anchor(index: int) -> Node3D:
	return _hand_anchors[index] if index < _hand_anchors.size() else null


## Esconde o corpo do boneco dos olhos dele. As malhas ficam só com a sombra: a
## do sol pula o que a câmera não desenha, então pôr o corpo inteiro numa
## camada escondida apagava a sombra junto. O que não faz sombra (chamas, luzes,
## letreiros) vai para BODY_LAYER. O que ele segura depois (pratos, louça)
## entra normal e continua aparecendo.
func _hide_body() -> void:
	if target == null:
		return
	for node in target.find_children("*", "VisualInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		if mesh != null and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		elif mesh == null or mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			(node as VisualInstance3D).layers = BODY_LAYER


## Com a vista de cima (BuildMode) esta câmera se esconde e o corpo aparece.
func _show_body_from_outside() -> void:
	if not is_instance_valid(target):
		return
	var from := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var to := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	if not is_visible_in_tree():
		from = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		to = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for node in target.find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		if mesh.cast_shadow == from:
			mesh.cast_shadow = to


func set_fov(degrees: float) -> void:
	if _camera != null:
		_camera.fov = degrees


## Para onde o boneco olha (rotation.y dele).
func facing_yaw() -> float:
	return rotation.y + PI


## Vai direto para os olhos do boneco, olhando para onde ele olha (início do
## turno).
func snap() -> void:
	if target == null:
		return
	global_position = _target_position()
	rotation.y = target.rotation.y + PI
	_pitch = deg_to_rad(PITCH_DEGREES)
	_key_turn_velocity = 0.0
	_place_camera()


## Para onde é "frente" na tela, no chão (o boneco anda em relação a isto).
func ground_forward() -> Vector3:
	return Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))


func ground_right() -> Vector3:
	return Vector3(cos(rotation.y), 0.0, -sin(rotation.y))


## Para onde a câmera olha, com a inclinação (para mirar a picareta).
func look_direction() -> Vector3:
	return (Basis(Vector3.UP, rotation.y) * Basis(Vector3.RIGHT, _pitch) * Vector3.FORWARD).normalized()


## Onde ficam os olhos, no mundo.
func eye_position() -> Vector3:
	if target == null or not is_instance_valid(target):
		return global_position
	return _target_position() + Basis(Vector3.UP, rotation.y) * Vector3(0.0, 0.0, -EYE_FORWARD)


## Um tranco na vista (um golpe que acertou, um dano): soma ao tremor.
func kick(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Como kick, mas sem somar: vários acertos juntos tremem como o mais forte.
func kick_to(amount: float) -> void:
	_trauma = clampf(maxf(_trauma, amount), 0.0, 1.0)


## A vista desce `depth` metros e volta. Só o desenho: a mira não muda.
func dip(depth: float) -> void:
	_dip = maxf(_dip, depth)


func _unhandled_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sensitivity := MOUSE_SENSITIVITY * mouse_sensitivity
		rotation.y -= motion.relative.x * sensitivity
		var vertical := -motion.relative.y if invert_y else motion.relative.y
		_pitch = clampf(_pitch - vertical * sensitivity, deg_to_rad(PITCH_MIN_DEGREES), deg_to_rad(PITCH_MAX_DEGREES))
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
	# Nos olhos: sem atraso, senão a vista balança atrás do corpo.
	global_position = _target_position()
	var now := Time.get_ticks_usec()
	var passed := float(now - _shake_clock) / 1_000_000.0
	_shake_clock = now
	_trauma = maxf(_trauma - GameFeel.config.shake_decay * passed, 0.0)
	_shake_time += passed
	_dip *= exp(-DIP_EASE * delta)
	_place_camera()
	_bob_hands(delta)


func _place_camera() -> void:
	var shake := _trauma * _trauma * GameFeel.config.shake_strength * shake_scale
	var wobble := Vector3(sin(_shake_time * 61.0), sin(_shake_time * 47.0 + 1.3), sin(_shake_time * 53.0 + 2.1)) * shake * deg_to_rad(GameFeel.config.shake_angle)
	_camera.transform = Transform3D(Basis.from_euler(Vector3(_pitch + wobble.x, wobble.y, wobble.z)), Vector3(0.0, -_dip, -EYE_FORWARD))


## As mãos sobem e descem a cada passo e balançam de leve para os lados,
## mais forte quanto mais rápido o boneco anda.
func _bob_hands(delta: float) -> void:
	var speed := 0.0
	var body := target as CharacterBody3D
	if body != null:
		speed = Vector2(body.velocity.x, body.velocity.z).length()
	_bob_amount = lerpf(_bob_amount, clampf(speed / 3.0, 0.0, 1.5), 1.0 - exp(-8.0 * delta))
	_bob_time += delta * BOB_SPEED * maxf(_bob_amount, 0.2)
	for index in range(_hand_anchors.size()):
		var side := 1.0 if index == 0 else -1.0
		var sway := Vector3(
			sin(_bob_time * 0.5) * BOB_SIZE * 0.8 * side,
			-absf(sin(_bob_time)) * BOB_SIZE,
			0.0
		)
		_hand_anchors[index].position = HAND_OFFSETS[index] + sway * _bob_amount


func _target_position() -> Vector3:
	var origin := target.global_position
	if target.is_inside_tree() and target.is_physics_interpolated_and_enabled():
		origin = target.get_global_transform_interpolated().origin
	return origin + Vector3(0.0, EYE_HEIGHT, 0.0)


func _add_key_action(action_name: String, key: Key) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action_name, event)
