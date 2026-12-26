class_name SkeletonKing
extends SkeletonEnemy
## O Rei Esqueleto, o chefe do Salão (nível 6): o Skeleton_Warrior com o dobro
## do tamanho dos guardas, de coroa, capa vermelha e espada grande. Espera
## sentado no trono e se levanta quando o explorador entra na sala
## (`arena`), de onde nunca sai.
##
## Golpeia de perto com a espada e, de tempos em tempos, bate no chão: um
## círculo vermelho avisa SLAM_WINDUP segundos antes, e o golpe pega todos
## dentro dele. Com metade da vida grita e passa à segunda fase: anda mais
## rápido e bate no chão mais vezes. Golpes tiram vida, mas não o empurram
## nem interrompem.
##
## Os números de vida e dano ficam em EnemyStats, como os dos outros mobs.

## Levantou do trono: a luta começou.
signal awoke
signal phase_changed
## Bateu no chão (a câmera treme).
signal slammed

enum Act { SEATED, RISING, WALK, SWING, SLAM, ROAR }

const KIND := "skeleton_king"
const NAME := "Rei Esqueleto"
## Com este tamanho e a coroa ele mede 2,8 m (os guardas têm 1,4 m).
const KING_SCALE := 1.16
const RADIUS := 0.55
const SWORD_SIZE := 2.2
## Onde a coroa se apoia, a partir do osso da cabeça, em unidades do modelo.
const CROWN_SPOT := Vector3(0.0, 0.77, -0.02)
const EYES: Array[Vector3] = [Vector3(-0.17, 0.43, 0.3), Vector3(0.17, 0.43, 0.3)]
const EYE_COLOR := Color("ff2410")
## Sentado, o quadril fica esta distância atrás da origem do boneco.
const SEAT_BACK := 0.46
const RISE_LENGTH := 1.4
## Levantando, dá um passo para longe do trono.
const RISE_STEP := 1.1
const SWING_REACH := 2.2
const SWING_HIT := 2.7
const SWING_TIME := 1.3
const SWING_WINDUP := 0.7
const SWING_COOLDOWN := 1.1
const SLAM_RADIUS := 3.0
const SLAM_WINDUP := 1.0
const SLAM_TIME := 1.7
## Segundos entre um golpe no chão e outro, na primeira e na segunda fase.
const SLAM_EVERY: Array[float] = [8.0, 4.5]
const PHASE_SPEED := 1.3
const ROAR_TIME := 1.5
## Até onde ele chega das paredes da sala.
const WALL_GAP := 0.8

## A sala do trono, no chão (x e z do mundo).
var arena := Rect2()
var act := Act.SEATED
var phase := 1
var slam_damage := 1
var _slam_wait := 4.0
var _rise_from := Vector3.ZERO
var _eye_glow: StandardMaterial3D
var _warning: Node3D


func _init() -> void:
	model_scale = KING_SCALE
	body_radius = RADIUS
	body_height = 2.6
	# O gelo quase não o segura.
	chilled_pace = 0.7


func set_difficulty(difficulty: float) -> void:
	super(difficulty)
	slam_damage = EnemyStats.scaled_damage(float(EnemyStats.of(kind)["slam"]), difficulty)


func awake() -> bool:
	return act != Act.SEATED and state != State.DEAD


## O explorador está na sala do trono (`margin` metros para fora também conta).
func target_in_arena(margin := 0.0) -> bool:
	return target != null and target.is_alive() and arena.grow(margin).has_point(Vector2(target.global_position.x, target.global_position.z))


func _clips() -> Dictionary:
	var clips := ANIMATIONS.duplicate()
	clips.merge({
		"sit": "Sit_Chair_Idle", "stand": "Sit_Chair_StandUp", "idle": "Melee_2H_Idle", "walk": "Walking_A",
		"swing": "Melee_2H_Attack_Slice", "slam": "Melee_2H_Attack_Chop", "roar": "Skeletons_Taunt",
	}, true)
	return clips


func _looping() -> Array[String]:
	return ["idle", "walk", "sit"]


func _ready() -> void:
	super()
	_play("sit")


func _dress_rig() -> void:
	super()
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	for hidden_part in ["Skeleton_Warrior_Helmet", "Skeleton_Warrior_Eyes"]:
		for node in _model.find_children(hidden_part, "MeshInstance3D", true, false):
			(node as MeshInstance3D).visible = false
	_tint_parts(["Skeleton_Warrior_Cloak"], Color(1.0, 0.35, 0.35))
	var cape := ArmorLook.copy_mesh("Knight/Knight_Cape")
	if cape != null:
		cape.name = "KingCape"
		cape.material_override = KingDressing.matte(KingDressing.CRIMSON)
		skeleton.add_child(cape)
		cape.skeleton = NodePath("..")
	var head := BoneAttachment3D.new()
	head.name = "KingHead"
	head.bone_name = "head"
	skeleton.add_child(head)
	var crown := KingDressing.crown()
	crown.position = CROWN_SPOT
	head.add_child(crown)
	_eye_glow = KingDressing.glow(EYE_COLOR, 0.8)
	for spot in EYES:
		KingDressing.ball(head, 0.075, _eye_glow, spot).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_update_flash(delta)
	delta *= pace
	if _animation != null:
		_animation.speed_scale = pace
	if act == Act.SEATED:
		if target_in_arena():
			wake()
		return
	_timer -= delta
	if act == Act.RISING:
		# Levanta e só depois se afasta do trono, sem esbarrar nele.
		var step := clampf(1.0 - _timer / RISE_LENGTH, 0.0, 1.0)
		position = _rise_from + _forward() * RISE_STEP * smoothstep(0.45, 1.0, step)
		if step > 0.5:
			_play("walk")
		if _timer <= 0.0:
			act = Act.WALK
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_slam_wait = maxf(_slam_wait - delta, 0.0)
	var wanted := Vector3.ZERO
	match act:
		Act.SWING:
			if _hit_pending:
				_face(target.global_position, delta * 0.4)
			if _hit_pending and _timer <= SWING_TIME - SWING_WINDUP:
				_hit_pending = false
				_strike()
		Act.SLAM:
			if _hit_pending and _timer <= SLAM_TIME - SLAM_WINDUP:
				_hit_pending = false
				_slam()
		Act.WALK:
			wanted = _walk(delta)
	if act != Act.WALK and _timer <= 0.0:
		act = Act.WALK
	velocity = Vector3(wanted.x * pace, 0.0 if is_on_floor() else velocity.y - _gravity * delta, wanted.z * pace)
	move_and_slide()
	# Não sai da sala, nem por um túnel (que é mais baixo que ele).
	if arena.has_area():
		var inside := arena.grow(-WALL_GAP)
		position.x = clampf(position.x, inside.position.x, inside.end.x)
		position.z = clampf(position.z, inside.position.y, inside.end.y)
	if act == Act.WALK:
		_play("walk" if wanted.length() > 0.1 else "idle", 1.0 if phase == 1 else PHASE_SPEED)


## Levanta do trono e começa a luta.
func wake() -> void:
	if act != Act.SEATED or state == State.DEAD:
		return
	act = Act.RISING
	state = State.CHASE
	_timer = RISE_LENGTH
	_rise_from = position
	_play("stand", 1.1)
	awoke.emit()


## Anda até o explorador e escolhe o golpe. Com ele fora da sala, espera no
## meio dela.
func _walk(delta: float) -> Vector3:
	var chasing := target_in_arena(SWING_REACH)
	var goal := target.global_position if chasing else Vector3(arena.get_center().x, 0.0, arena.get_center().y)
	var offset := goal - global_position
	offset.y = 0.0
	var distance := offset.length()
	if chasing:
		if _slam_wait <= 0.0 and distance <= SLAM_RADIUS:
			_start_slam()
			return Vector3.ZERO
		if distance <= SWING_REACH:
			_face(goal, delta)
			if _cooldown <= 0.0:
				_start_swing()
			return Vector3.ZERO
	elif distance < 0.4:
		return Vector3.ZERO
	var direction := _around_shelf(offset.normalized())
	_face(global_position + direction, delta)
	return direction * speed * (PHASE_SPEED if phase == 2 else 1.0)


func _start_swing() -> void:
	act = Act.SWING
	_timer = SWING_TIME
	_hit_pending = true
	_cooldown = SWING_TIME + SWING_COOLDOWN
	_play("swing", 0.85)


func _start_slam() -> void:
	act = Act.SLAM
	_timer = SLAM_TIME
	_hit_pending = true
	_slam_wait = SLAM_EVERY[phase - 1]
	_play("slam", 1.0)
	_warning = KingDressing.slam_warning(get_parent() as Node3D, global_position, SLAM_RADIUS, SLAM_WINDUP)


## A espada desce: acerta à frente, ao alcance dela.
func _strike() -> void:
	_hit_target(SWING_HIT, damage, HIT_ARC_COS)


## O golpe no chão pega em volta toda, no círculo do aviso.
func _slam() -> void:
	_hit_target(SLAM_RADIUS, slam_damage, -1.0)
	for index in range(6):
		var angle := TAU * float(index) / 6.0
		DustCloud.spawn(get_parent() as Node3D, global_position + Vector3(sin(angle), 0.05, cos(angle)) * SLAM_RADIUS * 0.7)
	slammed.emit()


func _hit_target(reach: float, amount: int, arc_cos: float) -> void:
	if target == null or not target.is_alive():
		return
	var offset := target.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance > reach:
		return
	var direction := offset / distance if distance > 0.01 else _forward()
	if distance > 0.5 and _forward().dot(direction) < arc_cos:
		return
	target.take_hit(amount, direction)


func _forward() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))


## O fogo conta como um golpe qualquer.
func sear(amount: int) -> void:
	take_hit(amount, Vector3.ZERO)


## Tira vida, sem empurrão nem interrupção. Sentado, um golpe o acorda.
func take_hit(amount: int, direction: Vector3, knock_scale := 1.0) -> bool:
	if state == State.DEAD:
		return false
	health -= amount
	_react(amount, direction, knock_scale)
	_flash = 0.12
	if health <= 0:
		if is_instance_valid(_warning):
			_warning.queue_free()
		_die()
		return true
	wake()
	if phase == 1 and health * 2 <= max_health:
		_enrage()
	return true


## A segunda fase: grita (o golpe que ele preparava se perde) e acelera.
func _enrage() -> void:
	phase = 2
	if act != Act.RISING:
		act = Act.ROAR
		_timer = ROAR_TIME
		_hit_pending = false
		if is_instance_valid(_warning):
			_warning.queue_free()
		_play("roar", 0.8)
	_slam_wait = minf(_slam_wait, ROAR_TIME + 0.5)
	if _eye_glow != null:
		_eye_glow.albedo_color = Color("ff8a14")
		_eye_glow.emission = Color("ff7a1f")
		_eye_glow.emission_energy_multiplier = 1.6
	phase_changed.emit()


## Cai numa nuvem do tamanho dele.
func _die() -> void:
	var parent := get_parent() as Node3D
	for spot: Vector3 in [Vector3(-0.5, 0.9, 0.0), Vector3(0.5, 1.2, 0.2), Vector3(0.0, 1.8, 0.0), Vector3(0.1, 0.6, -0.5)]:
		DustCloud.spawn(parent, global_position + spot)
	super()
