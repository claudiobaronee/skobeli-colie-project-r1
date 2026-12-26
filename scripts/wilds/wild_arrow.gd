class_name WildArrow
extends Node3D
## A flecha do arco de caça: voa em curva, acerta bicho, tronco ou chão e fica
## fincada um tempo. Passar perto de um bicho o assusta.

const GRAVITY := 9.0
const LIFETIME := 9.0
const NEAR_MISS := 2.6
const MAX_FLIGHT := 90.0

## Acertou este bicho (ele já levou a flechada).
signal struck(animal: WildAnimal)

var velocity := Vector3.ZERO
var damage := 1
var animals: Array[WildAnimal] = []
var trees: Array[WildTree] = []
var _from := Vector3.ZERO
var _stuck := false
var _age := 0.0


func _init(p_velocity: Vector3, p_damage: int) -> void:
	name = "WildArrow"
	velocity = p_velocity
	damage = p_damage
	add_child(WildModels.arrow())


func _ready() -> void:
	_from = global_position
	_aim()


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME or global_position.distance_to(_from) > MAX_FLIGHT:
		queue_free()
		return
	if not _stuck:
		fly(delta)


## Um passo do voo, olhando tudo o que há no caminho.
func fly(delta: float) -> void:
	var before := global_position
	velocity.y -= GRAVITY * delta
	var after := before + velocity * delta
	for animal in animals:
		if not is_instance_valid(animal) or not animal.is_alive():
			continue
		var near := Geometry3D.get_closest_point_to_segment(animal.center(), before, after)
		var gap := near.distance_to(animal.center())
		if gap < float(animal.stats()["radius"]):
			_stuck = true
			animal.hit(damage, _from)
			struck.emit(animal)
			queue_free()
			return
		if gap < NEAR_MISS:
			animal.scare(_from)
	for tree in trees:
		if not is_instance_valid(tree) or not tree.standing:
			continue
		var flat := Vector3(tree.global_position.x, after.y, tree.global_position.z)
		if after.y < 4.0 and Geometry3D.get_closest_point_to_segment(flat, before, after).distance_to(flat) < WildTree.TRUNK * 0.8:
			_stick(after)
			return
	if after.y <= 0.02:
		_stick(before.lerp(after, clampf(before.y / maxf(before.y - after.y, 0.001), 0.0, 1.0)))
		return
	global_position = after
	_aim()


func _stick(spot: Vector3) -> void:
	_stuck = true
	global_position = spot
	Sfx.play_at("flecha_fincada", spot, -4.0)


func _aim() -> void:
	if velocity.length() > 0.1:
		look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT)
