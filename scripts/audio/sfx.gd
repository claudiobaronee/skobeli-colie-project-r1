class_name Sfx
extends Node
## Todos os sons do jogo, por nome: Sfx.play("moeda") toca
## `assets/audio/moeda.wav` (gerado por tools/gerar_sons.js). Trocar um som é
## trocar o arquivo; um nome sem arquivo só fica mudo.
##
## O nó se cria sozinho debaixo da raiz na primeira vez que alguém o usa e
## continua lá na troca de cena, para a música não cortar entre a taverna e a
## masmorra. São dois canais, Musica e Efeitos, com o volume do menu.

const DIR := "res://assets/audio/"
const MUSIC_BUS := &"Musica"
const EFFECTS_BUS := &"Efeitos"
## Os que se repetem sem parar até alguém mandar parar.
const LOOPED: Array[String] = ["musica_taverna", "musica_masmorra", "burburinho", "lavar", "encher", "esfregar"]
const VOICES := 14
const VOICES_3D := 10
## O mesmo som não toca duas vezes neste intervalo (vários itens de um baú).
const REPEAT_GAP_MS := 45
const SILENCE_DB := -60.0
const MUSIC_DB := -5.0
const FADE_TIME := 1.2

static var _instance: Sfx
static var _music_volume := 0.6
static var _effects_volume := 0.9

var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _voices_3d: Array[AudioStreamPlayer3D] = []
var _next_voice := 0
var _next_voice_3d := 0
var _last_played: Dictionary = {}
var _music: AudioStreamPlayer
var _music_name := ""
var _music_gain := 0.0
var _music_speed := 1.0
var _crowd: AudioStreamPlayer
var _crowd_level := 0.0
var _chore: AudioStreamPlayer


# --- O que o jogo chama -------------------------------------------------------

## Toca um som. `pitch` muda o tom; `spread` sorteia um pouco em volta dele,
## para o mesmo som não cansar.
static func play(sound: String, volume_db := 0.0, pitch := 1.0, spread := 0.04) -> void:
	var box := _box()
	if box == null or not box._can_play(sound):
		return
	var voice := box._voices[box._next_voice]
	box._next_voice = (box._next_voice + 1) % VOICES
	voice.stream = box._stream(sound)
	voice.volume_db = volume_db
	voice.pitch_scale = maxf(pitch * randf_range(1.0 - spread, 1.0 + spread), 0.05)
	voice.play()


## Toca um som num lugar do mundo: mais baixo de longe e do lado certo.
static func play_at(sound: String, spot: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var box := _box()
	if box == null or not box._can_play(sound):
		return
	var voice := box._voices_3d[box._next_voice_3d]
	box._next_voice_3d = (box._next_voice_3d + 1) % VOICES_3D
	voice.stream = box._stream(sound)
	voice.position = spot
	voice.volume_db = volume_db
	voice.pitch_scale = pitch * randf_range(0.95, 1.05)
	voice.play()


## Um de vários parecidos: play_any("rocha", 2) toca rocha_1 ou rocha_2.
static func play_any(sound: String, count: int, volume_db := 0.0) -> void:
	play("%s_%d" % [sound, randi_range(1, count)], volume_db, 1.0, 0.08)


## A música de fundo. Pedir a que já toca só ajusta o volume.
static func music(sound: String, gain_db := 0.0) -> void:
	var box := _box()
	if box != null:
		box._set_music(sound, gain_db)


## O andamento da música: 1 é o normal; mais que isso, ela corre.
static func music_speed(speed: float) -> void:
	var box := _box()
	if box != null:
		box._music_speed = speed


## O burburinho do salão, de 0 (vazio) a 1 (cheio).
static func crowd(level: float) -> void:
	var box := _box()
	if box != null:
		box._crowd_level = clampf(level, 0.0, 1.0)


## O som de uma tarefa (lavar, encher, esfregar), até stop_chore().
static func start_chore(sound: String) -> void:
	var box := _box()
	if box == null or not box.is_inside_tree():
		return
	box._chore.stream = box._stream(sound)
	box._chore.play()


static func stop_chore() -> void:
	if is_instance_valid(_instance):
		_instance._chore.stop()


## Os volumes do menu, de 0 a 1.
static func set_volumes(music_volume: float, effects_volume: float) -> void:
	_music_volume = music_volume
	_effects_volume = effects_volume
	_apply_volumes()


# --- Por dentro -----------------------------------------------------------------

static func _box() -> Sfx:
	if is_instance_valid(_instance):
		return _instance
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	_instance = Sfx.new()
	_instance.name = "Sfx"
	# A raiz pode estar no meio de montar a cena; por isso, depois.
	tree.root.add_child.call_deferred(_instance)
	return _instance


static func _apply_volumes() -> void:
	for pair in [[MUSIC_BUS, _music_volume], [EFFECTS_BUS, _effects_volume]]:
		var bus := AudioServer.get_bus_index(pair[0])
		if bus < 0:
			continue
		var volume: float = pair[1]
		AudioServer.set_bus_mute(bus, volume <= 0.001)
		# Ao quadrado: metade da barra soa como metade do volume.
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume * volume, 0.0001)))


func _init() -> void:
	for bus_name in [MUSIC_BUS, EFFECTS_BUS]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
	_apply_volumes()
	process_mode = Node.PROCESS_MODE_ALWAYS
	for index in range(VOICES):
		_voices.append(_new_player(EFFECTS_BUS))
	for index in range(VOICES_3D):
		var voice := AudioStreamPlayer3D.new()
		voice.bus = EFFECTS_BUS
		voice.unit_size = 5.0
		voice.max_distance = 40.0
		voice.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(voice)
		_voices_3d.append(voice)
	_music = _new_player(MUSIC_BUS)
	_crowd = _new_player(EFFECTS_BUS)
	_chore = _new_player(EFFECTS_BUS)
	_chore.volume_db = -5.0
	# No menu do Esc a música continua; o salão e a tarefa esperam.
	_crowd.process_mode = Node.PROCESS_MODE_PAUSABLE
	_chore.process_mode = Node.PROCESS_MODE_PAUSABLE


func _new_player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _ready() -> void:
	# Todo botão de menu faz o mesmo clique, sem cada painel ligar o seu.
	get_tree().node_added.connect(_on_node_added)
	if not _music_name.is_empty():
		_music.play()


func _exit_tree() -> void:
	# Solta os sons antes de o jogo fechar.
	for player: Node in get_children():
		player.call("stop")
		player.set("stream", null)
	_streams.clear()


func _on_node_added(node: Node) -> void:
	var button := node as BaseButton
	if button != null and not button.pressed.is_connected(_click):
		button.pressed.connect(_click)


func _click() -> void:
	play("clique")


func _process(delta: float) -> void:
	_music.volume_db = move_toward(_music.volume_db, MUSIC_DB + _music_gain, 60.0 / FADE_TIME * delta)
	_music.pitch_scale = move_toward(_music.pitch_scale, _music_speed, 0.05 * delta)
	var crowd_db := lerpf(-26.0, -11.0, _crowd_level) if _crowd_level > 0.0 else SILENCE_DB
	_crowd.volume_db = move_toward(_crowd.volume_db, crowd_db, 18.0 * delta)
	if _crowd_level > 0.0 and not _crowd.playing:
		_crowd.stream = _stream("burburinho")
		_crowd.volume_db = -40.0
		_crowd.play()
	elif _crowd_level <= 0.0 and _crowd.playing and _crowd.volume_db <= SILENCE_DB + 1.0:
		_crowd.stop()


func _set_music(sound: String, gain_db: float) -> void:
	_music_gain = gain_db
	if sound == _music_name:
		return
	_music_name = sound
	_music_speed = 1.0
	_music.stream = _stream(sound)
	_music.pitch_scale = 1.0
	_music.volume_db = SILENCE_DB
	if is_inside_tree():
		_music.play()


func _can_play(sound: String) -> bool:
	if not is_inside_tree():
		return false
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(sound, -REPEAT_GAP_MS)) < REPEAT_GAP_MS:
		return false
	_last_played[sound] = now
	return _stream(sound) != null


func _stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path := DIR + sound + ".wav"
		var stream := load(path) as AudioStream if ResourceLoader.exists(path) else null
		var wav := stream as AudioStreamWAV
		if wav != null and LOOPED.has(sound):
			# Os .import não vão para o git, então o laço é ligado aqui.
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
		_streams[sound] = stream
	return _streams[sound]


## Os passos de quem anda: um som a cada tanto de chão.
class Steps:
	extends RefCounted

	const WALK_STRIDE := 1.5
	const RUN_STRIDE := 2.3

	var _walked := 0.0

	## `distance` é o que andou neste quadro; `surface` é "madeira" ou "terra".
	func walk(distance: float, running: bool, surface: String) -> void:
		if distance < 0.001:
			_walked = 0.0
			return
		_walked += distance
		if _walked >= (RUN_STRIDE if running else WALK_STRIDE):
			_walked = 0.0
			Sfx.play_any("passo_" + surface, 3, -10.0 if running else -13.0)
