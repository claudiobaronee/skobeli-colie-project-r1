class_name WildTree
extends Node3D
## Uma árvore que se corta: treme a cada machadada, tomba para longe de quem
## cortou e deixa o toco. A lenha quem guarda é Wilds. Se foi cortada há menos
## de WildsMap.TREE_REST dias, já nasce só o toco.

const FALL_TIME := 1.25
const TRUNK := 0.34

var key := ""
var life := WildsMap.TREE_LIFE
var standing := true

var _model: Node3D
var _body: StaticBody3D
var _shake: Tween


## `spec` é uma entrada de WildsMap.trees.
func _init(spec: Dictionary, grown: bool) -> void:
	key = spec["key"]
	name = "Tree_" + key
	position = spec["spot"]
	standing = grown
	if not grown:
		_add_stump()
		return
	_model = VillageKit.nature(("Pine_%d" if spec["pine"] else "CommonTree_%d") % spec["shape"])
	_model.rotation.y = spec["yaw"]
	_model.scale = Vector3.ONE * float(spec["size"])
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


## Uma machadada vinda de `from`. Devolve se a árvore caiu.
func chop(power: int, from: Vector3) -> bool:
	if not standing:
		return false
	life -= power
	var pivot := _model.get_parent() as Node3D
	var away := global_position - from
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	var axis := Vector3.UP.cross(away).normalized()
	if _shake != null:
		_shake.kill()
	_shake = create_tween()
	if life > 0:
		for lean: float in [0.03, -0.018, 0.008, 0.0]:
			_shake.tween_property(pivot, "quaternion", Quaternion(axis, lean), 0.07)
		return false
	standing = false
	_body.queue_free()
	_add_stump()
	_shake.tween_method(func(t: float) -> void: pivot.quaternion = Quaternion(axis, t * PI * 0.48), 0.0, 1.0, FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	_shake.tween_callback(func() -> void: _land(away))
	_shake.tween_interval(0.9)
	_shake.tween_property(pivot, "position:y", -1.6, 0.9).set_ease(Tween.EASE_IN)
	_shake.tween_callback(pivot.queue_free)
	return true


func _land(away: Vector3) -> void:
	Sfx.play_at("arvore", global_position)
	for reach: float in [1.2, 2.8, 4.4]:
		DustCloud.spawn(self, global_position + away * reach + Vector3(0.0, 0.2, 0.0))


func _add_stump() -> void:
	add_child(WildModels.stump())
