class_name Ailments
extends Node3D
## O que uma arma deixa num inimigo depois do golpe: o fogo, que tira 1 de vida
## por vez, e o gelo, que o deixa lento. É filho do inimigo e some com ele.

const BURN_STEP := 0.65

var enemy: SkeletonEnemy
var burns_left := 0
var chill_left := 0.0

var _burn_in := 0.0
var _flames: CPUParticles3D
var _glow: OmniLight3D
var _ice: Node3D


func _init(p_enemy: SkeletonEnemy) -> void:
	name = "Ailments"
	enemy = p_enemy


func ignite(ticks: int) -> void:
	burns_left = maxi(burns_left, ticks)
	# O fogo derrete o gelo.
	chill_left = 0.0
	if _flames == null:
		_burn_in = BURN_STEP
		_flames = SpellFx.flames(self, Vector3(0.0, enemy.body_height * 0.45, 0.0), enemy.body_radius, 0.42, 22)
		_glow = SpellFx.light(self, Color("ff8a2a"), 1.4, 3.5, 0.0)
		_glow.position.y = 1.0


func chill(seconds: float) -> void:
	chill_left = maxf(chill_left, seconds)
	_put_out()
	if _ice == null:
		_ice = SpellFx.crystals(self, enemy.body_radius)


func _physics_process(delta: float) -> void:
	if burns_left > 0:
		_burn_in -= delta
		if _burn_in <= 0.0:
			_burn_in = BURN_STEP
			burns_left -= 1
			enemy.sear(1)
			if burns_left <= 0:
				_put_out()
	chill_left = maxf(chill_left - delta, 0.0)
	enemy.pace = enemy.chilled_pace if chill_left > 0.0 else 1.0
	if chill_left <= 0.0 and _ice != null:
		_ice.queue_free()
		_ice = null
		SpellFx.ice_burst(enemy.get_parent(), global_position + Vector3(0.0, 0.3, 0.0), 0.7)


func _put_out() -> void:
	burns_left = 0
	if _flames != null:
		_flames.emitting = false
		var ended := _flames
		create_tween().tween_callback(ended.queue_free).set_delay(0.6)
		_flames = null
		_glow.queue_free()
