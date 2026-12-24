class_name FirstPersonHand
extends Node3D
## Uma mão do jogador em primeira pessoa, com o braço. A mão fica presa ao que
## segura (é filha dele ou da âncora da câmera) e o braço sai do pulso e aponta
## sempre para o cotovelo, parado embaixo da tela: assim ele acompanha qualquer
## golpe sem se soltar do corpo.
##
## Medidas nas unidades das ferramentas (ToolModels): o punho tem uns 11 cm.

## FIST: fechada em volta de um cabo de pé, que passa pela origem.
## PLATE: segura a borda de um prato, que fica na origem, com o polegar por cima.
enum Pose { FIST, PLATE }

const SKIN := Color("eda978")
const BRACER := Color("6b4128")
const BRACER_TRIM := Color("d9a441")
const SLEEVE := Color("e9dcc0")
## O pulso, em cada pose (mão direita).
const WRISTS := {
	Pose.FIST: Vector3(0.026, -0.012, 0.062),
	Pose.PLATE: Vector3(0.062, -0.022, 0.05),
}
## O cotovelo, em relação à âncora da mão na câmera.
const ELBOW := Vector3(0.09, -0.3, 0.3)

## 1 é a direita, -1 a esquerda (espelhada).
var side := 1.0
var pose := -1
## O nó em relação ao qual o cotovelo fica parado (FollowCamera.hand_anchor).
var anchor: Node3D

var _hand: Node3D
var _arm: Node3D


func _init(p_anchor: Node3D, p_side: float, p_pose: Pose) -> void:
	name = "FirstPersonHand"
	anchor = p_anchor
	side = p_side
	_arm = LowPoly.model("Arm", "braço", _build_arm)
	add_child(_arm)
	set_pose(p_pose)


func set_pose(p_pose: Pose) -> void:
	if pose == p_pose:
		return
	pose = p_pose
	if _hand != null:
		_hand.queue_free()
	_hand = LowPoly.model("Palm", "mão%d" % pose, _build_fist if pose == Pose.FIST else _build_plate_hand)
	_hand.scale.x = side
	add_child(_hand)


func _process(_delta: float) -> void:
	aim_arm()


## Vira o braço do pulso para o cotovelo.
func aim_arm() -> void:
	if not is_inside_tree() or not is_instance_valid(anchor):
		return
	var wrist: Vector3 = WRISTS[pose] * Vector3(side, 1.0, 1.0)
	var elbow := to_local(anchor.to_global(ELBOW * Vector3(side, 1.0, 1.0)))
	var along := (elbow - wrist).normalized()
	var up := Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT
	_arm.transform = Transform3D(Basis.looking_at(-along, up), wrist)


# --- As malhas ------------------------------------------------------------------

static func _build_fist(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	# As costas da mão, do pulso aos nós dos dedos.
	LowPoly.loft(matte, rng, [
		LowPoly.section(Vector3(0.026, -0.012, 0.068), Vector3.UP, Vector3.RIGHT, LowPoly.ring(8, 0.032, 0.024)),
		LowPoly.section(Vector3(0.034, -0.004, 0.04), Vector3.UP, Vector3.RIGHT, LowPoly.ring(8, 0.048, 0.022)),
		LowPoly.section(Vector3(0.04, 0.0, 0.0), Vector3.UP, Vector3.RIGHT, LowPoly.ring(8, 0.056, 0.02)),
		LowPoly.section(Vector3(0.036, 0.0, -0.03), Vector3.UP, Vector3.RIGHT, LowPoly.ring(8, 0.052, 0.016)),
	], [SKIN], 0.04)
	# Quatro dedos dando a volta no cabo, o mindinho mais fino.
	for index in range(4):
		var height := 0.039 - 0.026 * float(index)
		var thick := 0.0145 - 0.0008 * float(index)
		LowPoly.tube(matte, rng, [
			Vector3(0.042, height, -0.016), Vector3(0.03, height, -0.042), Vector3(0.0, height - 0.002, -0.05),
			Vector3(-0.03, height - 0.004, -0.038), Vector3(-0.042, height - 0.005, -0.008), Vector3(-0.03, height - 0.006, 0.014),
		], [thick, thick * 1.08, thick, thick, thick * 0.95, thick * 0.6], SKIN.darkened(0.04 * float(index % 2)))
	# O polegar por cima dos dedos.
	LowPoly.tube(matte, rng, [
		Vector3(0.03, 0.012, 0.052), Vector3(0.012, 0.036, 0.054), Vector3(-0.016, 0.046, 0.044), Vector3(-0.042, 0.044, 0.018), Vector3(-0.05, 0.04, -0.004),
	], [0.02, 0.019, 0.0165, 0.015, 0.008], SKIN.lightened(0.05))


## A borda do prato entre o polegar, por cima, e os dedos, por baixo; o prato
## está à esquerda da mão direita.
static func _build_plate_hand(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	LowPoly.loft(matte, rng, [
		LowPoly.section(Vector3(0.066, -0.024, 0.056), Vector3.RIGHT, Vector3.UP, LowPoly.ring(8, 0.032, 0.024)),
		LowPoly.section(Vector3(0.056, -0.02, 0.026), Vector3.RIGHT, Vector3.UP, LowPoly.ring(8, 0.042, 0.024)),
		LowPoly.section(Vector3(0.042, -0.02, -0.012), Vector3.RIGHT, Vector3.UP, LowPoly.ring(8, 0.044, 0.018)),
	], [SKIN], 0.04)
	for index in range(4):
		var along := 0.026 - 0.025 * float(index)
		LowPoly.tube(matte, rng, [
			Vector3(0.05, -0.022, along - 0.01), Vector3(0.014, -0.027, along - 0.022), Vector3(-0.02, -0.024, along - 0.03), Vector3(-0.044, -0.016, along - 0.034),
		], [0.015, 0.015, 0.0135, 0.008], SKIN.darkened(0.04 * float(index % 2)))
	LowPoly.tube(matte, rng, [
		Vector3(0.056, -0.008, 0.036), Vector3(0.036, 0.012, 0.014), Vector3(0.01, 0.018, -0.006), Vector3(-0.012, 0.015, -0.02),
	], [0.021, 0.018, 0.0155, 0.008], SKIN.lightened(0.05))


## O braço, do pulso (origem) para trás (+Z): a braçadeira de couro com filete
## dourado e a manga da camisa.
static func _build_arm(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	LowPoly.tube(matte, rng, [Vector3(0, 0, -0.02), Vector3(0, 0, 0.04)], [0.026, 0.029], SKIN, 0.04)
	LowPoly.tube(matte, rng, [Vector3(0, 0, 0.02), Vector3(0, 0, 0.032)], [0.036, 0.037], BRACER_TRIM, 0.04)
	LowPoly.tube(matte, rng, [Vector3(0, 0, 0.03), Vector3(0, 0, 0.09), Vector3(0, 0, 0.16)], [0.034, 0.039, 0.046], BRACER, 0.1)
	LowPoly.tube(matte, rng, [Vector3(0, 0, 0.158), Vector3(0, 0, 0.17)], [0.049, 0.05], BRACER_TRIM, 0.04)
	LowPoly.tube(matte, rng, [Vector3(0, 0, 0.165), Vector3(0, 0, 0.21), Vector3(0, 0, 0.3), Vector3(0, 0, 0.9)], [0.044, 0.058, 0.062, 0.075], SLEEVE, 0.07)
