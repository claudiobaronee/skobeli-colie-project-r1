class_name WildTree
extends Node3D
## Uma árvore que se corta. A cada machadada o corte claro no tronco fica mais
## fundo, a copa balança e solta folhas. No fim ela estala, tomba devagar e
## depois depressa para longe de quem cortou, quica, e vira toras que voam para
## a mão dele. Sobra o toco. A lenha quem guarda é Wilds. Se foi cortada há
## menos de WildsMap.TREE_REST dias, já nasce só o toco.

const FALL_TIME := 1.7
const TRUNK := 0.34
## A que altura o machado entra.
const CUT_HEIGHT := 0.85
const LOGS := 4

## As toras chegaram na mão de quem cortou.
signal gathered

var key := ""
var life := WildsMap.TREE_LIFE
var standing := true
var pine := false

var _model: Node3D
var _body: StaticBody3D
var _shake: Tween
var _notch: Node3D
var _size := 1.0
var _bark := 0.0


## `spec` é uma entrada de WildsMap.trees.
func _init(spec: Dictionary, grown: bool) -> void:
	key = spec["key"]
	name = "Tree_" + key
	position = spec["spot"]
	standing = grown
	pine = spec["pine"]
	_size = float(spec["size"])
	if not grown:
		_add_stump()
		return
	_model = VillageKit.nature(("Pine_%d" if pine else "CommonTree_%d") % spec["shape"])
	_model.rotation.y = spec["yaw"]
	_model.scale = Vector3.ONE * _size
	# Um pivô no pé do tronco, para tombar.
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	add_child(pivot)
	pivot.add_child(_model)
	_body = StaticBody3D.new()
	_body.collision_layer = DungeonTavern.WALL_LAYER | 1
	_body.collision_mask = 0
	add_child(_body)
	var cylinder := CylinderShape3D.new()
	cylinder.radius = TRUNK
	cylinder.height = 3.0
	var shape := CollisionShape3D.new()
	shape.shape = cylinder
	shape.position.y = 1.5
	_body.add_child(shape)


## Uma machadada vinda de `from`, por quem está em `by` (as toras voam para
## ele). Devolve se a árvore caiu.
func chop(power: int, from: Vector3, by: Node3D = null) -> bool:
	if not standing:
		return false
	life -= power
	var pivot := _model.get_parent() as Node3D
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	var axis := Vector3.UP.cross(away).normalized()
	_open_cut(pivot, -away)
	SpellFx.leaves(get_parent(), global_position + Vector3(0.0, 3.4 * _size, 0.0), 1.3, 9, pine)
	if _shake != null:
		_shake.kill()
	_shake = create_tween()
	if life > 0:
		for lean: float in [0.035, -0.022, 0.012, -0.005, 0.0]:
			_shake.tween_property(pivot, "quaternion", Quaternion(axis, lean), 0.07).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		return false
	standing = false
	_body.queue_free()
	_add_stump()
	# Range e cede devagar, cai cada vez mais depressa e quica uma vez.
	var lying := PI * 0.485
	_shake.tween_property(pivot, "quaternion", Quaternion(axis, 0.07), 0.45).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	_shake.tween_method(func(t: float) -> void: pivot.quaternion = Quaternion(axis, lerpf(0.07, lying, t * t * t)), 0.0, 1.0, FALL_TIME - 0.45)
	_shake.tween_callback(_land.bind(away))
	for lean: float in [lying - 0.07, lying, lying - 0.02, lying]:
		_shake.tween_method(func(turn: float) -> void: pivot.quaternion = Quaternion(axis, turn), lying if lean < lying else lying - 0.07, lean, 0.11).set_ease(Tween.EASE_OUT)
	_shake.tween_interval(0.35)
	_shake.tween_callback(_split.bind(pivot, away, by))
	return true


## O corte: uma cunha clara na casca, que cresce a cada golpe.
func _open_cut(pivot: Node3D, side: Vector3) -> void:
	if _notch == null:
		_notch = WildModels.notch()
		pivot.add_child(_notch)
		_notch.rotation.y = atan2(side.x, side.z)
		_notch.position = side * (bark(side) - 0.03) + Vector3(0.0, CUT_HEIGHT, 0.0)
	var done := clampf(1.0 - float(life) / float(WildsMap.TREE_LIFE), 0.0, 1.0)
	_notch.scale = Vector3(0.7 + done * 0.5, 0.6 + done * 1.1, 1.0)


## Até onde a casca vai do lado `side`, na altura do corte: os troncos são
## tortos e mais grossos embaixo.
func bark(side: Vector3) -> float:
	if _bark > 0.0:
		return _bark
	_bark = TRUNK
	if _model == null:
		return _bark
	var best := 0.0
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		var place := global_transform.affine_inverse() * piece.global_transform
		for point: Vector3 in piece.mesh.get_faces():
			var spot := place * point
			var out := spot.dot(side)
			var aside := absf(spot.dot(side.cross(Vector3.UP)))
			if absf(spot.y - CUT_HEIGHT) < 0.45 and aside < 0.16 and out < 0.9:
				best = maxf(best, out)
	if best > 0.0:
		_bark = best
	return _bark


func _land(away: Vector3) -> void:
	Sfx.play_at("arvore", global_position)
	# Só folhas e lascas: a copa bate no chão e se desmancha um pouco.
	for reach: float in [2.2, 3.6, 5.0]:
		SpellFx.leaves(get_parent(), global_position + away * reach * _size + Vector3(0.0, 0.7, 0.0), 0.9, 16, pine, 1.8)
	SpellFx.splinters(get_parent(), global_position + Vector3(0.0, 0.4, 0.0), Vector3.UP, 12)


## A árvore caída encolhe e dá lugar às toras, que pulam e voam para quem cortou.
func _split(pivot: Node3D, away: Vector3, by: Node3D) -> void:
	SpellFx.leaves(get_parent(), global_position + away * 3.4 * _size + Vector3(0.0, 0.6, 0.0), 1.4, 26, pine, 1.2)
	Sfx.play_at("machado_1", global_position + away * 2.0, -4.0, 0.8)
	var shrink := create_tween()
	shrink.tween_property(pivot, "scale", Vector3(0.02, 1.0, 0.02), 0.2).set_ease(Tween.EASE_IN)
	shrink.tween_callback(pivot.queue_free)
	var across := atan2(-away.z, away.x)
	for index in range(LOGS):
		var piece := WildModels.log_piece()
		add_child(piece)
		var from := global_position + away * (0.9 + 0.75 * float(index)) + Vector3(0.0, 0.18, 0.0)
		piece.global_position = from
		piece.rotation.y = across
		var fly := piece.create_tween()
		fly.tween_method(func(t: float) -> void:
			piece.global_position = from + Vector3(0.0, sin(t * PI) * 0.55, 0.0)
			piece.rotation = Vector3(t * TAU, across, 0.0), 0.0, 1.0, 0.45)
		fly.tween_interval(0.12 + 0.09 * float(index))
		fly.tween_method(func(t: float) -> void:
			var goal := by.global_position + Vector3(0.0, 0.8, 0.0) if is_instance_valid(by) else from
			piece.global_position = from.lerp(goal, t * t) + Vector3(0.0, sin(t * PI) * 0.7, 0.0)
			piece.rotation.x = t * 9.0
			piece.scale = Vector3.ONE * lerpf(1.0, 0.35, t * t), 0.0, 1.0, 0.42)
		fly.tween_callback(piece.queue_free)
		if index == LOGS - 1:
			fly.tween_callback(gathered.emit)


func _add_stump() -> void:
	add_child(WildModels.stump())
