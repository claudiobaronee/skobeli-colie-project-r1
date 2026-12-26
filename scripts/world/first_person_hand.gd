class_name FirstPersonHand
extends Node3D
## Uma mão do jogador em primeira pessoa, com o braço. A mão fica presa ao que
## segura (é filha dele ou da âncora da câmera) e o braço sai do pulso e aponta
## sempre para o cotovelo, parado embaixo da tela: assim ele acompanha qualquer
## golpe sem se soltar do corpo.
##
## A mão é o modelo com esqueleto de assets/godotxr_hands (a direita; a esquerda
## é o espelho dela) e cada pose são os giros dos dedos de um dos .res de lá. O
## braço é feito aqui. Ela não faz sombra: quem faz é o corpo (FollowCamera).
##
## Medidas nas unidades das ferramentas (ToolModels): o punho tem uns 11 cm.

## FIST: fechada em volta de um cabo de pé, que passa pela origem.
## PLATE: segura a borda de um prato, que fica na origem, com o polegar por cima.
## OPEN: vazia, solta, com os dedos meio dobrados.
enum Pose { FIST, PLATE, OPEN }

const MODEL := preload("res://assets/godotxr_hands/hand_r.gltf")
const FINGERS := {
	Pose.FIST: preload("res://assets/godotxr_hands/grip_1.res"),
	Pose.PLATE: preload("res://assets/godotxr_hands/pinch_flat.res"),
	Pose.OPEN: preload("res://assets/godotxr_hands/rounded.res"),
}
## A mão vazia fica no meio do caminho entre os dedos dobrados e os esticados.
const STRETCHED := preload("res://assets/godotxr_hands/default_pose.res")
const STRETCH := 0.45
## Onde o modelo fica em cada pose (mão direita): posição e giro em graus. Nele
## os dedos apontam para -z, a palma olha para -x e o polegar fica em cima.
const PLACES := {
	Pose.FIST: [Vector3(0.02, 0.0, 0.088), Vector3.ZERO],
	Pose.PLATE: [Vector3(0.087, 0.021, 0.078), Vector3(-45.0, 74.0, -90.0)],
	Pose.OPEN: [Vector3(0.035, 0.0, 0.085), Vector3.ZERO],
}
const MODEL_SCALE := 1.1
const SKIN_TEXTURE := preload("res://assets/godotxr_hands/hand_color.png")
const SKIN_RELIEF := preload("res://assets/godotxr_hands/hand_normal.png")
const SKIN := Color("f5a27a")
## Escurece um pouco a textura, que perto da câmera pega muita luz.
const SKIN_TINT := Color(0.9, 0.84, 0.8)
const SKIN_RIM := 0.08
const BRACER := Color("6b4128")
const BRACER_TRIM := Color("d9a441")
const SLEEVE := Color("e9dcc0")
## O pulso no modelo da mão.
const WRIST := Vector3(0.0, 0.0, 0.02)
## O cotovelo, em relação à âncora da mão na câmera.
## Quase na altura da mão, para o pulso não dobrar.
const ELBOW := Vector3(0.12, -0.14, 0.36)
## Quão depressa os dedos mudam de pose.
const FINGER_SPEED := 16.0
const ARM_SIDES := 28

static var _skin: StandardMaterial3D
static var _arm_mesh: ArrayMesh

## 1 é a direita, -1 a esquerda (espelhada).
var side := 1.0
var pose := -1
## O nó em relação ao qual o cotovelo fica parado (FollowCamera.hand_anchor).
var anchor: Node3D

var _hand: Node3D
var _arm: MeshInstance3D
var _skeleton: Skeleton3D
## Osso -> giro que ele tem na pose escolhida.
var _goal: Dictionary = {}
var _settled := true


func _init(p_anchor: Node3D, p_side: float, p_pose: Pose) -> void:
	name = "FirstPersonHand"
	anchor = p_anchor
	side = p_side
	var mirror := Node3D.new()
	mirror.name = "Palm"
	mirror.scale.x = side
	add_child(mirror)
	_hand = MODEL.instantiate() as Node3D
	mirror.add_child(_hand)
	_skeleton = _hand.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for node in _hand.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_override = _skin_material()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arm = MeshInstance3D.new()
	_arm.name = "Arm"
	_arm.mesh = _build_arm()
	_arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_arm)
	set_pose(p_pose)
	_move_fingers(1.0)


func set_pose(p_pose: Pose) -> void:
	if pose == p_pose:
		return
	pose = p_pose
	_goal.clear()
	var fingers := FINGERS[pose] as Animation
	for track in range(fingers.get_track_count()):
		var bone := _skeleton.find_bone(fingers.track_get_path(track).get_concatenated_subnames())
		if bone >= 0 and fingers.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			_goal[bone] = fingers.track_get_key_value(track, 0) as Quaternion
			if pose == Pose.OPEN:
				var same := STRETCHED.find_track(fingers.track_get_path(track), Animation.TYPE_ROTATION_3D)
				if same >= 0:
					_goal[bone] = (_goal[bone] as Quaternion).slerp(STRETCHED.track_get_key_value(same, 0), STRETCH)
	_settled = false


func _process(delta: float) -> void:
	if not _settled:
		_move_fingers(1.0 - exp(-FINGER_SPEED * delta))
	aim_arm()


## Leva os dedos e a mão para a pose, `weight` do caminho que falta.
func _move_fingers(weight: float) -> void:
	var left := 0.0
	for bone: int in _goal:
		var turn := _skeleton.get_bone_pose_rotation(bone).slerp(_goal[bone], weight)
		_skeleton.set_bone_pose_rotation(bone, turn)
		left = maxf(left, turn.angle_to(_goal[bone]))
	var place: Array = PLACES[pose]
	var goal := Quaternion.from_euler((place[1] as Vector3) * (PI / 180.0))
	var turned := _hand.quaternion.slerp(goal, weight)
	_hand.position = _hand.position.lerp(place[0], weight)
	_hand.basis = Basis(turned).scaled(Vector3.ONE * MODEL_SCALE)
	left = maxf(left, turned.angle_to(goal))
	_settled = left < 0.005


## Vira o braço do pulso para o cotovelo.
func aim_arm() -> void:
	if not is_inside_tree() or not is_instance_valid(anchor):
		return
	var wrist := _hand.transform * WRIST * Vector3(side, 1.0, 1.0)
	var elbow := to_local(anchor.to_global(ELBOW * Vector3(side, 1.0, 1.0)))
	var along := (elbow - wrist).normalized()
	var up := Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT
	_arm.transform = Transform3D(Basis.looking_at(-along, up), wrist)


# --- A pele e o braço -------------------------------------------------------------

static func _skin_material() -> StandardMaterial3D:
	if _skin == null:
		_skin = _plain_skin(SKIN_TINT)
		_skin.albedo_texture = SKIN_TEXTURE
		_skin.normal_enabled = true
		_skin.normal_texture = SKIN_RELIEF
		_skin.normal_scale = 0.25
	return _skin


static func _plain_skin(color: Color) -> StandardMaterial3D:
	var skin := StandardMaterial3D.new()
	skin.albedo_color = color
	skin.roughness = CharacterLook.ROUGHNESS
	skin.rim_enabled = true
	skin.rim = SKIN_RIM
	skin.rim_tint = CharacterLook.RIM_TINT
	return skin


## O braço, do pulso (origem) para trás (+Z): a braçadeira de couro com as
## bordas enroladas e duas correias, e a manga da camisa com as dobras.
static func _build_arm() -> ArrayMesh:
	if _arm_mesh != null:
		return _arm_mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(tool, [Vector2(-0.028, 0.002), Vector2(-0.025, 0.014), Vector2(-0.016, 0.025), Vector2(0.0, 0.031), Vector2(0.05, 0.034)], Color.WHITE)
	tool.generate_normals()
	tool.set_material(_plain_skin(SKIN * SKIN_TINT))
	_arm_mesh = tool.commit()
	tool.clear()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(tool, [Vector2(0.012, 0.033), Vector2(0.0, 0.038), Vector2(0.002, 0.0425), Vector2(0.01, 0.043), Vector2(0.018, 0.04),
		Vector2(0.09, 0.0425), Vector2(0.15, 0.047), Vector2(0.157, 0.05), Vector2(0.163, 0.051), Vector2(0.167, 0.047), Vector2(0.163, 0.04)], BRACER)
	for strap: Vector2 in [Vector2(0.058, 0.0405), Vector2(0.122, 0.0452)]:
		_lathe(tool, [Vector2(strap.x - 0.009, strap.y - 0.002), Vector2(strap.x - 0.0075, strap.y + 0.0025), Vector2(strap.x + 0.0075, strap.y + 0.004), Vector2(strap.x + 0.009, strap.y)], BRACER.darkened(0.35))
		_lathe(tool, [Vector2(strap.x - 0.0035, strap.y + 0.002), Vector2(strap.x - 0.002, strap.y + 0.005), Vector2(strap.x + 0.002, strap.y + 0.0053), Vector2(strap.x + 0.0035, strap.y + 0.002)], BRACER_TRIM)
	var sleeve: Array[Vector2] = [Vector2(0.158, 0.042)]
	for step in range(40):
		var z := 0.164 + 0.0125 * float(step)
		sleeve.append(Vector2(z, 0.05 + 0.014 * (1.0 - exp(-(z - 0.164) * 45.0)) + 0.02 * (z - 0.164)))
	_lathe(tool, sleeve, SLEEVE, 0.0022)
	tool.generate_normals()
	tool.set_material(LowPoly.material(false))
	return tool.commit(_arm_mesh)


## Uma peça redonda e lisa em volta de +Z: cada ponto do perfil é (z, raio).
## `folds` é a altura das dobras do pano.
static func _lathe(tool: SurfaceTool, profile: Array[Vector2], color: Color, folds := 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for stop in profile:
		var ring: PackedVector3Array = []
		for index in range(ARM_SIDES):
			var angle := TAU * float(index) / float(ARM_SIDES)
			var fold := folds * (sin(stop.x * 95.0 + 2.5 * sin(angle) + angle) * 0.6 + sin(stop.x * 41.0 - 3.0 * angle))
			ring.append(Vector3(cos(angle) * (stop.y + fold), sin(angle) * (stop.y + fold), stop.x))
		rings.append(ring)
	for row in range(rings.size() - 1):
		for index in range(ARM_SIDES):
			var next := (index + 1) % ARM_SIDES
			for point: Vector3 in [rings[row][index], rings[row + 1][next], rings[row][next], rings[row][index], rings[row + 1][index], rings[row + 1][next]]:
				tool.set_color(color)
				tool.add_vertex(point)
