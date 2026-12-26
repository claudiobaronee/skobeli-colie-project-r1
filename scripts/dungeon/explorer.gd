class_name Explorer
extends CharacterBody3D
## O garçom na masmorra, com a armadura que vestiu no manequim da taverna, uma
## espada na mão direita e uma tocha acesa. A armadura dá corações, reduz o
## dano e, com escudo, deixa bloquear (segurar o botão) os golpes de frente. Anda como na taverna (WASD em relação à câmera, Shift corre,
## Espaço dá o dash), e o dash deixa ele intocável por um instante. O ataque
## é um golpe em arco à frente, com recarga curta; se um esqueleto está perto
## e mais ou menos à frente, ele vira para ele antes de golpear. O golpe
## também cava o bloco de rocha à frente dele (RockMass). O que ele tem na
## mão (a ferramenta escolhida na barra, ToolData) decide o dano e quanto
## cada golpe cava.

signal hurt(health: float)
signal died
## Um golpe tirou rocha em `point`.
signal mined(point: Vector3)
## O golpe acertou algo (no meio do movimento): "rock", "enemy", "hard"
## (rocha que não sai com isto) ou "" (o ar). Para o tranco da vista.
signal struck(what: String)

const CHARACTER := "res://assets/kaykit_customers/characters/Knight.glb"
const MODEL_SCALE := 0.55
const WALK_SPEED := 4.2
const RUN_MULTIPLIER := 1.6
const WALK_EASE := 12.0
const DASH_SPEED := 13.0
const DASH_TIME := 0.22
const DASH_COOLDOWN := 0.6
## Corações sem armadura; a armadura soma (max_health).
const MAX_HEALTH := GameState.BASE_HEARTS
## Golpe: recarga, quando ele acerta depois de começar, alcance, abertura do
## arco (cosseno do meio-ângulo, uns 65°) e dano.
const ATTACK_COOLDOWN := 0.45
const ATTACK_HIT_DELAY := 0.2
const ATTACK_RANGE := 2.1
const ATTACK_ARC_COS := 0.42
const ATTACK_DAMAGE := 1
## O bastão varre mais longe e pega também quem está dos lados.
const CLUB_RANGE := 2.5
const CLUB_ARC_COS := -0.3
## Minerar: até que distância dos olhos o golpe chega na rocha para onde
## ele olha.
const MINE_REACH := 2.3
## Animação do golpe mais rápida que a original, para o ataque ser ágil.
const ATTACK_ANIMATION_SPEED := 2.0
## Depois de levar um golpe ele pisca e fica intocável por este tempo.
const INVULNERABLE_TIME := 0.8
const KNOCKBACK := 5.0
## O empurrão soma à velocidade a cada passo da física, e foi afinado a 60 por
## segundo. Contado assim, ele é o mesmo numa parada de impacto.
const KNOCK_RATE := 60.0
const ANIMATIONS := {
	"idle": "Idle_A",
	"walk": "Walking_A",
	"run": "Running_A",
	"dash": "Dodge_Forward",
	"attack_a": "Melee_1H_Attack_Slice_Diagonal",
	"attack_b": "Melee_1H_Attack_Chop",
	"hit": "Hit_A",
	"death": "Death_A",
	"interact": "Interact",
	"block": "Melee_Blocking",
	"block_hit": "Melee_Block_Hit",
}
const LOOPING: Array[String] = ["idle", "walk", "run", "block"]
## Segurando o escudo ele anda mais devagar, e um golpe bloqueado empurra menos.
const BLOCK_SPEED := 0.45
const BLOCK_KNOCKBACK := 0.3
## Quão de frente o golpe precisa vir para o escudo segurar (cosseno, uns 70°).
const BLOCK_ARC_COS := 0.35

var camera: FollowCamera
## A rocha que o golpe cava (a masmorra põe aqui).
var rock_mass: RockMass
## O que está na mão (a barra de 1 a 9); sem nada, a espada velha.
var tool: ToolData
## O que a armadura vestida dá (GameState.armor_stats()).
var stats: Dictionary = {}
var max_health := float(MAX_HEALTH)
var health := float(MAX_HEALTH)
## Segurando o escudo na frente (botão de bloquear e um escudo vestido).
var blocking := false
## Quanto da velocidade a água do chão tira (0,2 nas poças das Catacumbas).
var slow := 0.0
var dead := false
## Desligado, ele não anda nem ataca (no cartão do fim da expedição).
var controls_enabled := true
## Imune a golpes (modo debug).
var invincible := false
var torch_light: OmniLight3D
var model: Node3D

var _animation: AnimationPlayer
var _action_lock := 0.0
var _dash_left := 0.0
var _dash_cooldown := 0.0
var _dash_direction := Vector3.ZERO
var _attack_cooldown := 0.0
var _hit_in := -1.0
## Quanto falta do golpe: enquanto dura ele não vira e anda devagar.
var _swing_left := 0.0
var _combo := 0
var _invulnerable := 0.0
var _knock := Vector3.ZERO
## Que parte da vida cheia o último golpe levado tirou, e se o escudo o segurou.
var last_hurt := 0.0
var last_blocked := false
## Quando cada inimigo esteve por último no arco do golpe que está descendo
## (tempo do golpe): quem acabou de sair ainda leva (GameFeelConfig.hit_grace).
var _in_reach: Dictionary = {}
var _steps := Sfx.Steps.new()
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	name = "Explorer"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.5
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.75
	add_child(collider)

	var scene := load(CHARACTER) as PackedScene
	model = scene.instantiate() as Node3D if scene != null else Node3D.new()
	model.name = "Knight"
	model.scale = Vector3.ONE * MODEL_SCALE
	add_child(model)
	stats = GameState.armor_stats()
	max_health = float(stats["hearts"])
	health = max_health
	ArmorLook.apply(model, GameState.equipped_armor(), true)
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var skeleton := skeletons[0] as Skeleton3D
		var hand := BoneAttachment3D.new()
		hand.name = "SwordHand"
		hand.bone_name = "handslot.r"
		skeleton.add_child(hand)
		var sword := ToolModels.sword(ToolData.Look.OLD, Color("cfd6db"))
		sword.scale = Vector3.ONE / MODEL_SCALE
		hand.add_child(sword)
	_animation = RigAnimations.attach(model, ANIMATIONS, LOOPING)
	_play("idle")

	torch_light = OmniLight3D.new()
	torch_light.name = "TorchLight"
	torch_light.position = Vector3(-0.3, 1.9, 0.2)
	torch_light.light_color = Color("ffa75a")
	torch_light.light_energy = 1.6
	torch_light.omni_range = 7.5
	torch_light.omni_attenuation = 1.1
	# A tocha do explorador é a única luz da masmorra com sombra: é ela que
	# desenha os esqueletos e as pilastras no chão.
	torch_light.shadow_enabled = true
	torch_light.shadow_blur = 1.5
	add_child(torch_light)


## Uma tocha de mão: cabo de madeira, a ponta enrolada e a chama que brilha.
## Fincada no chão (placed), é maior, fica de pé e acende uma luz quente.
static func make_torch(placed: bool) -> Node3D:
	var torch := Node3D.new()
	torch.name = "Torch"
	var stick := 1.1 if placed else 0.5
	var thick := 0.05 if placed else 0.036
	_box_part(torch, Vector3(thick, stick, thick), Vector3(0.0, stick * 0.5, 0.0), Vector3.ZERO, Color("7a4a2a"), 0.0)
	_box_part(torch, Vector3(0.08, 0.1, 0.08), Vector3(0.0, stick, 0.0), Vector3.ZERO, Color("3a2a22"), 0.0)
	var flame := MeshInstance3D.new()
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.06
	flame_mesh.height = 0.2
	flame.mesh = flame_mesh
	flame.position = Vector3(0.0, stick + 0.12, 0.0)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("ffb347")
	glow.emission_enabled = true
	glow.emission = Color("ff8a2a")
	glow.emission_energy_multiplier = 4.0
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.material_override = glow
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torch.add_child(flame)
	if placed:
		var light := OmniLight3D.new()
		light.position = Vector3(0.0, stick + 0.3, 0.0)
		light.light_color = Color("ffa75a")
		light.light_energy = 1.5
		light.omni_range = 6.5
		light.omni_attenuation = 1.2
		torch.add_child(light)
		LightFlicker.add(light, 0.14)
		CaveDressing.embers(torch, Vector3(0.0, stick + 0.15, 0.0), 4)
	return torch


static func _box_part(parent: Node3D, size: Vector3, spot: Vector3, rotation_deg: Vector3, color: Color, metal: float) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = spot
	piece.rotation_degrees = rotation_deg
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal * 0.3
	material.roughness = 0.4 if metal > 0.0 else 0.85
	piece.material_override = material
	parent.add_child(piece)


func _physics_process(delta: float) -> void:
	_attack_cooldown = maxf(_attack_cooldown - delta, 0.0)
	_dash_cooldown = maxf(_dash_cooldown - delta, 0.0)
	_invulnerable = maxf(_invulnerable - delta, 0.0)
	_knock = _knock.lerp(Vector3.ZERO, 1.0 - exp(-8.0 * delta))
	# Pisca enquanto está intocável depois de um golpe.
	model.visible = dead or _invulnerable <= 0.0 or _dash_left > 0.0 or int(_invulnerable * 12.0) % 2 == 0
	if _hit_in >= 0.0:
		_remember_reach()
		_hit_in -= delta
		if _hit_in < 0.0:
			swing_hits()

	var direction := Vector3.ZERO
	if controls_enabled and not dead:
		var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		if camera != null:
			direction = camera.ground_right() * input.x + camera.ground_forward() * input.y
		if direction.length_squared() > 1.0:
			direction = direction.normalized()
	var moving := direction.length_squared() > 0.001
	_swing_left = maxf(_swing_left - delta, 0.0)
	var attacking := _swing_left > 0.0
	blocking = has_shield() and controls_enabled and not dead and _dash_left <= 0.0 and not attacking and Input.is_action_pressed("block")
	if camera != null and _dash_left <= 0.0 and not dead:
		rotation.y = camera.facing_yaw()
	var running := moving and Input.is_action_pressed("run")
	var speed := WALK_SPEED * (RUN_MULTIPLIER if running else 1.0) * (1.0 - slow)
	if attacking:
		speed *= 0.35
	elif blocking:
		speed = WALK_SPEED * BLOCK_SPEED * (1.0 - slow)

	var dashing := _dash_left > 0.0
	if dashing:
		_dash_left = maxf(_dash_left - delta, 0.0)
		velocity.x = _dash_direction.x * DASH_SPEED
		velocity.z = _dash_direction.z * DASH_SPEED
	else:
		var step := 1.0 - exp(-WALK_EASE * delta)
		velocity.x = lerpf(velocity.x, direction.x * speed, step) + _knock.x * delta * KNOCK_RATE
		velocity.z = lerpf(velocity.z, direction.z * speed, step) + _knock.z * delta * KNOCK_RATE
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	var before := global_position
	move_and_slide()
	if dashing and _dash_left <= 0.0:
		GameFeel.dash_land(get_parent() as Node3D, global_position, _dash_direction, camera)
	if _dash_left <= 0.0:
		var walked := Vector2(global_position.x - before.x, global_position.z - before.z).length()
		_steps.walk(walked if moving else 0.0, running, "terra")

	if _action_lock > 0.0:
		_action_lock = maxf(_action_lock - delta, 0.0)
	elif blocking:
		_play("block")
	elif not dead:
		_play(("run" if running else "walk") if moving else "idle")


func is_alive() -> bool:
	return not dead


## Ganha vida (o cajado da lua), até o máximo.
func heal(hearts: float) -> void:
	if not dead:
		health = minf(health + hearts, max_health)


## Para onde ele está virado, no chão.
func facing() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))


## Golpe de espada. O dano sai um instante depois, no meio do movimento.
func attack() -> bool:
	if dead or not controls_enabled or _attack_cooldown > 0.0 or _dash_left > 0.0 or blocking:
		return false
	_combo = (_combo + 1) % 2
	var clip_name := "attack_a" if _combo == 0 else "attack_b"
	_play(clip_name, ATTACK_ANIMATION_SPEED)
	_action_lock = _clip_length(clip_name) / ATTACK_ANIMATION_SPEED * 0.8
	_attack_cooldown = tool.swing_time() if tool != null else ATTACK_COOLDOWN
	_swing_left = _attack_cooldown
	_hit_in = tool.hit_delay() if tool != null else ATTACK_HIT_DELAY
	_in_reach.clear()
	Sfx.play("golpe", -3.0, 1.0, 0.1)
	_warn_enemies()
	return true


## Quem está no arco do golpe que começou vê a espada subir e pode esquivar
## antes de o dano sair (ATTACK_HIT_DELAY depois).
func _warn_enemies() -> void:
	for node in get_tree().get_nodes_in_group(SkeletonEnemy.GROUP):
		var enemy := node as SkeletonEnemy
		if enemy != null and enemy.is_alive() and in_swing(enemy):
			enemy.try_dodge(global_position)


## O mob está no alcance e no arco da espada, à frente.
func in_swing(enemy: SkeletonEnemy) -> bool:
	var to_enemy := enemy.global_position - global_position
	to_enemy.y = 0.0
	var distance := to_enemy.length()
	var wide := tool != null and tool.kind == ToolData.Kind.CLUB
	if distance > (CLUB_RANGE if wide else ATTACK_RANGE):
		return false
	return distance <= 0.6 or facing().dot(to_enemy / distance) >= (CLUB_ARC_COS if wide else ATTACK_ARC_COS)


## Guarda quem está no arco agora, para a tolerância do golpe. Quem está no meio
## de uma esquiva não entra: esquivar continua valendo.
func _remember_reach() -> void:
	for node in get_tree().get_nodes_in_group(SkeletonEnemy.GROUP):
		var enemy := node as SkeletonEnemy
		if enemy != null and enemy.is_alive() and not enemy.is_dodging() and in_swing(enemy):
			_in_reach[enemy.get_instance_id()] = _hit_in


## O inimigo saiu do arco há tão pouco que o golpe ainda o pega.
func _just_left(enemy: SkeletonEnemy) -> bool:
	var seen_at: Variant = _in_reach.get(enemy.get_instance_id())
	return seen_at != null and float(seen_at) - _hit_in <= GameFeel.config.hit_grace


## Acerta todo esqueleto vivo dentro do arco à frente. Devolve quantos.
func swing_hits() -> int:
	var hits := 0
	for node in get_tree().get_nodes_in_group(SkeletonEnemy.GROUP):
		var enemy := node as SkeletonEnemy
		if enemy == null or not enemy.is_alive() or not (in_swing(enemy) or _just_left(enemy)):
			continue
		var to_enemy := enemy.global_position - global_position
		to_enemy.y = 0.0
		if enemy.take_hit(attack_damage(), to_enemy.normalized() if to_enemy.length() > 0.01 else facing(), tool.knockback if tool != null else 1.0):
			hits += 1
	var what := "enemy" if hits > 0 else ""
	var aim := rock_in_reach()
	if hits == 0 and not aim.is_empty():
		var point: Vector3 = aim["point"]
		var result := rock_mass.dig(point, mining_power(), mining_tier())
		if result == "dug":
			mined.emit(point)
			hits += 1
			what = "rock"
		elif result == "tier" or result == "bedrock":
			what = "hard"
	struck.emit(what)
	return hits


## Onde a mira encosta na rocha, ao alcance do golpe (RockMass.aim), ou
## vazio. Mira com a câmera (para cima e para baixo também).
func rock_in_reach() -> Dictionary:
	if rock_mass == null:
		return {}
	if camera != null and camera.is_inside_tree():
		return rock_mass.aim(camera.eye_position(), camera.look_direction(), MINE_REACH)
	return rock_mass.aim(global_position + Vector3(0.0, FollowCamera.EYE_HEIGHT, 0.0), facing(), MINE_REACH)


## Quanto cada golpe tira da dureza da rocha (a picareta tira mais).
func mining_power() -> int:
	return (tool.mining_power if tool != null else 1) + int(stats.get("mining", 0))


## Que minérios a ferramenta na mão quebra (MineralData.min_tier).
func mining_tier() -> int:
	return tool.mining_tier if tool != null else 0


func dash() -> bool:
	if dead or not controls_enabled or _dash_cooldown > 0.0:
		return false
	var input := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	var direction := Vector3.ZERO
	if camera != null:
		direction = camera.ground_right() * input.x + camera.ground_forward() * input.y
	if direction.length_squared() < 0.01:
		direction = facing()
	_dash_direction = direction.normalized()
	rotation.y = atan2(_dash_direction.x, _dash_direction.z)
	_dash_left = DASH_TIME
	_dash_cooldown = DASH_TIME + dash_cooldown()
	# O dash atravessa os golpes: intocável enquanto dura e logo depois.
	_invulnerable = maxf(_invulnerable, DASH_TIME + 0.1)
	_swing_left = 0.0
	_hit_in = -1.0
	GameFeel.dash_start(get_parent(), global_position, _dash_direction)
	_play("dash")
	Sfx.play("dash", -4.0)
	_action_lock = DASH_TIME + 0.12
	return true


## Um esqueleto acertou. Devolve false se o golpe não pegou (dash, piscando
## depois de outro golpe, modo debug).
## from_direction aponta do esqueleto para o explorador. O dano passa pela
## redução da armadura e, se ele está bloqueando de frente, pelo escudo.
func take_hit(damage: float, from_direction: Vector3) -> bool:
	if dead or _invulnerable > 0.0:
		return false
	var blocked := blocking and facing().dot(-from_direction) > BLOCK_ARC_COS
	_knock = from_direction * KNOCKBACK * (BLOCK_KNOCKBACK if blocked else 1.0)
	if invincible:
		_invulnerable = INVULNERABLE_TIME * 0.5
		return false
	last_hurt = damage_taken(damage, blocked) / max_health
	last_blocked = blocked
	health = maxf(health - damage_taken(damage, blocked), 0.0)
	GameFeel.burst(get_parent(), global_position + Vector3(0.0, 1.0, 0.0) - from_direction * 0.6, -from_direction, clampf(last_hurt / GameFeel.config.hurt_critical_fraction, 0.0, 1.0), GameFeel.BLOCKED if blocked else GameFeel.HURT, 0.035)
	_invulnerable = INVULNERABLE_TIME * (0.5 if blocked else 1.0)
	_hit_in = -1.0
	Sfx.play("bloqueio" if blocked else "dano")
	hurt.emit(health)
	if health <= 0.001:
		health = 0.0
		_die()
	elif blocked:
		_play("block_hit")
		_action_lock = 0.3
	else:
		_play("hit")
		_action_lock = 0.35
	return true


## Quanto de um golpe entra, depois da armadura e do escudo.
func damage_taken(damage: float, blocked := false) -> float:
	var taken := damage * (1.0 - float(stats.get("reduction", 0.0)))
	if blocked:
		taken *= 1.0 - float(stats.get("block", 0.0))
	return taken


## A armadura mudou no meio da expedição (pela tela de inventário): lê os
## bônus de novo e troca a roupa. A vida não passa do novo máximo, e vestir
## mais corações não cura.
func refresh_armor() -> void:
	stats = GameState.armor_stats()
	max_health = float(stats["hearts"])
	health = minf(health, max_health)
	if model != null:
		ArmorLook.apply(model, GameState.equipped_armor(), true)
	if not has_shield():
		blocking = false


func has_shield() -> bool:
	return float(stats.get("block", 0.0)) > 0.0


func attack_damage() -> int:
	return (tool.damage if tool != null else ATTACK_DAMAGE) + int(stats.get("damage", 0))


func dash_cooldown() -> float:
	return maxf(DASH_COOLDOWN - float(stats.get("dash_cooldown", 0.0)), 0.15)


func _die() -> void:
	dead = true
	controls_enabled = false
	_play("death")
	_action_lock = 999.0
	died.emit()


func play_interact() -> void:
	_play("interact")
	_action_lock = 0.6


func _play(clip_name: String, speed := 1.0) -> void:
	if _animation == null or not _animation.has_animation(clip_name):
		return
	if _animation.current_animation == clip_name and not clip_name.begins_with("attack"):
		return
	_animation.play(clip_name, 0.12, speed)


func _clip_length(clip_name: String) -> float:
	if _animation == null or not _animation.has_animation(clip_name):
		return 0.5
	return _animation.get_animation(clip_name).length
