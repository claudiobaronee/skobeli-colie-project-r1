class_name GuestGroup
extends RefCounted
## Um grupo de clientes, da fila até sair do restaurante. Guarda o perfil,
## a paciência e os personagens 3D que representam o grupo.

enum State { ARRIVING, IN_QUEUE, AT_TABLE, GONE }

const PROFILE_HURRIED := "Com pressa"
const PROFILE_RELAXED := "Tranquilo"
const HURRIED_PATIENCE := 22.0
const RELAXED_PATIENCE := 34.0
const CHARACTER_SCALE := Vector3(0.55, 0.55, 0.55)
## Fração da conta que vira gorjeta quando o grupo não perdeu paciência nenhuma.
const MAX_TIP := 0.3
const QUEUE_MEMBER_SPACING := 0.45
## Marcador sobre o grupo na fila: número, segundos de paciência e uma barra.
const MARKER_HEIGHT := 1.55
const BAR_WIDTH := 1.0
const PATIENCE_FULL_COLOR := Color("7ee08a")
const PATIENCE_MID_COLOR := Color("ffd166")
const PATIENCE_LOW_COLOR := Color("ff6a5c")
const HIGHLIGHT_COLOR := Color("fff8e9")
## Lugares à mesa, na ordem em que são ocupados: posição em relação ao
## centro da mesa e para onde o cliente fica virado (igual à cadeira).
const SEATS := [
	{"position": Vector3(0.0, 0.0, 1.04), "rotation": PI},
	{"position": Vector3(0.0, 0.0, -1.04), "rotation": 0.0},
	{"position": Vector3(-1.04, 0.0, 0.0), "rotation": PI * 0.5},
	{"position": Vector3(1.04, 0.0, 0.0), "rotation": -PI * 0.5},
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
var state: State = State.ARRIVING
var visual: Node3D

var _character_paths: Array[String]
var _animations: Dictionary
var _members: Array[Dictionary] = []
var _queue_label: Label3D
var _queue_bar: MeshInstance3D
var _queue_bar_background: MeshInstance3D


func _init(p_id: int, p_profile: String, p_size: int, character_paths: Array[String], animations: Dictionary) -> void:
	id = p_id
	profile = p_profile
	size = p_size
	_reset_patience(0.0)
	_character_paths = character_paths
	_animations = animations


static func patience_for_profile(p_profile: String) -> float:
	return HURRIED_PATIENCE if p_profile == PROFILE_HURRIED else RELAXED_PATIENCE


## Cria os personagens em pé, prontos para a fila.
func enter_queue(parent: Node3D) -> void:
	_change_state(State.IN_QUEUE)
	_create_visual(parent, Vector3.ZERO, false)


func place_at(position: Vector3) -> void:
	if visual != null and is_instance_valid(visual):
		visual.position = position


## Gasta paciência. Devolve true quando ela acaba.
func consume_patience(delta: float) -> bool:
	patience -= delta
	return patience <= 0.0


## Troca os personagens da fila por personagens sentados à mesa e
## recomeça a paciência para esperar o pedido.
func sit_at(parent: Node3D, table_position: Vector3) -> void:
	_change_state(State.AT_TABLE)
	_remove_visual()
	_reset_patience(0.0)
	_create_visual(parent, table_position, true)


## Depois de pedir, o grupo espera a comida com a paciência cheia, mais
## um tempo extra para pratos demorados.
func wait_for_food(prep_time: float) -> void:
	_reset_patience(prep_time)


## Mostra sobre o grupo na fila sua posição, a paciência que resta e se é o
## grupo escolhido para sentar.
func show_waiting(position: int, highlighted: bool) -> void:
	if _queue_label == null or not is_instance_valid(_queue_label):
		return
	var fraction := patience_fraction()
	var color := patience_color(fraction)
	var text := "%d · %dp · %ds" % [position, size, ceili(maxf(patience, 0.0))]
	_queue_label.text = ("» %s «" % text) if highlighted else text
	_queue_label.modulate = color
	_queue_label.outline_modulate = HIGHLIGHT_COLOR if highlighted else Color(0.0, 0.0, 0.0, 0.85)
	_queue_label.outline_size = 14 if highlighted else 8
	_queue_bar.scale.x = maxf(fraction, 0.001)
	# A câmera olha o salão de frente, com a direita da tela no -X do mundo:
	# prender a barra no +X faz ela esvaziar da direita para a esquerda.
	_queue_bar.position.x = BAR_WIDTH * (1.0 - fraction) * 0.5
	(_queue_bar.material_override as StandardMaterial3D).albedo_color = color
	(_queue_bar_background.material_override as StandardMaterial3D).albedo_color = HIGHLIGHT_COLOR if highlighted else Color("1f2a2e")


## Verde com paciência sobrando, amarelo pela metade, vermelho no fim.
static func patience_color(fraction: float) -> Color:
	if fraction >= 0.5:
		return PATIENCE_MID_COLOR.lerp(PATIENCE_FULL_COLOR, (fraction - 0.5) / 0.5)
	return PATIENCE_LOW_COLOR.lerp(PATIENCE_MID_COLOR, fraction / 0.5)


func patience_fraction() -> float:
	if max_patience <= 0.0:
		return 0.0
	return clampf(patience / max_patience, 0.0, 1.0)


## Gorjeta proporcional à paciência que sobrou: servir rápido rende até
## MAX_TIP da conta; servir no limite não rende nada.
func calculate_tip(bill: int) -> int:
	return roundi(float(bill) * MAX_TIP * patience_fraction())


func _reset_patience(extra: float) -> void:
	max_patience = patience_for_profile(profile) + extra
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
		var path := _character_paths[randi_range(0, _character_paths.size() - 1)]
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("Could not load customer character: " + path)
			continue
		var character := scene.instantiate() as Node3D
		character.name = "Customer_%02d" % member_index
		character.scale = CHARACTER_SCALE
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
	if not seated:
		_create_queue_marker()


func _create_queue_marker() -> void:
	_queue_label = Label3D.new()
	_queue_label.name = "QueuePatience"
	_queue_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_queue_label.font_size = 40
	_queue_label.pixel_size = 0.006
	_queue_label.outline_size = 8
	_queue_label.no_depth_test = true
	_queue_label.position = Vector3(0.0, MARKER_HEIGHT + 0.2, 0.0)
	visual.add_child(_queue_label)
	_queue_bar_background = _create_bar(visual, Vector3(BAR_WIDTH + 0.08, 0.03, 0.2), Vector3(0.0, MARKER_HEIGHT, 0.0))
	_queue_bar = _create_bar(_queue_bar_background, Vector3(BAR_WIDTH, 0.04, 0.14), Vector3(0.0, 0.02, 0.0))
	show_waiting(0, false)


## Uma caixa achatada, sem sombra e sem luz, que lida bem de cima pela câmera.
func _create_bar(parent: Node3D, box_size: Vector3, position: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bar := MeshInstance3D.new()
	bar.mesh = mesh
	bar.material_override = material
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position = position
	parent.add_child(bar)
	return bar


func _remove_visual() -> void:
	if _has_visual():
		visual.queue_free()
	visual = null
	_members = []
	_queue_label = null
	_queue_bar = null
	_queue_bar_background = null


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
