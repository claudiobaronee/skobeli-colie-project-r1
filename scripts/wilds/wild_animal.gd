class_name WildAnimal
extends Node3D
## Um bicho da floresta: o veado (uma flechada com o arco todo puxado, ou duas
## fracas) ou o coelho (qualquer uma). Pasta e anda
## devagar; quando o garçom chega perto (de mais longe se ele corre) ou uma
## flecha passa raspando, foge. Abatido, fica no chão até ser recolhido.

enum State { GRAZE, WALK, FLEE, DOWN }

const GROUP := "wild_animal"
## De quão perto ele percebe o garçom andando e correndo.
const NOTICE := 6.5
const NOTICE_RUN := 12.0
const FLEE_TIME := 4.0
const TURN := 7.0
const STATS := {
	true: {"life": 2, "walk": 0.9, "flee": 6.6, "center": 0.9, "radius": 0.55, "stride": 6.0, "items": {"carne_de_caca": 2, "carne": 2}},
	false: {"life": 1, "walk": 0.8, "flee": 5.6, "center": 0.2, "radius": 0.34, "stride": 13.0, "items": {"coelho": 1}},
}

var key := ""
var deer := true
var state := State.GRAZE
var life := 1
var room_width: float
## As árvores que ele contorna.
var trees: Array[WildTree] = []
## A cor do bicho não muda, mas o passo sim: um sorteio por bicho.
var _rng := RandomNumberGenerator.new()
var _time_left := 1.0
var _heading := 0.0
var _stride := 0.0
var _model: Node3D
var _legs: Array[Node3D] = []
var _head: Node3D


## `spec` é uma entrada de WildsMap.animals.
func _init(spec: Dictionary, p_room_width: float) -> void:
	key = spec["key"]
	deer = spec["deer"]
	name = ("Deer_" if deer else "Rabbit_") + key
	add_to_group(GROUP)
	room_width = p_room_width
	position = spec["spot"]
	life = int(stats()["life"])
	_rng.seed = hash([key, position])
	_heading = _rng.randf() * TAU
	rotation.y = _heading
	_model = WildModels.deer() if deer else WildModels.rabbit()
	add_child(_model)
	for index in range(4):
		_legs.append(_model.get_node("Leg%d" % index))
	_head = _model.get_node_or_null("Head")


func stats() -> Dictionary:
	return STATS[deer]


func is_alive() -> bool:
	return state != State.DOWN


## O meio do corpo, para a mira.
func center() -> Vector3:
	return global_position + Vector3(0.0, float(stats()["center"]), 0.0)


## Um passo da vida dele; `watcher` é onde o garçom está e `loud` se corre.
func live(delta: float, watcher: Vector3, loud: bool) -> void:
	if state == State.DOWN:
		return
	var away := global_position - watcher
	away.y = 0.0
	if away.length() < (NOTICE_RUN if loud else NOTICE):
		scare(watcher)
	_time_left -= delta
	if _time_left <= 0.0:
		_choose()
	global_position = _around_trees(global_position)
	var speed := 0.0
	if state == State.WALK:
		speed = float(stats()["walk"])
	elif state == State.FLEE:
		speed = float(stats()["flee"])
	rotation.y = lerp_angle(rotation.y, _heading, 1.0 - exp(-TURN * delta))
	if speed > 0.0:
		var next := global_position + Vector3(sin(rotation.y), 0.0, cos(rotation.y)) * speed * delta
		if _is_home(next):
			global_position = next
		else:
			# A borda da floresta: vira para o meio dela.
			var middle := Vector3(WildsMap.west_edge(room_width) + WildsMap.FOREST_WIDTH * 0.5, 0.0, 8.0)
			_heading = atan2(middle.x - global_position.x, middle.z - global_position.z) + _rng.randf_range(-0.5, 0.5)
	_animate(delta, speed)


## Foge do ponto `from`.
func scare(from: Vector3) -> void:
	if state == State.DOWN:
		return
	var away := global_position - from
	if state != State.FLEE:
		_heading = atan2(away.x, away.z) + _rng.randf_range(-0.5, 0.5)
	state = State.FLEE
	_time_left = FLEE_TIME


## Uma flechada vinda de `from`. Devolve se ele caiu.
func hit(damage: int, from: Vector3) -> bool:
	life -= damage
	var away := center() - from
	away.y = 0.0
	GameFeel.squash(_model, GameFeel.config.squash_enemy * 0.7)
	GameFeel.burst(get_parent(), center(), away.normalized(), 1.0 if life <= 0 else GameFeel.force(damage), GameFeel.FUR, 0.07)
	if life > 0:
		scare(from)
		return false
	state = State.DOWN
	var tween := create_tween()
	tween.tween_property(_model, "rotation:z", PI * 0.5, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(_model, "position:y", 0.16 if deer else 0.08, 0.45)
	return true


## Empurra para fora do tronco quem encostou nele, e assim ele dá a volta.
func _around_trees(spot: Vector3) -> Vector3:
	var room := 0.95 if deer else 0.6
	for tree in trees:
		if not is_instance_valid(tree) or not tree.standing:
			continue
		var away := spot - tree.global_position
		away.y = 0.0
		if away.length() < room:
			spot = tree.global_position + (away.normalized() if away.length() > 0.01 else Vector3.RIGHT) * room
	return Vector3(spot.x, 0.0, spot.z)


func _choose() -> void:
	if state == State.GRAZE or state == State.FLEE:
		state = State.WALK
		_heading += _rng.randf_range(-1.4, 1.4)
		_time_left = _rng.randf_range(1.5, 4.0)
	else:
		state = State.GRAZE
		_time_left = _rng.randf_range(2.0, 6.0)


## Dentro da floresta, longe da água e do vilarejo.
func _is_home(spot: Vector3) -> bool:
	var x := spot.x - WildsMap.west_edge(room_width)
	return x > 3.0 and x < WildsMap.FOREST_WIDTH + 1.0 and spot.z > -19.0 and spot.z < 35.0


func _animate(delta: float, speed: float) -> void:
	_stride += delta * float(stats()["stride"]) * (0.0 if speed <= 0.0 else (2.0 if state == State.FLEE else 1.0))
	var swing := 0.0 if speed <= 0.0 else (0.75 if state == State.FLEE else 0.35)
	for index in range(_legs.size()):
		# No trote as pernas em diagonal vão juntas; o coelho pula com as duas.
		var phase := (0.0 if index in [0, 3] else PI) if deer else (0.0 if index < 2 else PI * 0.8)
		_legs[index].rotation.x = lerpf(_legs[index].rotation.x, sin(_stride + phase) * swing, 1.0 - exp(-14.0 * delta))
	var hop := absf(sin(_stride * 0.5)) * (0.16 if state == State.FLEE else 0.05) if speed > 0.0 else 0.0
	_model.position.y = lerpf(_model.position.y, hop, 1.0 - exp(-16.0 * delta))
	if _head != null:
		_head.rotation.x = lerpf(_head.rotation.x, 0.9 if state == State.GRAZE else 0.0, 1.0 - exp(-3.0 * delta))
