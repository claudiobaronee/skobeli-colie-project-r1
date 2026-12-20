class_name SkeletonEnemy
extends CharacterBody3D
## Um esqueleto da masmorra (KayKit Character Pack Skeletons, CC0) com uma IA
## simples: fica parado até ver o explorador, corre atrás dele e golpeia de
## perto. Se perde o explorador de vista, vai até onde o viu por último e,
## se não o achar, para. Leva um empurrão a cada golpe de espada.
##
## Só "vê" o explorador se nenhuma parede está no meio (raio contra a camada
## das paredes).

signal died(enemy: SkeletonEnemy)
## O mago lança uma bola de gelo (DungeonRun cria a IceBolt).
signal cast(enemy: SkeletonEnemy, from: Vector3, direction: Vector3)

const GROUP := "dungeon_enemy"
const DIR := "res://assets/kaykit_skeletons/"
const MODEL_SCALE := 0.55
## Os tipos: modelo, vida, velocidade correndo e dano do golpe.
const KINDS := {
	"minion": {"model": "Skeleton_Minion.glb", "health": 3, "speed": 2.7, "damage": 1},
	"rogue": {"model": "Skeleton_Rogue.glb", "health": 2, "speed": 3.5, "damage": 1},
	"warrior": {"model": "Skeleton_Warrior.glb", "health": 5, "speed": 2.3, "damage": 2},
	## O mago fica longe e lança bolas de gelo (só nas Catacumbas alagadas).
	"mage": {"model": "Skeleton_Mage.glb", "health": 2, "speed": 2.4, "damage": 1, "ranged": true},
}
## O mago: lança a até CAST_RANGE, recua se o explorador chega a menos de
## KEEP_AWAY e lança de CAST_INTERVAL em CAST_INTERVAL segundos.
const CAST_RANGE := 7.0
const KEEP_AWAY := 4.0
const CAST_INTERVAL := 2.5
const CAST_TIME := 0.9
const CAST_WINDUP := 0.45
## Vê o explorador a esta distância quando parado; já perseguindo, só
## desiste além de LOSE_SIGHT.
const SIGHT := 9.0
const LOSE_SIGHT := 15.0
## Começa o golpe a esta distância e acerta se o explorador ainda estiver a
## HIT_REACH quando o golpe desce (WINDUP depois de começar).
const ATTACK_REACH := 1.5
const HIT_REACH := 1.9
const HIT_ARC_COS := 0.2
const ATTACK_TIME := 1.0
const WINDUP := 0.5
const ATTACK_COOLDOWN := 1.2
const HURT_TIME := 0.35
const KNOCKBACK := 7.0
const TURN_SPEED := 9.0
## Espaço entre esqueletos, para não se empilharem.
const PERSONAL_SPACE := 1.1
const ANIMATIONS := {
	"idle": "Idle_B",
	"walk": "Walking_B",
	"run": "Running_A",
	"attack": "Melee_1H_Attack_Chop",
	"hit": "Hit_B",
	"death": "Death_A",
	"cast": "Ranged_Magic_Shoot",
}
const LOOPING: Array[String] = ["idle", "walk", "run"]

enum State { IDLE, CHASE, ATTACK, HURT, DEAD }

var kind := "minion"
var health := 3
var max_health := 3
var speed := 2.7
var damage := 1
## Ataca de longe (o mago).
var ranged := false
## Vida e dano do tipo, antes da dificuldade da descida (set_difficulty).
var base_health := 3
var base_damage := 1
var state := State.IDLE
var target: Explorer

var _model: Node3D
var _animation: AnimationPlayer
var _timer := 0.0
var _cooldown := 0.0
var _hit_pending := false
var _last_seen := Vector3.ZERO
var _knock := Vector3.ZERO
var _flash := 0.0
var _flash_material: StandardMaterial3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func setup(p_kind: String, p_target: Explorer) -> SkeletonEnemy:
	kind = p_kind if KINDS.has(p_kind) else "minion"
	var stats: Dictionary = KINDS[kind]
	base_health = int(stats["health"])
	base_damage = int(stats["damage"])
	max_health = base_health
	health = max_health
	speed = float(stats["speed"])
	damage = base_damage
	ranged = bool(stats.get("ranged", false))
	target = p_target
	return self


## A dificuldade da descida multiplica a vida (para cima) e o dano (para
## baixo, nunca menos de 1). Quem já levou golpes continua com o mesmo dano
## sofrido, e ninguém morre só porque a dificuldade mudou.
func set_difficulty(difficulty: float) -> void:
	var new_max := ceili(float(base_health) * difficulty)
	health = maxi(health + new_max - max_health, 1)
	max_health = new_max
	damage = maxi(floori(float(base_damage) * difficulty), 1)


func _ready() -> void:
	name = "Skeleton_%s" % kind
	add_to_group(GROUP)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.32
	capsule.height = 1.5
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.75
	add_child(collider)
	var scene := load(DIR + String(KINDS[kind]["model"])) as PackedScene
	_model = scene.instantiate() as Node3D if scene != null else Node3D.new()
	_model.scale = Vector3.ONE * MODEL_SCALE
	# Os esqueletos chamam o rig de "Rig"; as animações procuram "Rig_Medium"
	# (os ossos são os mesmos dos aventureiros).
	var rig := _model.get_node_or_null("Rig")
	if rig != null:
		rig.name = "Rig_Medium"
	add_child(_model)
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty() and not ranged:
		var hand := BoneAttachment3D.new()
		hand.bone_name = "handslot.r"
		(skeletons[0] as Skeleton3D).add_child(hand)
		var sword := Explorer.make_sword(Color("8d8577"))
		sword.scale = Vector3.ONE / MODEL_SCALE * 0.85
		hand.add_child(sword)
	_animation = RigAnimations.attach(_model, ANIMATIONS, LOOPING)
	_play("idle")
	_flash_material = StandardMaterial3D.new()
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_material.albedo_color = Color(1.0, 0.95, 0.85, 0.0)


func is_alive() -> bool:
	return state != State.DEAD


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_knock = _knock.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * delta))
	_update_flash(delta)
	var wanted := Vector3.ZERO
	match state:
		State.DEAD:
			velocity.x = _knock.x
			velocity.z = _knock.z
		State.HURT:
			_timer -= delta
			if _timer <= 0.0:
				state = State.CHASE
		State.ATTACK:
			_face(target.global_position, delta)
			_timer -= delta
			if _hit_pending and ranged and _timer <= CAST_TIME - CAST_WINDUP:
				_hit_pending = false
				_cast_bolt()
			elif _hit_pending and not ranged and _timer <= ATTACK_TIME - WINDUP:
				_hit_pending = false
				_strike()
			if _timer <= 0.0:
				state = State.CHASE
		State.IDLE:
			if _sees_target(SIGHT):
				_alert()
		State.CHASE:
			wanted = _chase(delta)
	if state != State.DEAD:
		velocity.x = wanted.x + _knock.x
		velocity.z = wanted.z + _knock.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	if state == State.IDLE:
		_play("idle")
	elif state == State.CHASE:
		_play("run" if wanted.length() > speed * 0.6 else ("walk" if wanted.length() > 0.1 else "idle"))


## Viu o explorador (ou levou um golpe dele): passa a persegui-lo.
func _alert() -> void:
	if state == State.DEAD or target == null:
		return
	_last_seen = target.global_position
	if state == State.IDLE:
		state = State.CHASE


## Persegue: vai até o explorador se o vê, ou até onde o viu por último.
## Devolve a velocidade desejada no chão.
func _chase(delta: float) -> Vector3:
	if target == null or not target.is_alive():
		state = State.IDLE
		return Vector3.ZERO
	var sees := _sees_target(LOSE_SIGHT)
	if sees:
		_last_seen = target.global_position
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	if ranged and sees and to_target.length() <= CAST_RANGE:
		return _keep_casting(to_target, delta)
	if sees and to_target.length() <= ATTACK_REACH:
		_face(target.global_position, delta)
		if _cooldown <= 0.0:
			_start_attack()
		return Vector3.ZERO
	var to_goal := _last_seen - global_position
	to_goal.y = 0.0
	if not sees and to_goal.length() < 0.5:
		state = State.IDLE
		return Vector3.ZERO
	var direction := to_goal.normalized() + _separation()
	direction.y = 0.0
	direction = direction.normalized()
	_face(global_position + direction, delta)
	var pace := speed if to_goal.length() > 3.0 else speed * 0.7
	return direction * pace


## Empurra para longe dos outros esqueletos muito perto.
func _separation() -> Vector3:
	var push := Vector3.ZERO
	for node in get_tree().get_nodes_in_group(GROUP):
		var other := node as SkeletonEnemy
		if other == self or other == null or not other.is_alive():
			continue
		var away := global_position - other.global_position
		away.y = 0.0
		var distance := away.length()
		if distance > 0.01 and distance < PERSONAL_SPACE:
			push += away / distance * (PERSONAL_SPACE - distance)
	return push


func _sees_target(reach: float) -> bool:
	if target == null or not target.is_alive() or not is_inside_tree():
		return false
	var from := global_position + Vector3(0.0, 1.0, 0.0)
	var to := target.global_position + Vector3(0.0, 1.0, 0.0)
	if from.distance_to(to) > reach:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to, DungeonTavern.WALL_LAYER)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## O mago vendo o explorador de perto o bastante: vira para ele, recua se
## ele chega perto demais e lança quando o tempo deixa.
func _keep_casting(to_target: Vector3, delta: float) -> Vector3:
	_face(target.global_position, delta)
	if _cooldown <= 0.0:
		state = State.ATTACK
		_timer = CAST_TIME
		_hit_pending = true
		_cooldown = CAST_INTERVAL
		_play("cast")
		return Vector3.ZERO
	if to_target.length() < KEEP_AWAY:
		var away := (-to_target.normalized() + _separation()).normalized()
		return away * speed * 0.6
	return Vector3.ZERO


func _cast_bolt() -> void:
	if target == null or not target.is_alive():
		return
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	cast.emit(self, global_position + forward * 0.5, to_target if to_target.length() > 0.01 else forward)


func _start_attack() -> void:
	state = State.ATTACK
	_timer = ATTACK_TIME
	_hit_pending = true
	_cooldown = ATTACK_TIME + ATTACK_COOLDOWN
	_play("attack", 1.05)


## O golpe desce: acerta se o explorador ainda está perto e à frente.
func _strike() -> void:
	if target == null or not target.is_alive():
		return
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var distance := to_target.length()
	if distance > HIT_REACH:
		return
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	if distance > 0.5 and forward.dot(to_target / distance) < HIT_ARC_COS:
		return
	target.take_hit(damage, to_target.normalized() if distance > 0.01 else forward)


## Levou um golpe de espada: perde vida, é empurrado e para o que fazia.
func take_hit(amount: int, direction: Vector3) -> void:
	if state == State.DEAD:
		return
	health -= amount
	_knock = direction * KNOCKBACK
	_flash = 0.15
	_hit_pending = false
	if health <= 0:
		_die()
		return
	_alert()
	state = State.HURT
	_timer = HURT_TIME
	_cooldown = maxf(_cooldown, 0.4)
	_play("hit", 1.4)


## O golpe final: o esqueleto some na hora numa nuvenzinha de poeira, como os
## clientes que perdem a paciência, e o saque salta dela (DungeonRun ouve
## `died` neste mesmo instante).
func _die() -> void:
	state = State.DEAD
	remove_from_group(GROUP)
	collision_layer = 0
	died.emit(self)
	var parent := get_parent() as Node3D
	if parent != null:
		DustCloud.spawn(parent, global_position + Vector3(0.0, 0.3, 0.0))
	visible = false
	queue_free()


func _face(point: Vector3, delta: float) -> void:
	var to_point := point - global_position
	if Vector2(to_point.x, to_point.z).length_squared() < 0.0001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(to_point.x, to_point.z), 1.0 - exp(-TURN_SPEED * delta))


func _update_flash(delta: float) -> void:
	if _flash <= 0.0 and _flash_material.albedo_color.a <= 0.0:
		return
	_flash = maxf(_flash - delta, 0.0)
	_flash_material.albedo_color.a = 0.7 if _flash > 0.0 else 0.0
	for mesh in _model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = _flash_material if _flash > 0.0 else null


func _play(clip_name: String, play_speed := 1.0) -> void:
	if _animation == null or not _animation.has_animation(clip_name):
		return
	if _animation.current_animation == clip_name and clip_name != "attack" and clip_name != "hit":
		return
	_animation.play(clip_name, 0.12, play_speed)
