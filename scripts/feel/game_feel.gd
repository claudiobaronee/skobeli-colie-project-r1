class_name GameFeel
extends Node
## As reações do jogo aos impactos: a parada do tempo, o achatar e esticar, a
## poeira e as faíscas. Só enfeita: nada aqui mexe em corpo de colisão. Os
## números vêm de data/game_feel.tres (GameFeelConfig). O nó, na raiz da árvore,
## é o único dono de Engine.time_scale.

static var config: GameFeelConfig = preload("res://data/game_feel.tres")
static var _keeper: GameFeel

const BONE: Array = [Color(1.0, 0.95, 0.8), Color(0.95, 0.8, 0.55), Color(0.6, 0.45, 0.3, 0.0)]
const FUR: Array = [Color(0.72, 0.52, 0.34), Color(0.55, 0.4, 0.28), Color(0.45, 0.33, 0.24, 0.0)]
const HURT: Array = [Color(0.9, 0.16, 0.1), Color(0.7, 0.07, 0.05), Color(0.4, 0.02, 0.02, 0.0)]
const BLOCKED: Array = [Color(1.0, 0.9, 0.55), Color(1.0, 0.6, 0.2), Color(0.8, 0.25, 0.05, 0.0)]

var _until := 0
var _ended := -1_000_000_000
var _speed_before := 1.0


# --- Parada do tempo ----------------------------------------------------------

## Para o jogo por `seconds` de relógio. Duas ao mesmo tempo contam como a mais
## longa, e logo depois de uma não vem outra (hitstop_rest).
static func hit_stop(from: Node, seconds: float) -> void:
	if seconds <= 0.0 or from == null or not from.is_inside_tree():
		return
	if not is_instance_valid(_keeper):
		_keeper = GameFeel.new()
		_keeper.name = "GameFeel"
		_keeper.process_mode = Node.PROCESS_MODE_ALWAYS
		from.get_tree().root.add_child.call_deferred(_keeper)
	_keeper._stop(seconds)


func _stop(seconds: float) -> void:
	var now := Time.get_ticks_usec()
	if _until == 0:
		if now - _ended < int(config.hitstop_rest * 1_000_000.0):
			return
		_speed_before = Engine.time_scale
		Engine.time_scale = _speed_before * config.hitstop_speed
	_until = maxi(_until, now + int(seconds * 1_000_000.0))


func _process(_delta: float) -> void:
	if _until > 0 and Time.get_ticks_usec() >= _until:
		_resume()


func _exit_tree() -> void:
	_resume()


func _resume() -> void:
	if _until == 0:
		return
	Engine.time_scale = _speed_before
	_until = 0
	_ended = Time.get_ticks_usec()


# --- Força --------------------------------------------------------------------

## A força de um golpe do jogador, de 0 a 1: o dano, com um pouco do empurrão.
static func force(damage: float, knock := 1.0) -> float:
	return clampf(damage * lerpf(1.0, knock, 0.3) / config.shake_full_force, 0.0, 1.0)


# --- Achatar e esticar --------------------------------------------------------

## Achata o modelo (`amount` negativo estica) e o devolve à forma com um
## balanço. Só para nós de desenho: o corpo de colisão fica como está.
static func squash(model: Node3D, amount: float) -> void:
	if model == null or not model.is_inside_tree() or is_zero_approx(amount):
		return
	var running: Tween = model.get_meta("squash") if model.has_meta("squash") else null
	if running != null:
		running.kill()
	if not model.has_meta("rest_scale"):
		model.set_meta("rest_scale", model.scale)
	var rest: Vector3 = model.get_meta("rest_scale")
	model.scale = rest * Vector3(1.0 + amount * 0.6, 1.0 - amount, 1.0 + amount * 0.6)
	var tween := model.create_tween()
	tween.tween_property(model, "scale", rest, config.squash_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	model.set_meta("squash", tween)


# --- Partículas ---------------------------------------------------------------

## Lascas que saltam de um golpe, na direção dele.
static func burst(parent: Node, spot: Vector3, direction: Vector3, strength: float, colors: Array, size := 0.07) -> void:
	var amount := roundi(lerpf(config.hit_particles_min, config.hit_particles_max, strength))
	if parent == null or amount <= 0:
		return
	# Do lado de quem bateu, para não nascerem escondidas atrás do corpo.
	var root := SpellFx.holder(parent, spot - direction * 0.35, 1.0)
	var chips := SpellFx.particles(root, {"once": true, "amount": amount, "life": 0.55, "size": size, "radius": 0.12,
		"direction": (Vector3.UP - direction * 0.35).normalized(), "spread": 75.0, "speed": [1.4, lerpf(2.6, 5.0, strength)],
		"gravity": Vector3(0.0, -9.0, 0.0), "colors": colors, "grow": [1.0, 0.5]})
	chips.mesh = _chip(size)


## Uma lasca de oito faces, da cor da partícula e com a luz da cena.
static func _chip(size: float) -> Mesh:
	var chip := SphereMesh.new()
	chip.radius = size * 0.4
	chip.height = size
	chip.radial_segments = 4
	chip.rings = 1
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	chip.material = material
	return chip


## Poeira rente ao chão, para onde o corpo ia.
static func dust(parent: Node, feet: Vector3, direction: Vector3, strength := 1.0) -> void:
	var amount := roundi(config.dust_amount * strength)
	if parent == null or amount <= 0:
		return
	var root := SpellFx.holder(parent, feet + Vector3(0.0, 0.1, 0.0), 1.1)
	SpellFx.particles(root, {"once": true, "add": false, "amount": amount, "life": 0.7, "size": 0.55, "radius": 0.3,
		"direction": (direction + Vector3.UP * 0.6).normalized(), "spread": 75.0, "speed": [0.8, 2.6], "damping": 3.5,
		"gravity": Vector3(0.0, 0.3, 0.0), "colors": [Color(0.6, 0.51, 0.41, 0.85), Color(0.55, 0.47, 0.38, 0.5), Color(0.5, 0.43, 0.35, 0.0)], "grow": [0.5, 1.4]})


## O dash saiu: a poeira fica para trás.
static func dash_start(parent: Node, feet: Vector3, direction: Vector3) -> void:
	dust(parent, feet, -direction, 0.6)


## O dash pousou: poeira para a frente, e a vista desce um pouco e volta.
static func dash_land(parent: Node3D, feet: Vector3, direction: Vector3, camera: FollowCamera) -> void:
	# À frente dos pés, onde a câmera em primeira pessoa a vê, mas antes da parede.
	var low := feet + Vector3(0.0, 0.3, 0.0)
	var wall := Shot.first_wall(parent.get_world_3d(), low, low + direction * 2.4, Callable())
	var ahead := 2.0 if wall == Vector3.INF else maxf(low.distance_to(wall) - 0.4, 0.0)
	dust(parent, feet + direction * ahead, direction)
	if camera != null:
		camera.dip(config.landing_dip)
