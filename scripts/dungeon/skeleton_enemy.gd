class_name SkeletonEnemy
extends CharacterBody3D
## Um esqueleto da masmorra (KayKit Character Pack Skeletons, CC0) com uma IA
## simples: fica parado até ver o explorador, corre atrás dele e golpeia de
## perto. Se perde o explorador de vista, vai até onde o viu por último e,
## se não o achar, para. Leva um empurrão a cada golpe de espada.
##
## Só "vê" o explorador se nenhuma parede está no meio (raio contra a camada
## das paredes, onde também ficam as pedras grandes).
##
## Vida, dano e velocidade de cada tipo ficam em EnemyStats. O rogue espera
## agachado atrás de uma pedra (`hide_behind`) até o explorador chegar a
## metade da sala ou acertá-lo. Ele é invisível: contorna o explorador até as
## costas dele e só aparece quando começa o primeiro golpe, meio segundo
## antes do dano, que pelas costas é maior.
##
## Os outros mobs usam o mesmo corpo: o ranger e o bárbaro do Covil dos
## saqueadores são aventureiros do KayKit (o mesmo rig dos esqueletos), e a
## aranha do Ninho é um bicho com as animações dela (CREATURES).

signal died(enemy: SkeletonEnemy)
## Levou um golpe (antes de `died`, se foi o último).
signal hit_taken(enemy: SkeletonEnemy, amount: int, knock: float, direction: Vector3)
## O mago lança uma bola de gelo (DungeonRun cria a IceBolt).
signal cast(enemy: SkeletonEnemy, from: Vector3, direction: Vector3)
## O invocador terminou de chamar um esqueleto (DungeonRun o põe na sala).
signal summoned(enemy: SkeletonEnemy)

const GROUP := "dungeon_enemy"
const DIR := "res://assets/kaykit_skeletons/"
const MODEL_SCALE := 0.55
## O modelo de cada tipo (os números ficam em EnemyStats). O mago fica longe
## e lança bolas de gelo (só nas Catacumbas alagadas).
const MODELS := {
	"minion": DIR + "Skeleton_Minion.glb",
	"rogue": DIR + "Skeleton_Rogue.glb",
	"warrior": DIR + "Skeleton_Warrior.glb",
	"mage": DIR + "Skeleton_Mage.glb",
	"ranger": ADVENTURERS + "Ranger.glb",
	"barbarian": ADVENTURERS + "Barbarian.glb",
	"spider": SPIDER,
	"spider_mother": SPIDER,
	"cultist": ADVENTURERS + "Rogue_Hooded.glb",
	"cult_mage": ADVENTURERS + "Mage.glb",
	"summoner": DIR + "Skeleton_Mage.glb",
	"summoned": DIR + "Skeleton_Minion.glb",
	"royal_guard": DIR + "Skeleton_Warrior.glb",
	"royal_mage": DIR + "Skeleton_Mage.glb",
	"skeleton_king": DIR + "Skeleton_Warrior.glb",
}
const ADVENTURERS := "res://assets/kaykit_customers/characters/"
## A aranha (br-n518, CC0), com as animações dela: Idle, Walk e Attack.
const SPIDER := "res://assets/opengameart_spider/spider.glb"
## Os bichos sem o rig dos esqueletos: o tamanho do modelo, o raio do corpo
## e os clipes que vêm no modelo para cada animação do jogo (o que falta,
## como a morte, só não toca).
const CREATURES := {
	"spider": {"scale": 0.08, "radius": 0.45},
	"spider_mother": {"scale": 0.144, "radius": 0.8},
}
const CREATURE_ANIMATIONS := {"idle": "Idle", "walk": "Walk", "run": "Walk", "attack": "Attack"}
## O golpe é pelas costas quando o explorador olha para longe do esqueleto
## (o produto da direção dele com a do esqueleto até ele passa disto).
const BACKSTAB_COS := 0.3
## O mago: lança a até CAST_RANGE, recua se o explorador chega a menos de
## KEEP_AWAY e lança de CAST_INTERVAL em CAST_INTERVAL segundos.
const CAST_RANGE := 7.0
const KEEP_AWAY := 4.0
const CAST_INTERVAL := 2.5
const CAST_TIME := 0.9
const CAST_WINDUP := 0.45
## O arqueiro (o ranger) atira mais de longe.
const ARROW_RANGE := 9.0
## A roupa do ranger inimigo, verde-musgo (o explorador usa a mesma camisa,
## os braços e as botas do Ranger, sem tinta).
const RANGER_TINT := Color(0.5, 0.66, 0.4)
const RANGER_PARTS: Array[String] = ["Ranger_Body", "Ranger_ArmLeft", "Ranger_ArmRight", "Ranger_LegLeft", "Ranger_LegRight", "Ranger_Cape"]
## A capa e o elmo (ou chapéu) dos guardas do rei, avermelhados.
const ROYAL_TINT := Color(1.0, 0.42, 0.4)
## Os cultistas são modelos que também aparecem como clientes: a roupa deles
## é vinho quase preta (o rosto fica na sombra) e os olhos brilham.
const CULTISTS: Array[String] = ["cultist", "cult_mage"]
const CULT_ROBE := Color("3a0f1c")
const CULT_GLOW := Color("ff5a3c")
## Os olhos deles, a partir do osso da cabeça (a frente é +Z).
const CULT_EYES := {
	"cultist": [Vector3(-0.17, 0.47, 0.5), Vector3(0.17, 0.47, 0.5)],
	"cult_mage": [Vector3(-0.17, 0.47, 0.5), Vector3(0.17, 0.47, 0.5)],
}
## Invocar: o gesto dura SUMMON_TIME e o esqueleto surge em SUMMON_WINDUP; um
## golpe antes disso interrompe. Ele leva RISE_TIME para sair do chão.
const SUMMON_TIME := 1.8
const SUMMON_WINDUP := 1.0
const RISE_TIME := 1.5
## Os olhos da aranha, no espaço do modelo (a cabeça fica para +Z).
const SPIDER_EYES: Array[Vector3] = [Vector3(-0.38, 3.05, 2.3), Vector3(0.38, 3.05, 2.3), Vector3(-0.2, 3.25, 2.15), Vector3(0.2, 3.25, 2.15)]
## O quanto a textura da aranha brilha sozinha, para ela não sumir no escuro.
const SPIDER_SELF_LIGHT := 0.45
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
	"draw": "Ranged_Bow_Draw",
	"release": "Ranged_Bow_Release",
	"hide": "Crouching",
	"dodge_left": "Dodge_Left",
	"dodge_right": "Dodge_Right",
	"dodge_back": "Dodge_Backward",
	"summon": "Ranged_Magic_Summon",
	"rise": "Skeletons_Spawn_Ground",
}
const CULT_SHADER := preload("res://scripts/dungeon/cultist.gdshader")
const LOOPING: Array[String] = ["idle", "walk", "run", "hide"]

## A esquiva: um pulo de DODGE_DISTANCE metros em DODGE_TIME segundos, para
## o lado ou para trás de quem golpeia. Só esquiva para onde não há parede.
const DODGE_DISTANCE := 1.8
const DODGE_TIME := 0.3

enum State { IDLE, CHASE, ATTACK, HURT, DEAD, DODGE, RISE }

var kind := "minion"
var health := 3
var max_health := 3
var speed := 2.7
var damage := 1
## O dano pelas costas do explorador (o do rogue é maior).
var backstab_damage := 1
## Ataca de longe (o mago e o ranger).
var ranged := false
## Atira flechas (o ranger) em vez de bolas de gelo.
var arrow := false
## Invoca esqueletos (o invocador); `can_summon` diz se a sala ainda deixa.
var summons := false
var can_summon: Callable
## Quem invocou este esqueleto, ou null: os invocados não deixam saque e
## somem com ele.
var summoner: SkeletonEnemy
var _summoning := false
var _summon_wait := EnemyStats.SUMMON_INTERVAL * 0.4
var shot_interval := CAST_INTERVAL
var shot_range := CAST_RANGE
## Agachado atrás de uma pedra, esperando (o rogue).
var hidden := false
## Até onde o escondido nota o explorador (metade da sala dele).
var notice_radius := EnemyStats.HIDDEN_NOTICE
## Invisível até começar o primeiro golpe ou levar um (o rogue).
var invisible := false
var _stalk := 0.0
## A pedra que o esconde: não conta como parede quando ele procura o
## explorador perto.
var cover: CollisionObject3D
## Vida e dano do tipo, antes da dificuldade da descida (set_difficulty).
var base_health := 3
var base_damage := 1.0
var base_backstab := 1.0
var state := State.IDLE
var target: Explorer

## O tamanho do modelo e do corpo (o rei é maior).
var model_scale := MODEL_SCALE
var body_radius := 0.32
var body_height := 1.5

var _model: Node3D
var _animation: AnimationPlayer
var _timer := 0.0
var _cooldown := 0.0
var _hit_pending := false
var _last_seen := Vector3.ZERO
var _knock := Vector3.ZERO
var _flash := 0.0
var _flash_material: StandardMaterial3D
var _dodge_velocity := Vector3.ZERO
var _dodge_cooldown := 0.0
## Chance de esquivar (de EnemyStats) e o sorteio dela; os testes trocam a
## semente ou a chance.
var dodge_chance := 0.0
var rng := RandomNumberGenerator.new()
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func setup(p_kind: String, p_target: Explorer) -> SkeletonEnemy:
	kind = p_kind if EnemyStats.KINDS.has(p_kind) else "minion"
	var stats := EnemyStats.of(kind)
	base_health = int(stats["health"])
	base_damage = float(stats["damage"])
	base_backstab = float(stats.get("backstab", stats["damage"]))
	max_health = base_health
	health = max_health
	speed = float(stats["speed"])
	ranged = bool(stats.get("ranged", false))
	arrow = bool(stats.get("arrow", false))
	shot_interval = float(stats.get("interval", CAST_INTERVAL))
	shot_range = ARROW_RANGE if arrow else CAST_RANGE
	invisible = bool(stats.get("invisible", false))
	summons = bool(stats.get("summons", false))
	dodge_chance = EnemyStats.dodge_chance(kind)
	set_difficulty(1.0)
	target = p_target
	return self


## A dificuldade da descida multiplica a vida (para cima) e o dano (para
## baixo, nunca menos de 1). Quem já levou golpes continua com o mesmo dano
## sofrido, e ninguém morre só porque a dificuldade mudou.
func set_difficulty(difficulty: float) -> void:
	var new_max := ceili(float(base_health) * difficulty)
	health = maxi(health + new_max - max_health, 1)
	max_health = new_max
	damage = EnemyStats.scaled_damage(base_damage, difficulty)
	backstab_damage = EnemyStats.scaled_damage(base_backstab, difficulty)


## Agacha atrás da pedra `rock`, olhando para `watch` (a porta da sala), e
## nota o explorador a menos de `notice` metros.
func hide_behind(rock: CollisionObject3D, watch: Vector3, notice := EnemyStats.HIDDEN_NOTICE) -> void:
	hidden = true
	cover = rock
	notice_radius = notice
	var to_watch := watch - position
	rotation.y = atan2(to_watch.x, to_watch.z)


func _ready() -> void:
	name = "Skeleton_%s" % kind
	add_to_group(GROUP)
	var creature: Dictionary = CREATURES.get(kind, {})
	var capsule := CapsuleShape3D.new()
	body_radius = float(creature.get("radius", body_radius))
	capsule.radius = body_radius
	capsule.height = maxf(body_height, capsule.radius * 2.0)
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = capsule.height * 0.5
	add_child(collider)
	var scene := load(String(MODELS[kind])) as PackedScene
	_model = scene.instantiate() as Node3D if scene != null else Node3D.new()
	add_child(_model)
	_model.visible = not invisible
	if not creature.is_empty():
		_model.scale = Vector3.ONE * float(creature["scale"])
		_animation = _creature_animations(_model)
		_dress_spider()
	else:
		_dress_rig()
	_play("hide" if hidden else "idle")
	_flash_material = StandardMaterial3D.new()
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_material.albedo_color = Color(1.0, 0.95, 0.85, 0.0)


## Esqueletos e aventureiros: o rig médio do KayKit, a espada na mão (menos
## no mago) e as animações compartilhadas.
func _dress_rig() -> void:
	_model.scale = Vector3.ONE * model_scale
	# Os esqueletos chamam o rig de "Rig"; as animações procuram "Rig_Medium"
	# (os ossos são os mesmos dos aventureiros).
	var rig := _model.get_node_or_null("Rig")
	if rig != null:
		rig.name = "Rig_Medium"
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty() and (not ranged or arrow):
		var hand := BoneAttachment3D.new()
		hand.bone_name = "handslot.l" if arrow else "handslot.r"
		(skeletons[0] as Skeleton3D).add_child(hand)
		var held := make_bow() if arrow else ToolModels.sword(ToolData.Look.OLD, Color("8d8577"))
		held.scale = Vector3.ONE / model_scale * (SkeletonKing.SWORD_SIZE if kind == SkeletonKing.KIND else 0.85)
		hand.add_child(held)
	if kind == "ranger":
		_tint_parts(RANGER_PARTS, RANGER_TINT)
	elif CULTISTS.has(kind) and not skeletons.is_empty():
		_dress_cultist(skeletons[0] as Skeleton3D)
	elif kind == "royal_guard":
		_tint_parts(["Skeleton_Warrior_Cloak", "Skeleton_Warrior_Helmet"], ROYAL_TINT)
	elif kind == "royal_mage":
		_tint_parts(["Skeleton_Mage_Body", "Skeleton_Mage_Hat"], ROYAL_TINT)
	_animation = RigAnimations.attach(_model, _clips(), _looping())


## Os clipes de animação e os que repetem (o rei tem os dele).
func _clips() -> Dictionary:
	return ANIMATIONS


func _looping() -> Array[String]:
	return LOOPING


## Tinge as malhas `parts` do modelo (a textura vezes `tint`).
func _tint_parts(parts: Array[String], tint: Color) -> void:
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not parts.has(String(mesh.name)) or mesh.mesh == null:
			continue
		for surface in range(mesh.mesh.get_surface_count()):
			var source := mesh.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var material := source.duplicate() as StandardMaterial3D
			material.albedo_color = source.albedo_color * tint
			mesh.set_surface_override_material(surface, material)


## Tira a cor da roupa do cultista (fica só o claro e escuro da textura, em
## tons de vinho) e põe dois olhos que brilham.
func _dress_cultist(skeleton: Skeleton3D) -> void:
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or mesh.skin == null:
			continue
		for surface in range(mesh.mesh.get_surface_count()):
			var source := mesh.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var material := ShaderMaterial.new()
			material.shader = CULT_SHADER
			material.set_shader_parameter("albedo_texture", source.albedo_texture)
			material.set_shader_parameter("robe", CULT_ROBE)
			mesh.set_surface_override_material(surface, material)
	var head := BoneAttachment3D.new()
	head.name = "Eyes"
	head.bone_name = "head"
	skeleton.add_child(head)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = CULT_GLOW
	glow.emission_enabled = true
	glow.emission = CULT_GLOW
	glow.emission_energy_multiplier = 3.0
	for spot: Vector3 in CULT_EYES[kind]:
		var ball := SphereMesh.new()
		ball.radius = 0.055
		ball.height = 0.11
		var eye := MeshInstance3D.new()
		eye.mesh = ball
		eye.material_override = glow
		eye.position = spot
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(eye)


## Um arco de caixas: o corpo curvo em três pedaços de madeira e a corda.
## Fica de pé, com o meio na origem (onde a mão segura).
static func make_bow() -> Node3D:
	var bow := Node3D.new()
	bow.name = "Bow"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("6b4423")
	wood.roughness = 0.8
	var string_material := StandardMaterial3D.new()
	string_material.albedo_color = Color("e8dfc8")
	# [tamanho, posição, inclinação em z]
	var parts := [
		[Vector3(0.045, 0.2, 0.045), Vector3(0.0, 0.0, 0.0), 0.0],
		[Vector3(0.04, 0.28, 0.04), Vector3(-0.045, 0.22, 0.0), 0.35],
		[Vector3(0.04, 0.28, 0.04), Vector3(-0.045, -0.22, 0.0), -0.35],
	]
	for part in parts:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.position = part[1]
		piece.rotation.z = part[2]
		piece.material_override = wood
		bow.add_child(piece)
	var cord := BoxMesh.new()
	cord.size = Vector3(0.01, 0.68, 0.01)
	var string_piece := MeshInstance3D.new()
	string_piece.mesh = cord
	string_piece.position = Vector3(-0.1, 0.0, 0.0)
	string_piece.material_override = string_material
	bow.add_child(string_piece)
	return bow


## A aranha: a textura brilha um pouco sozinha (senão some no escuro das
## salas) e ganha olhos vermelhos que brilham, presos no osso do tórax para
## acompanhar as animações.
func _dress_spider() -> void:
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for surface in range(mesh.mesh.get_surface_count()):
			var source := mesh.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var material := source.duplicate() as StandardMaterial3D
			material.emission_enabled = true
			material.emission = Color.WHITE
			material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			material.emission_texture = source.albedo_texture
			material.emission_energy_multiplier = SPIDER_SELF_LIGHT
			mesh.set_surface_override_material(surface, material)
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var skeleton := skeletons[0] as Skeleton3D
	var bone := skeleton.find_bone("thorax")
	if bone < 0:
		return
	var holder := BoneAttachment3D.new()
	holder.name = "Eyes"
	holder.bone_name = "thorax"
	skeleton.add_child(holder)
	# De espaço do modelo para o do osso, na pose de descanso.
	var model_to_skeleton := skeleton.global_transform.affine_inverse() * _model.global_transform
	var to_bone := skeleton.get_bone_global_rest(bone).affine_inverse() * model_to_skeleton
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ff2a1a")
	glow.emission_enabled = true
	glow.emission = Color("ff2a1a")
	glow.emission_energy_multiplier = 4.0
	for spot in SPIDER_EYES:
		var mesh := SphereMesh.new()
		mesh.radius = 0.24 if spot.y < 3.1 else 0.16
		mesh.height = mesh.radius * 2.0
		var eye := MeshInstance3D.new()
		eye.mesh = mesh
		eye.material_override = glow
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# A esfera está em unidades do modelo; o osso já carrega a escala.
		eye.transform = Transform3D(Basis.IDENTITY.scaled(model_to_skeleton.basis.get_scale()), to_bone * spot)
		holder.add_child(eye)


## Um bicho (a aranha): usa o AnimationPlayer que vem no modelo, com os
## clipes dele copiados com os nomes do jogo.
func _creature_animations(model: Node3D) -> AnimationPlayer:
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		return null
	var player := players[0] as AnimationPlayer
	var library := player.get_animation_library("")
	for key: String in CREATURE_ANIMATIONS:
		var source_name := String(CREATURE_ANIMATIONS[key])
		if not player.has_animation(source_name):
			continue
		var animation := player.get_animation(source_name).duplicate() as Animation
		animation.loop_mode = Animation.LOOP_LINEAR if LOOPING.has(key) else Animation.LOOP_NONE
		library.add_animation(key, animation)
	return player


func is_alive() -> bool:
	return state != State.DEAD


## A que velocidade ele vive agora (1; menos quando está gelado), e quanto o
## gelo o segura.
var pace := 1.0
var chilled_pace := 0.35
var _ailments: Ailments


func _ail() -> Ailments:
	if _ailments == null:
		_ailments = Ailments.new(self)
		add_child(_ailments)
	return _ailments


## Pega fogo: perde 1 de vida `ticks` vezes.
func ignite(ticks: int) -> void:
	if is_alive():
		_ail().ignite(ticks)


## Fica gelado, lento, por este tempo.
func chill(seconds: float) -> void:
	if is_alive():
		_ail().chill(seconds)


## Perde vida sem levar um golpe (o fogo): não para o que fazia.
func sear(amount: int) -> void:
	if state == State.DEAD:
		return
	health -= amount
	reveal()
	_flash = 0.1
	if health <= 0:
		_die()
	else:
		_alert()


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_dodge_cooldown = maxf(_dodge_cooldown - delta, 0.0)
	if state != State.IDLE:
		_summon_wait = maxf(_summon_wait - delta, 0.0)
	_knock = _knock.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * delta))
	_update_flash(delta)
	delta *= pace
	if _animation != null:
		_animation.speed_scale = pace
	var wanted := Vector3.ZERO
	match state:
		State.DEAD:
			velocity.x = _knock.x
			velocity.z = _knock.z
		State.HURT:
			_timer -= delta
			if _timer <= 0.0:
				state = State.CHASE
		State.RISE:
			_timer -= delta
			if _timer <= 0.0:
				state = State.IDLE
				_alert()
		State.DODGE:
			_timer -= delta
			wanted = _dodge_velocity
			if _timer <= 0.0:
				state = State.CHASE
				if not invisible:
					GameFeel.dust(get_parent(), global_position, _dodge_velocity.normalized(), 0.7)
					GameFeel.squash(_model, GameFeel.config.squash_enemy * 0.5)
		State.ATTACK:
			_face(target.global_position, delta)
			_timer -= delta
			if _summoning:
				if _hit_pending and _timer <= SUMMON_TIME - SUMMON_WINDUP:
					_hit_pending = false
					summoned.emit(self)
			elif _hit_pending and ranged and _timer <= CAST_TIME - CAST_WINDUP:
				_hit_pending = false
				_cast_bolt()
			elif _hit_pending and not ranged and _timer <= ATTACK_TIME - WINDUP:
				_hit_pending = false
				_strike()
			if _timer <= 0.0:
				state = State.CHASE
		State.IDLE:
			if (_notices_from_hiding() if hidden else _sees_target(SIGHT)):
				_alert()
		State.CHASE:
			wanted = _chase(delta)
	if state != State.DEAD:
		velocity.x = wanted.x * pace + _knock.x
		velocity.z = wanted.z * pace + _knock.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	if state == State.IDLE:
		_play("hide" if hidden else "idle")
	elif state == State.CHASE:
		_play("run" if wanted.length() > speed * 0.6 else ("walk" if wanted.length() > 0.1 else "idle"))


## Viu o explorador (ou levou um golpe dele): passa a persegui-lo.
func _alert() -> void:
	if state == State.DEAD or target == null:
		return
	hidden = false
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
	if ranged and sees and to_target.length() <= shot_range:
		return _keep_casting(to_target, delta)
	var behind := _is_behind(to_target)
	if invisible and sees:
		_stalk += delta
	var sneaking := invisible and sees and not behind and _stalk < EnemyStats.STALK_TIME
	if sees and to_target.length() <= ATTACK_REACH and not sneaking:
		_face(target.global_position, delta)
		if _cooldown <= 0.0:
			_start_attack()
		return Vector3.ZERO
	if sneaking:
		var step := _sneak_point() - global_position
		step.y = 0.0
		if step.length() > 0.1:
			var sneak_direction := (step.normalized() + _separation()).normalized()
			_face(global_position + sneak_direction, delta)
			return sneak_direction * speed
		_face(target.global_position, delta)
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
	direction = _around_shelf(direction)
	var pace := speed if to_goal.length() > 3.0 else speed * 0.7
	return direction * pace


## Encostado numa estante caída no caminho: anda ao longo dela até a ponta
## mais perto, em vez de empurrar.
func _around_shelf(direction: Vector3) -> Vector3:
	for index in range(get_slide_collision_count()):
		var collision := get_slide_collision(index)
		var body := collision.get_collider() as Node3D
		if body == null or not body.is_in_group(LibraryDressing.SHELF_GROUP):
			continue
		var normal := collision.get_normal()
		normal.y = 0.0
		if normal.length() < 0.1 or direction.dot(normal.normalized()) > -0.1:
			continue
		var along := body.global_transform.basis.x.normalized()
		var side := (global_position - body.global_position).dot(along)
		# Um pouco para fora, para não ficar raspando nela.
		return (along * (1.0 if side >= 0.0 else -1.0) + normal.normalized() * 0.15).normalized()
	return direction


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


## Escondido, só nota o explorador bem perto, e a própria pedra não tapa
## (as paredes, sim).
func _notices_from_hiding() -> bool:
	if target == null or not target.is_alive() or not is_inside_tree():
		return false
	var from := global_position + Vector3(0.0, 1.0, 0.0)
	var to := target.global_position + Vector3(0.0, 1.0, 0.0)
	if from.distance_to(to) > notice_radius:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to, DungeonTavern.WALL_LAYER)
	if cover != null and is_instance_valid(cover):
		query.exclude = [cover.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## O mago vendo o explorador de perto o bastante: vira para ele, recua se
## ele chega perto demais e lança quando o tempo deixa.
func _keep_casting(to_target: Vector3, delta: float) -> Vector3:
	_face(target.global_position, delta)
	if summons and _summon_wait <= 0.0 and can_summon.is_valid() and can_summon.call():
		state = State.ATTACK
		_summoning = true
		_timer = SUMMON_TIME
		_hit_pending = true
		_summon_wait = EnemyStats.SUMMON_INTERVAL
		_play("summon", 2.3)
		return Vector3.ZERO
	if _cooldown <= 0.0:
		state = State.ATTACK
		_summoning = false
		_timer = CAST_TIME
		_hit_pending = true
		_cooldown = shot_interval
		_play("draw" if arrow else "cast", 1.4 if arrow else 1.0)
		return Vector3.ZERO
	if to_target.length() < KEEP_AWAY:
		var away := (-to_target.normalized() + _separation()).normalized()
		return away * speed * 0.6
	return Vector3.ZERO


## Surge do chão (o invocado): fica parado até acabar de sair.
func rise() -> void:
	state = State.RISE
	_timer = RISE_TIME
	_play("rise", 2.4)


## Vira poeira sem levar golpe (o invocado, quando o invocador morre).
func crumble() -> void:
	if state != State.DEAD:
		_die()


func _cast_bolt() -> void:
	if target == null or not target.is_alive():
		return
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	if arrow:
		_play("release")
	cast.emit(self, global_position + forward * 0.5, to_target if to_target.length() > 0.01 else forward)


## O explorador de costas para o esqueleto (`to_target` vai do esqueleto até
## ele).
func _is_behind(to_target: Vector3) -> bool:
	return to_target.length() > 0.01 and target.facing().dot(to_target.normalized()) > BACKSTAB_COS


## Invisível, para onde ir para chegar às costas do explorador: atrás dele,
## ou primeiro do lado, para não passar pela frente.
func _sneak_point() -> Vector3:
	var facing := target.facing()
	var from_target := global_position - target.global_position
	from_target.y = 0.0
	if facing.dot(from_target.normalized()) > -0.2:
		var side := Vector3(-facing.z, 0.0, facing.x)
		if side.dot(from_target) < 0.0:
			side = -side
		return target.global_position + side * 1.8 - facing * 0.6
	return target.global_position - facing * (ATTACK_REACH * 0.8)


## O invisível aparece (no começo do golpe, ou quando leva um).
func reveal() -> void:
	if not invisible:
		return
	invisible = false
	if _model != null:
		_model.visible = true
	var parent := get_parent() as Node3D
	if parent != null and is_inside_tree():
		DustCloud.spawn(parent, global_position + Vector3(0.0, 0.3, 0.0))


func _start_attack() -> void:
	reveal()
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
	target.take_hit(strike_damage(), to_target.normalized() if distance > 0.01 else forward)


## O dano do golpe agora: pelas costas do explorador (ele olhando para longe
## do esqueleto), o de backstab; de frente ou de lado, o normal. O escudo só
## segura golpes de frente, então não segura o backstab.
func strike_damage() -> int:
	if target == null:
		return damage
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	if _is_behind(to_target):
		return backstab_damage
	return damage


## O explorador começou um golpe que pega este mob (`from` é onde ele está).
## Só quem está correndo atrás dele (nem atacando, nem zonzo de um golpe,
## nem escondido) e não esquivou há pouco tenta; aí a chance decide. Pula
## para um lado (o outro se houver parede) ou, sem lugar dos lados, para
## trás. Devolve se esquivou.
func try_dodge(from: Vector3) -> bool:
	if state != State.CHASE or _dodge_cooldown > 0.0 or dodge_chance <= 0.0:
		return false
	if rng.randf() >= dodge_chance:
		return false
	var away := global_position - from
	away.y = 0.0
	if away.length_squared() < 0.0001:
		away = -Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	away = away.normalized()
	var side := Vector3(away.z, 0.0, -away.x)
	if rng.randf() < 0.5:
		side = -side
	for direction: Vector3 in [side, -side, away]:
		if _clear_toward(direction * DODGE_DISTANCE):
			_dodge(direction, from)
			return true
	return false


## Nada de parede (nem pedra) entre o mob e `offset` mais adiante.
func _clear_toward(offset: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var from := global_position + Vector3(0.0, 0.6, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, from + offset * 1.2, DungeonTavern.WALL_LAYER)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _dodge(direction: Vector3, attacker: Vector3) -> void:
	state = State.DODGE
	_timer = DODGE_TIME
	_dodge_cooldown = EnemyStats.DODGE_COOLDOWN
	Sfx.play_at("esquiva", global_position, 2.0)
	_dodge_velocity = direction * (DODGE_DISTANCE / DODGE_TIME)
	_knock = Vector3.ZERO
	# Encara quem golpeia, para o pulo de lado sair de lado.
	var to_attacker := attacker - global_position
	if Vector2(to_attacker.x, to_attacker.z).length_squared() > 0.0001:
		rotation.y = atan2(to_attacker.x, to_attacker.z)
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	var left := Vector3(forward.z, 0.0, -forward.x)
	if direction.dot(forward) < -0.5:
		_play("dodge_back", 1.6)
	else:
		_play("dodge_left" if direction.dot(left) > 0.0 else "dodge_right", 1.6)
	# Invisível, esquiva sem levantar poeira (não se entrega).
	var parent := get_parent() as Node3D
	if parent != null and not invisible:
		DustCloud.spawn(parent, global_position + Vector3(0.0, 0.1, 0.0))


## Está no meio de uma esquiva (o golpe passa por ele sem pegar).
func is_dodging() -> bool:
	return state == State.DODGE


## Levou um golpe: perde vida, é empurrado (`knock` vezes o da espada) e para o
## que fazia.
func take_hit(amount: int, direction: Vector3, knock := 1.0) -> bool:
	if state == State.DEAD or state == State.DODGE:
		return false
	health -= amount
	reveal()
	_knock = direction * KNOCKBACK * knock
	_react(amount, direction, knock)
	_flash = 0.15
	_hit_pending = false
	if health <= 0:
		_die()
		return true
	_alert()
	state = State.HURT
	_timer = HURT_TIME
	_cooldown = maxf(_cooldown, 0.4)
	_play("hit", 1.4)
	return true


## Achata, solta lascas e avisa quem ouve `hit_taken` (a câmera e a parada).
func _react(amount: int, direction: Vector3, knock: float) -> void:
	var strength := GameFeel.force(amount, knock)
	GameFeel.squash(_model, GameFeel.config.squash_enemy * lerpf(0.45, 1.0, strength))
	GameFeel.burst(get_parent(), global_position + Vector3(0.0, body_height * 0.6, 0.0), direction, 1.0 if health <= 0 else strength, GameFeel.BONE)
	hit_taken.emit(self, amount, knock, direction)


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
	_flash = maxf(_flash - delta, 0.0)
	# Branco num golpe; azulado enquanto está gelado.
	var tint := Color(1.0, 0.95, 0.85, 0.7) if _flash > 0.0 else (FROST if pace < 1.0 else Color(1.0, 0.95, 0.85, 0.0))
	if tint == _flash_material.albedo_color:
		return
	_flash_material.albedo_color = tint
	for mesh in _model.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = _flash_material if tint.a > 0.0 else null


## A cor por cima de quem está gelado.
const FROST := Color(0.45, 0.8, 1.0, 0.42)


func _play(clip_name: String, play_speed := 1.0) -> void:
	if _animation == null or not _animation.has_animation(clip_name):
		return
	if _animation.current_animation == clip_name and clip_name != "attack" and clip_name != "hit" and not clip_name.begins_with("dodge"):
		return
	_animation.play(clip_name, 0.12, play_speed)
