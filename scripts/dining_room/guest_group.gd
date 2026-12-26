class_name GuestGroup
extends RefCounted
## Um grupo de clientes, da fila até sair do restaurante. Guarda o perfil,
## a paciência e os personagens 3D que representam o grupo.
##
## O perfil vem do modelo: Bárbaro e Ranger são barulhentos e têm pressa;
## Mago e Ladino (com ou sem capuz) são silenciosos e tranquilos. Todos do
## grupo são do mesmo perfil, e cada um mantém o modelo da fila até a mesa.

enum State { ARRIVING, IN_QUEUE, AT_TABLE, GONE }

const PROFILE_HURRIED := "Com pressa"
const PROFILE_RELAXED := "Tranquilo"
## Os modelos de cliente de cada perfil (em CHARACTER_DIR).
const CHARACTER_DIR := "res://assets/kaykit_customers/characters/"
const MODELS_BY_PROFILE := {
	PROFILE_HURRIED: ["Barbarian.glb", "Ranger.glb"],
	PROFILE_RELAXED: ["Mage.glb", "Rogue.glb", "Rogue_Hooded.glb"],
}
## Seguindo o garçom até a mesa: a que distância o grupo anda atrás dele e
## quão rápido alcança.
const FOLLOW_DISTANCE := 1.3
const FOLLOW_SPEED := 4.5
const HURRIED_PATIENCE := 22.0
const RELAXED_PATIENCE := 34.0
## Quanto de paciência o grupo gasta por segundo de espera, na fila e na mesa.
const PATIENCE_DRAIN := 0.5
const CHARACTER_SCALE := Vector3(0.55, 0.55, 0.55)
## Fração da conta que vira gorjeta quando o grupo não perdeu paciência nenhuma.
const MAX_TIP := 0.3
const QUEUE_MEMBER_SPACING := 0.45
## Altura do balão da fila sobre o grupo.
const MARKER_HEIGHT := 1.55
## A animação de sentar foi feita para o personagem em tamanho real; com ele
## encolhido, o quadril fica abaixo do assento da cadeira (a 0,5 do chão).
## Por isso o cliente sentado sobe até o assento.
const SEATED_HEIGHT := 0.16
## Distância do centro da mesa até o cliente sentado. A animação joga o
## quadril para trás, então ele fica um pouco à frente da cadeira (a 1,05),
## para o quadril cair no meio do assento.
const SEAT_DISTANCE := 0.9
## Lugares à mesa, na ordem em que são ocupados: posição em relação ao
## centro da mesa e para onde o cliente fica virado (igual à cadeira).
const SEATS := [
	{"position": Vector3(0.0, SEATED_HEIGHT, SEAT_DISTANCE), "rotation": PI},
	{"position": Vector3(0.0, SEATED_HEIGHT, -SEAT_DISTANCE), "rotation": 0.0},
	{"position": Vector3(-SEAT_DISTANCE, SEATED_HEIGHT, 0.0), "rotation": PI * 0.5},
	{"position": Vector3(SEAT_DISTANCE, SEATED_HEIGHT, 0.0), "rotation": -PI * 0.5},
]
const TRANSITIONS := {
	State.ARRIVING: [State.IN_QUEUE],
	State.IN_QUEUE: [State.AT_TABLE, State.GONE],
	State.AT_TABLE: [State.GONE],
	State.GONE: [],
}

var id: int
var profile: String
var size: int
var patience: float
## Paciência no começo da espera atual; serve de régua para a gorjeta.
var max_patience: float
## Quanto da paciência normal ele traz (menos num restaurante famoso; Reputation.FAME).
var patience_scale := 1.0
var state: State = State.ARRIVING
## A paciência (0 a 1) que sobrou ao fim de cada etapa já vencida: a fila, o
## pedido e a comida. A média vira a nota do grupo (Reputation.group_score).
var stage_patience: Array[float] = []
var visual: Node3D
## O crítico gastronômico: a nota dele vale por várias.
var critic := false

## O modelo de cada pessoa do grupo, sorteado uma vez ao chegar.
var member_paths: Array[String] = []
var _animations: Dictionary
var _members: Array[Dictionary] = []


func _init(p_id: int, p_profile: String, p_size: int, character_paths: Array[String], animations: Dictionary, p_patience_scale := 1.0) -> void:
	patience_scale = p_patience_scale
	id = p_id
	profile = p_profile
	size = p_size
	_reset_patience(0.0)
	for _index in range(size):
		if not character_paths.is_empty():
			member_paths.append(character_paths[randi_range(0, character_paths.size() - 1)])
	_animations = animations


## Os caminhos dos modelos de um perfil.
static func models_for(p_profile: String) -> Array[String]:
	var paths: Array[String] = []
	for file_name in MODELS_BY_PROFILE.get(p_profile, []):
		paths.append(CHARACTER_DIR + String(file_name))
	return paths


## Se o grupo faz barulho (e incomoda os silenciosos das mesas ao lado).
func is_noisy() -> bool:
	return profile == PROFILE_HURRIED


static func patience_for_profile(p_profile: String) -> float:
	return HURRIED_PATIENCE if p_profile == PROFILE_HURRIED else RELAXED_PATIENCE


## Cria os personagens em pé, prontos para a fila.
func enter_queue(parent: Node3D) -> void:
	_change_state(State.IN_QUEUE)
	_create_visual(parent, Vector3.ZERO, false)


func place_at(position: Vector3) -> void:
	if visual != null and is_instance_valid(visual):
		visual.position = position
		# Quem volta de seguir o garçom fica de novo virado para a porta.
		visual.rotation.y = 0.0


## Gasta paciência. Devolve true quando ela acaba.
func consume_patience(delta: float) -> bool:
	patience -= delta * PATIENCE_DRAIN
	return patience <= 0.0


## Anda atrás do garçom (`leader`), a FOLLOW_DISTANCE dele, como quem é
## levado até a mesa. Os clientes andam em coluna, virados para onde vão.
func follow(leader: Vector3, delta: float) -> void:
	if not _has_visual():
		return
	var offset := visual.global_position - leader
	offset.y = 0.0
	if offset.length() < 0.01:
		offset = Vector3(0.0, 0.0, FOLLOW_DISTANCE)
	var goal := leader + offset.normalized() * FOLLOW_DISTANCE
	goal.y = visual.global_position.y
	var step := goal - visual.global_position
	var moving := step.length() > 0.05
	visual.global_position += step * minf(FOLLOW_SPEED * delta, 1.0)
	if moving:
		visual.rotation.y = lerp_angle(visual.rotation.y, atan2(step.x, step.z) - PI, minf(10.0 * delta, 1.0))
	play_animation("Walking_A" if moving else "Idle_A")


## Troca os personagens da fila por personagens sentados à mesa e
## recomeça a paciência para esperar o pedido.
func sit_at(parent: Node3D, table_position: Vector3, table_yaw := 0.0) -> void:
	_change_state(State.AT_TABLE)
	_remove_visual()
	finish_stage()
	_reset_patience(0.0)
	_create_visual(parent, table_position, true)
	visual.rotation.y = table_yaw


## Depois de pedir, o grupo espera a comida com a paciência cheia, mais
## um tempo extra para pratos demorados.
func wait_for_food(prep_time: float) -> void:
	finish_stage()
	_reset_patience(prep_time)


## Guarda quanto de paciência sobrou na etapa que acabou.
func finish_stage() -> void:
	stage_patience.append(patience_fraction())


## A média da paciência que sobrou nas etapas vencidas (1 se nenhuma).
func average_patience() -> float:
	if stage_patience.is_empty():
		return 1.0
	var total := 0.0
	for value in stage_patience:
		total += value
	return total / float(stage_patience.size())


## Ponto do mundo onde fica a ponta do balão sobre o grupo; null sem personagens.
func marker_position() -> Variant:
	if not _has_visual():
		return null
	return visual.global_position + Vector3(0.0, MARKER_HEIGHT, 0.0)


func patience_fraction() -> float:
	if max_patience <= 0.0:
		return 0.0
	return clampf(patience / max_patience, 0.0, 1.0)


## Gorjeta proporcional à paciência que sobrou: servir rápido rende até
## MAX_TIP da conta; servir no limite não rende nada.
func calculate_tip(bill: int) -> int:
	return roundi(float(bill) * MAX_TIP * patience_fraction())


## Devolve uma fração da paciência cheia, sem passar dela (uma cerveja enquanto espera).
func restore_patience(fraction: float) -> void:
	patience = minf(patience + max_patience * fraction, max_patience)


## Trouxeram a coisa errada: perde uma fração da paciência cheia e balança o corpo,
## dizendo que não. Se ela acabar, ele vai embora como qualquer um que desiste.
func refuse(fraction: float) -> void:
	patience = maxf(patience - max_patience * fraction, 0.0)
	if not _has_visual():
		return
	for member in _members:
		var character: Node3D = member["character"]
		var yaw := character.rotation.y
		var tween := character.create_tween()
		for side: float in [0.4, -0.4, 0.3, -0.3, 0.0]:
			tween.tween_property(character, "rotation:y", yaw + side, 0.1)


func _reset_patience(extra: float) -> void:
	max_patience = patience_for_profile(profile) * patience_scale + extra
	patience = max_patience


## Tira o grupo da cena. Com poeira, cada cliente some numa nuvenzinha de
## poeira; é assim que sai quem perdeu a paciência, na fila ou na mesa.
func leave(with_dust := false) -> void:
	_change_state(State.GONE)
	if with_dust and _has_visual():
		var parent := visual.get_parent() as Node3D
		for member in _members:
			var character: Node3D = member["character"]
			if parent != null and is_instance_valid(character):
				DustCloud.spawn(parent, character.global_position)
	_remove_visual()


func play_animation(animation_name: String) -> void:
	if not _has_visual():
		return
	for member in _members:
		_play_member_animation(member, animation_name)


## Durante a refeição, cada cliente faz um gesto de vez em quando.
func animate_meal(delta: float) -> void:
	if not _has_visual():
		return
	for member in _members:
		member["eat_timer"] = float(member["eat_timer"]) - delta
		if float(member["eat_timer"]) <= 0.0:
			var animation_player: AnimationPlayer = member["animation_player"]
			if animation_player.has_animation("Interact"):
				animation_player.play("Interact")
				animation_player.queue("Sit_Chair_Idle")
			member["eat_timer"] = randf_range(2.0, 4.0)


func _create_visual(parent: Node3D, position: Vector3, seated: bool) -> void:
	visual = Node3D.new()
	visual.name = "GuestGroup"
	visual.position = position
	parent.add_child(visual)
	_members = []
	for member_index in range(size):
		if member_index >= member_paths.size():
			continue
		var path := member_paths[member_index]
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("Could not load customer character: " + path)
			continue
		var character := scene.instantiate() as Node3D
		# Os esqueletos do KayKit chamam o rig de "Rig"; as animações procuram
		# "Rig_Medium", como nos aventureiros. O esqueleto de ossos é o mesmo.
		var rig := character.get_node_or_null("Rig")
		if rig != null:
			rig.name = "Rig_Medium"
		character.name = "Customer_%02d" % member_index
		character.scale = CHARACTER_SCALE
		CharacterLook.polish(character)
		if seated:
			var seat: Dictionary = SEATS[member_index % SEATS.size()]
			character.position = seat["position"]
			character.rotation.y = seat["rotation"]
		else:
			# Na fila o grupo fica em coluna, um atrás do outro, virado para a
			# frente da fila (para baixo na tela, onde fica a porta).
			var z_offset := (float(member_index) - (float(size) - 1.0) * 0.5) * QUEUE_MEMBER_SPACING
			character.position = Vector3(0.0, 0.0, z_offset)
			character.rotation.y = PI
		visual.add_child(character)
		var animation_player := AnimationPlayer.new()
		animation_player.name = "CustomerAnimationPlayer"
		animation_player.root_node = NodePath("..")
		var library := AnimationLibrary.new()
		for animation_name in _animations:
			library.add_animation(String(animation_name), _animations[animation_name])
		animation_player.add_animation_library("", library)
		character.add_child(animation_player)
		var member := {"character": character, "animation_player": animation_player, "eat_timer": randf_range(0.8, 2.5)}
		_members.append(member)
		_play_member_animation(member, "Sit_Chair_Down" if seated else "Idle_A")


func _remove_visual() -> void:
	if _has_visual():
		visual.queue_free()
	visual = null
	_members = []


func _has_visual() -> bool:
	return visual != null and is_instance_valid(visual)


func _play_member_animation(member: Dictionary, animation_name: String) -> void:
	var animation_player: AnimationPlayer = member["animation_player"]
	if animation_player.has_animation(animation_name):
		animation_player.play(animation_name)


func _change_state(new_state: State) -> void:
	if new_state not in TRANSITIONS[state]:
		push_error("Grupo %d: transição inválida %s -> %s" % [
			id, State.keys()[state], State.keys()[new_state]
		])
		return
	state = new_state
