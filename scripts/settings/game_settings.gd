class_name GameSettings
extends RefCounted
## As opções que o jogador muda no menu (Esc): as teclas de cada ação e a
## câmera (sensibilidade do mouse, eixo Y e campo de visão). Ficam salvas em
## user://configuracoes.cfg e voltam ao abrir o jogo.
##
## As teclas padrão são as que o jogo registra no InputMap ao começar;
## capture_defaults() guarda essa lista antes de aplicar o que estava salvo.
## Toda ação do InputMap que não começa com "ui_" aparece no menu, então uma
## ação nova já pode ser trocada; basta dar um nome a ela em ACTION_LABELS.

const PATH := "user://configuracoes.cfg"

## Nome de cada ação no menu, na ordem em que aparecem.
const ACTION_LABELS := {
	"move_forward": "Andar para frente",
	"move_back": "Andar para trás",
	"move_left": "Andar para a esquerda",
	"move_right": "Andar para a direita",
	"run": "Correr (segurar)",
	"dash": "Dash",
	"interact": "Interagir",
	"drop_beer": "Devolver a bebida ao balcão",
	"inventario": "Inventário e equipamento (abrir e fechar)",
	"select_next_group": "Próximo grupo da fila",
	"select_group_1": "Escolher grupo 1",
	"select_group_2": "Escolher grupo 2",
	"select_group_3": "Escolher grupo 3",
	"camera_left": "Girar câmera para a esquerda",
	"camera_right": "Girar câmera para a direita",
	"restart_shift": "Próximo dia (no resumo)",
	"start_day": "Abrir o salão (antes do turno)",
	"build_cancel": "Cancelar ao posicionar, ou sair da construção",
	"build_mode": "Construir (no seu terreno ou na sua taverna)",
	"build_turn": "Construção: girar a peça",
	"build_remove": "Construção: desmontar a peça",
	"block": "Bloquear com o escudo (segurar; na masmorra; também o botão direito)",
	"use_torch": "Acender a tocha de reserva (na masmorra)",
	"next_arrow": "Trocar de flecha (com o arco na mão)",
	"hotbar_1": "Barra: espaço 1",
	"hotbar_2": "Barra: espaço 2",
	"hotbar_3": "Barra: espaço 3",
	"hotbar_4": "Barra: espaço 4",
	"hotbar_5": "Barra: espaço 5",
	"hotbar_6": "Barra: espaço 6",
	"hotbar_7": "Barra: espaço 7",
	"hotbar_8": "Barra: espaço 8",
	"hotbar_9": "Barra: espaço 9",
	"debug_mode": "Modo debug (tudo liberado; na masmorra, sem dano)",
	"debug_damage": "Modo debug: ligar e desligar o dano (na masmorra)",
}

## Nomes das teclas em português, quando o do Godot fica estranho.
const KEY_NAMES := {
	"Space": "Espaço",
	"Left": "←",
	"Right": "→",
	"Up": "↑",
	"Down": "↓",
	"Enter": "Enter",
	"Backspace": "Apagar",
	"CapsLock": "Caps",
}

## Ações só do mouse: não têm tecla nem entram na lista de trocar teclas.
const MOUSE_ONLY: Array[String] = ["attack"]

const SENSITIVITY_MIN := 0.25
const SENSITIVITY_MAX := 3.0
const FOV_MIN := 50.0
const FOV_MAX := 100.0

## Multiplica a sensibilidade normal do mouse.
var mouse_sensitivity := 1.0
var invert_y := false
var fov := 60.0
## Quanto a câmera treme nos golpes, de 0 (nada) a 1.
var camera_shake := 1.0
## Os volumes, de 0 a 1.
var music_volume := 0.6
var effects_volume := 0.9

var _default_keys := {}


## Guarda as teclas que o jogo registrou como padrão e aplica as salvas.
func capture_defaults_and_load() -> void:
	for action in rebindable_actions():
		_default_keys[action] = _keys_of(action)
	load_file()
	apply_volumes()


## As ações que o menu mostra: primeiro as de ACTION_LABELS, na ordem dela, e
## depois qualquer outra do jogo.
static func rebindable_actions() -> Array[StringName]:
	var actions: Array[StringName] = []
	for action in ACTION_LABELS:
		if InputMap.has_action(action):
			actions.append(StringName(action))
	for action in InputMap.get_actions():
		if String(action).begins_with("ui_") or actions.has(action) or MOUSE_ONLY.has(String(action)):
			continue
		actions.append(action)
	return actions


static func action_label(action: StringName) -> String:
	if ACTION_LABELS.has(String(action)):
		return ACTION_LABELS[String(action)]
	return String(action).replace("_", " ").capitalize()


## As teclas da ação como texto, por exemplo "Q / Tab".
static func key_text(action: StringName) -> String:
	var names: PackedStringArray = []
	for keycode in _keys_of(action):
		names.append(key_name(keycode))
	return " / ".join(names) if not names.is_empty() else "—"


## O nome da tecla física na disposição do teclado do jogador.
static func key_name(physical_keycode: int) -> String:
	var keycode := KEY_NONE
	if DisplayServer.get_name() != "headless":
		keycode = DisplayServer.keyboard_get_keycode_from_physical(physical_keycode as Key)
	var text := OS.get_keycode_string(keycode if keycode != KEY_NONE else physical_keycode as Key)
	return KEY_NAMES.get(text, text)


## Dá a tecla à ação. Se outra ação usava essa tecla, ela fica com as teclas
## antigas desta, para nenhuma ação ficar sem tecla e nenhuma tecla fazer duas.
## Devolve a ação que trocou de tecla, ou &"" se nenhuma.
func rebind(action: StringName, physical_keycode: int) -> StringName:
	var old_keys := _keys_of(action)
	var swapped := StringName()
	for other in rebindable_actions():
		if other != action and _keys_of(other).has(physical_keycode):
			_set_keys(other, old_keys)
			swapped = other
	_set_keys(action, PackedInt32Array([physical_keycode]))
	save_file()
	return swapped


func restore_default_keys() -> void:
	for action in _default_keys:
		if InputMap.has_action(action):
			_set_keys(action, _default_keys[action])
	save_file()


func restore_default_camera() -> void:
	mouse_sensitivity = 1.0
	invert_y = false
	fov = 60.0
	camera_shake = 1.0
	save_file()


func restore_default_sound() -> void:
	music_volume = 0.6
	effects_volume = 0.9
	apply_volumes()
	save_file()


func apply_volumes() -> void:
	Sfx.set_volumes(music_volume, effects_volume)


func save_file() -> void:
	var file := ConfigFile.new()
	for action in rebindable_actions():
		file.set_value("teclas", String(action), _keys_of(action))
	file.set_value("camera", "sensibilidade", mouse_sensitivity)
	file.set_value("camera", "inverter_y", invert_y)
	file.set_value("camera", "campo_de_visao", fov)
	file.set_value("camera", "tremor", camera_shake)
	file.set_value("som", "musica", music_volume)
	file.set_value("som", "efeitos", effects_volume)
	var error := file.save(PATH)
	if error != OK:
		push_warning("Não deu para salvar as configurações em %s (erro %d)." % [PATH, error])


func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	if file.has_section("teclas"):
		for action in file.get_section_keys("teclas"):
			var keys: Variant = file.get_value("teclas", action)
			# Arquivos antigos ainda têm a tecla que o golpe usava (J).
			if InputMap.has_action(action) and not MOUSE_ONLY.has(action) and (keys is PackedInt32Array or keys is Array) and not keys.is_empty():
				_set_keys(StringName(action), PackedInt32Array(keys))
		_free_keys_of_new_actions(file.get_section_keys("teclas"))
	mouse_sensitivity = clampf(float(file.get_value("camera", "sensibilidade", mouse_sensitivity)), SENSITIVITY_MIN, SENSITIVITY_MAX)
	invert_y = bool(file.get_value("camera", "inverter_y", invert_y))
	fov = clampf(float(file.get_value("camera", "campo_de_visao", fov)), FOV_MIN, FOV_MAX)
	camera_shake = clampf(float(file.get_value("camera", "tremor", camera_shake)), 0.0, 1.0)
	music_volume = clampf(float(file.get_value("som", "musica", music_volume)), 0.0, 1.0)
	effects_volume = clampf(float(file.get_value("som", "efeitos", effects_volume)), 0.0, 1.0)


## Uma ação que entrou no jogo depois do arquivo salvo fica com a tecla padrão
## dela, que sai de uma ação antiga que a tinha (se essa tiver outra tecla).
## Assim o Tab, que era também o "próximo grupo", passa a ser do inventário.
func _free_keys_of_new_actions(saved: PackedStringArray) -> void:
	for action in rebindable_actions():
		if saved.has(String(action)):
			continue
		for keycode in _keys_of(action):
			for other in rebindable_actions():
				var keys := _keys_of(other)
				if other != action and keys.has(keycode) and keys.size() > 1:
					keys.remove_at(keys.find(keycode))
					_set_keys(other, keys)


static func _keys_of(action: StringName) -> PackedInt32Array:
	var keys := PackedInt32Array()
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key != null:
			keys.append(key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode)
	return keys


## Troca só as teclas do teclado da ação; outros eventos (mouse, controle) ficam.
static func _set_keys(action: StringName, keys: PackedInt32Array) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			InputMap.action_erase_event(action, event)
	for keycode in keys:
		var event := InputEventKey.new()
		event.physical_keycode = keycode as Key
		InputMap.action_add_event(action, event)


## As teclas padrão de cada ação do jogo, registradas no InputMap por quem
## abre a cena (a taverna ou a masmorra) antes de ler as teclas salvas. Uma
## ação pode ter mais de uma tecla.
const DEFAULT_KEYS := {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"interact": [KEY_E],
	"run": [KEY_SHIFT],
	"dash": [KEY_SPACE],
	"attack": [],
	"block": [KEY_K],
	"use_torch": [KEY_T],
	"next_arrow": [KEY_F],
	"restart_shift": [KEY_R],
	# Também R: só vale durante o turno, e restart_shift só no resumo.
	"drop_beer": [KEY_R],
	"start_day": [KEY_ENTER],
	"build_cancel": [KEY_X],
	"build_mode": [KEY_B],
	# Também R: só vale construindo, antes de abrir o salão.
	"build_turn": [KEY_R],
	"build_remove": [KEY_G],
	"debug_mode": [KEY_F1],
	"debug_damage": [KEY_F2],
	"select_next_group": [KEY_Q],
	"inventario": [KEY_TAB],
	"select_group_1": [KEY_1],
	"select_group_2": [KEY_2],
	"select_group_3": [KEY_3],
	"hotbar_1": [KEY_1],
	"hotbar_2": [KEY_2],
	"hotbar_3": [KEY_3],
	"hotbar_4": [KEY_4],
	"hotbar_5": [KEY_5],
	"hotbar_6": [KEY_6],
	"hotbar_7": [KEY_7],
	"hotbar_8": [KEY_8],
	"hotbar_9": [KEY_9],
}


## Botões do mouse: o golpe é só do mouse; o escudo vale junto com a tecla.
const DEFAULT_BUTTONS := {
	"attack": MOUSE_BUTTON_LEFT,
	"block": MOUSE_BUTTON_RIGHT,
}

## Põe no InputMap as ações que ainda não estão lá, com as teclas padrão.
## Atacar é o botão esquerdo do mouse, e bloquear também vale com o direito.
static func add_default_actions() -> void:
	for action: String in DEFAULT_KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: Key in DEFAULT_KEYS[action]:
			_add_key(action, key)
	for action: String in DEFAULT_BUTTONS:
		var has_mouse := false
		for event in InputMap.action_get_events(action):
			has_mouse = has_mouse or event is InputEventMouseButton
		if not has_mouse:
			var click := InputEventMouseButton.new()
			click.button_index = DEFAULT_BUTTONS[action]
			InputMap.action_add_event(action, click)


static func _add_key(action: String, key: Key) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == key:
			return
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)
