class_name HeldItem
extends Node3D
## O que o explorador tem na mão em primeira pessoa (a ferramenta da barra; na
## floresta e no rio, o machado, o arco ou a vara do garçom, veja Wilds),
## preso à mão da câmera, e os movimentos dele: o golpe da espada (dois, um de
## cada lado, alternados), a picaretada de cima para baixo, fincar a tocha e
## tirar e pôr na mão ao trocar. Tudo feito à mão em quadros-chave
## (posição e giro) com curvas de aceleração.
##
## O golpe chega no alvo em Explorer.ATTACK_HIT_DELAY; ali o explorador diz o
## que acertou (impact): na rocha a mão para um instante (hit-stop) e volta
## num tranco; no ar ela segue o movimento até o fim. Parado, a mão respira; ao
## girar a vista ela fica um pouco para trás.

enum Ease { LINEAR, IN, OUT, IN_OUT, BACK }

## Posição e giro (graus) de descanso, por tipo (ToolData.Kind).
const REST := {
	ToolData.Kind.SWORD: [Vector3(0.04, -0.06, 0.02), Vector3(-30.0, 10.0, -25.0)],
	ToolData.Kind.PICKAXE: [Vector3(0.02, -0.085, 0.02), Vector3(-28.0, 0.0, -22.0)],
	ToolData.Kind.TORCH: [Vector3(0.02, -0.1, 0.0), Vector3(-15.0, 0.0, -12.0)],
	ToolData.Kind.AXE: [Vector3(0.02, -0.085, 0.02), Vector3(-28.0, 0.0, -22.0)],
	ToolData.Kind.BOW: [Vector3(-0.02, -0.05, -0.02), Vector3(0.0, 4.0, -24.0)],
	ToolData.Kind.ROD: [Vector3(0.01, -0.09, 0.0), Vector3(-48.0, 0.0, -8.0)],
}
const MODEL_SCALE := 0.5
## Quanto tudo sobe em relação às poses, para o punho aparecer na tela.
const LIFT := Vector3(0.0, 0.065, -0.03)
## A altura do punho no cabo, por tipo.
const GRIP_HEIGHT := {ToolData.Kind.SWORD: 0.01, ToolData.Kind.PICKAXE: 0.08, ToolData.Kind.TORCH: 0.1, ToolData.Kind.AXE: 0.08, ToolData.Kind.BOW: 0.0, ToolData.Kind.ROD: 0.04}
## Quanto a mão para no impacto.
const HIT_STOP := {"rock": 0.055, "hard": 0.085, "enemy": 0.06}

## [duração, posição, giro em graus, curva]; posição null = descanso.
const SWORD_SWINGS := [
	{
		"strike": [[0.1, Vector3(0.07, 0.06, 0.0), Vector3(-2.0, -8.0, -34.0), Ease.OUT], [0.1, Vector3(-0.13, -0.09, -0.11), Vector3(-100.0, 22.0, 42.0), Ease.IN]],
		"hit": [[0.06, Vector3(-0.1, -0.07, -0.08), Vector3(-88.0, 18.0, 34.0), Ease.OUT], [0.28, null, null, Ease.IN_OUT]],
		"miss": [[0.08, Vector3(-0.19, -0.14, -0.05), Vector3(-118.0, 28.0, 62.0), Ease.OUT], [0.3, null, null, Ease.IN_OUT]],
	},
	{
		"strike": [[0.1, Vector3(-0.15, 0.02, 0.05), Vector3(-55.0, -15.0, 68.0), Ease.OUT], [0.1, Vector3(0.11, -0.04, -0.12), Vector3(-80.0, -12.0, -72.0), Ease.IN]],
		"hit": [[0.06, Vector3(0.08, -0.03, -0.09), Vector3(-74.0, -10.0, -58.0), Ease.OUT], [0.28, null, null, Ease.IN_OUT]],
		"miss": [[0.08, Vector3(0.17, -0.07, -0.06), Vector3(-86.0, -6.0, -92.0), Ease.OUT], [0.3, null, null, Ease.IN_OUT]],
	},
]
const PICKAXE_SWING := {
	"strike": [[0.12, Vector3(0.04, 0.01, -0.02), Vector3(-6.0, 0.0, -38.0), Ease.OUT], [0.08, Vector3(-0.03, -0.03, -0.14), Vector3(-82.0, 0.0, -6.0), Ease.IN]],
	"hit": [[0.07, Vector3(0.015, -0.01, -0.1), Vector3(-54.0, 0.0, -12.0), Ease.OUT], [0.3, null, null, Ease.IN_OUT]],
	"hard": [[0.05, Vector3(0.03, 0.03, -0.05), Vector3(-36.0, 0.0, -17.0), Ease.OUT], [0.06, Vector3(0.0, -0.02, -0.1), Vector3(-58.0, 0.0, -10.0), Ease.IN_OUT], [0.3, null, null, Ease.IN_OUT]],
	"miss": [[0.08, Vector3(-0.01, -0.13, -0.1), Vector3(-100.0, 0.0, -4.0), Ease.OUT], [0.32, null, null, Ease.IN_OUT]],
}
const TORCH_PLACE := [
	[0.1, Vector3(0.0, 0.05, 0.02), Vector3(-5.0, 0.0, -10.0), Ease.OUT],
	[0.1, Vector3(-0.02, -0.2, -0.18), Vector3(-42.0, 0.0, 2.0), Ease.IN],
	[0.26, null, null, Ease.IN_OUT],
]
## Lançar a linha: a vara vai para trás e chicoteia para a frente.
const ROD_CAST := [
	[0.22, Vector3(0.03, 0.02, 0.05), Vector3(8.0, 0.0, -16.0), Ease.OUT],
	[0.14, Vector3(0.0, -0.06, -0.08), Vector3(-74.0, 0.0, -4.0), Ease.IN],
	[0.4, null, null, Ease.IN_OUT],
]
## Ao trocar: a mão sobe de baixo da tela.
const EQUIP_FROM := [Vector3(0.02, -0.34, 0.06), Vector3(40.0, 0.0, -35.0)]

var kind := -1
var model: Node3D
## A mão que segura o cabo; sem ferramenta, ela some junto.
var hand: FirstPersonHand
## Para a vista que puxa a mão para trás (pode ficar vazio).
var camera: FollowCamera

var _keys: Array = []
var _clock := 0.0
var _freeze := 0.0
## O golpe chegou ao alvo e espera o que acertou (impact).
var _swing: Dictionary = {}
var _wait := 0.0
var _combo := 0
var _pose_position := Vector3.ZERO
var _pose_rotation := Quaternion.IDENTITY
var _breath := 0.0
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _looked := false


func _init() -> void:
	name = "HeldItem"


## Põe na mão a ferramenta (null: mão livre); ela sobe de baixo da tela.
func set_tool(tool: ToolData) -> void:
	if model != null:
		model.queue_free()
		model = null
	if hand != null:
		hand.queue_free()
		hand = null
	_keys.clear()
	_swing = {}
	kind = tool.kind if tool != null else -1
	if tool == null:
		return
	match tool.kind:
		ToolData.Kind.PICKAXE:
			model = ToolModels.pickaxe(tool.look, tool.color)
			# A ponta da picareta para a frente.
			model.rotation_degrees.y = 90.0
		ToolData.Kind.TORCH:
			model = Explorer.make_torch(false)
		ToolData.Kind.AXE:
			model = WildModels.axe(tool.look, tool.color)
			model.rotation_degrees.y = 90.0
		ToolData.Kind.BOW:
			model = WildBow.new()
		ToolData.Kind.ROD:
			model = WildModels.rod()
		_:
			model = ToolModels.sword(tool.look, tool.color)
	model.name = "FirstPersonSword"
	model.scale = Vector3.ONE * MODEL_SCALE
	add_child(model)
	hand = FirstPersonHand.new(get_parent() as Node3D, 1.0, FirstPersonHand.Pose.FIST)
	hand.scale = Vector3.ONE * MODEL_SCALE
	hand.position.y = float(GRIP_HEIGHT[tool.kind]) * MODEL_SCALE
	add_child(hand)
	_pose_position = EQUIP_FROM[0]
	_pose_rotation = _quat(EQUIP_FROM[1])
	_play([[0.24, null, null, Ease.BACK]])
	_apply()


## O golpe: a espada alterna os dois lados; a picareta desce de cima.
func swing() -> void:
	if model == null:
		return
	if kind == ToolData.Kind.PICKAXE or kind == ToolData.Kind.AXE:
		_swing = PICKAXE_SWING
	elif kind == ToolData.Kind.BOW:
		return
	elif kind == ToolData.Kind.ROD:
		_swing = {}
		_play(ROD_CAST)
		return
	elif kind == ToolData.Kind.TORCH:
		_swing = {}
		_play(TORCH_PLACE)
		return
	else:
		_swing = SWORD_SWINGS[_combo]
		_combo = (_combo + 1) % SWORD_SWINGS.size()
	_wait = 0.1
	_play(_swing["strike"])


## O golpe chegou: "rock", "hard", "enemy" ou "" (o ar). Para a mão um
## instante e segue com o tranco (ou o resto do movimento).
func impact(what: String) -> void:
	if _swing.is_empty():
		return
	var tail: Array = _swing.get("miss")
	if what == "hard":
		tail = _swing.get("hard", _swing.get("hit"))
	elif what != "":
		tail = _swing.get("hit")
	_freeze = float(HIT_STOP.get(what, 0.0))
	_swing = {}
	_play(tail)


## Está no meio de um movimento.
func is_busy() -> bool:
	return not _keys.is_empty()


func _process(delta: float) -> void:
	if model == null:
		return
	if _freeze > 0.0:
		_freeze -= delta
	elif not _keys.is_empty():
		_clock += delta
		var last: Dictionary = _keys[_keys.size() - 1]
		if _clock >= float(last["time"]):
			_pose_position = last["position"]
			_pose_rotation = last["rotation"]
			_keys.clear()
			if not _swing.is_empty():
				_wait = 0.1
		else:
			_evaluate()
	elif not _swing.is_empty():
		# Parado no fim do golpe, esperando o que ele acertou.
		_wait -= delta
		if _wait <= 0.0:
			impact("")
	_breath += delta
	_update_sway(delta)
	_apply()


func _evaluate() -> void:
	for index in range(1, _keys.size()):
		var key: Dictionary = _keys[index]
		if _clock > float(key["time"]):
			continue
		var previous: Dictionary = _keys[index - 1]
		var span := maxf(float(key["time"]) - float(previous["time"]), 0.0001)
		var t := _ease(clampf((_clock - float(previous["time"])) / span, 0.0, 1.0), int(key["ease"]))
		_pose_position = (previous["position"] as Vector3).lerp(key["position"], t)
		_pose_rotation = (previous["rotation"] as Quaternion).slerp(key["rotation"], t)
		return


## Começa uma sequência a partir de onde a mão está agora.
func _play(spec: Array) -> void:
	var rest: Array = REST.get(kind, REST[ToolData.Kind.SWORD])
	_keys = [{"time": 0.0, "position": _pose_position, "rotation": _pose_rotation, "ease": Ease.LINEAR}]
	var time := 0.0
	for step: Array in spec:
		time += float(step[0])
		var position: Vector3 = step[1] if step[1] != null else rest[0]
		var rotation_deg: Vector3 = step[2] if step[2] != null else rest[1]
		_keys.append({"time": time, "position": position, "rotation": _quat(rotation_deg), "ease": step[3]})
	_clock = 0.0


func _ease(t: float, curve: int) -> float:
	match curve:
		Ease.IN:
			return t * t * t
		Ease.OUT:
			return 1.0 - pow(1.0 - t, 3.0)
		Ease.IN_OUT:
			return t * t * (3.0 - 2.0 * t)
		Ease.BACK:
			var c := 1.7
			return 1.0 + (c + 1.0) * pow(t - 1.0, 3.0) + c * pow(t - 1.0, 2.0)
	return t


## Ao girar a vista a mão fica um pouco para trás e volta.
func _update_sway(delta: float) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	var look := Vector2(camera.rotation.y, camera.look_direction().y)
	var change := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y) if _looked else Vector2.ZERO
	_last_look = look
	_looked = true
	_sway += Vector2(clampf(change.x, -0.08, 0.08), clampf(change.y, -0.08, 0.08))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-10.0 * delta))


func _apply() -> void:
	var breathe := sin(_breath * 1.7)
	var offset := Vector3(_sway.x * 0.35, -_sway.y * 0.3 + breathe * 0.004, 0.0)
	var lean := Quaternion.from_euler(Vector3(breathe * 0.01 + _sway.y * 1.2, _sway.x * 1.5, 0.0))
	position = _pose_position + offset + LIFT
	quaternion = lean * _pose_rotation


func _quat(degrees: Vector3) -> Quaternion:
	return Basis.from_euler(Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z))).get_rotation_quaternion()
