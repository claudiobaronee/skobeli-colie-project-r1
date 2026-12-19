class_name GameSettings
extends RefCounted
## As opções que o jogador muda no menu (Esc): as teclas de cada ação e a
## câmera (terceira ou primeira pessoa, sensibilidade do mouse, eixo Y e campo
## de visão). Ficam salvas em user://configuracoes.cfg e voltam ao abrir o jogo.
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
	"select_next_group": "Próximo grupo da fila",
	"select_group_1": "Escolher grupo 1",
	"select_group_2": "Escolher grupo 2",
	"select_group_3": "Escolher grupo 3",
	"camera_left": "Girar câmera para a esquerda",
	"camera_right": "Girar câmera para a direita",
	"toggle_camera": "Alternar 1ª / 3ª pessoa",
	"restart_shift": "Próximo dia (no resumo)",
	"start_day": "Abrir o salão (antes do turno)",
	"build_cancel": "Cancelar ao posicionar uma mesa",
	"debug_mode": "Modo debug (dinheiro infinito)",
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

const SENSITIVITY_MIN := 0.25
const SENSITIVITY_MAX := 3.0
const FOV_MIN := 50.0
const FOV_MAX := 100.0

var first_person := false
## Multiplica a sensibilidade normal do mouse.
var mouse_sensitivity := 1.0
var invert_y := false
var fov := 60.0

var _default_keys := {}


## Guarda as teclas que o jogo registrou como padrão e aplica as salvas.
func capture_defaults_and_load() -> void:
	for action in rebindable_actions():
		_default_keys[action] = _keys_of(action)
	load_file()


## As ações que o menu mostra: primeiro as de ACTION_LABELS, na ordem dela, e
## depois qualquer outra do jogo.
static func rebindable_actions() -> Array[StringName]:
	var actions: Array[StringName] = []
	for action in ACTION_LABELS:
		if InputMap.has_action(action):
			actions.append(StringName(action))
	for action in InputMap.get_actions():
		if String(action).begins_with("ui_") or actions.has(action):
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
	first_person = false
	mouse_sensitivity = 1.0
	invert_y = false
	fov = 60.0
	save_file()


func save_file() -> void:
	var file := ConfigFile.new()
	for action in rebindable_actions():
		file.set_value("teclas", String(action), _keys_of(action))
	file.set_value("camera", "primeira_pessoa", first_person)
	file.set_value("camera", "sensibilidade", mouse_sensitivity)
	file.set_value("camera", "inverter_y", invert_y)
	file.set_value("camera", "campo_de_visao", fov)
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
			if InputMap.has_action(action) and (keys is PackedInt32Array or keys is Array) and not keys.is_empty():
				_set_keys(StringName(action), PackedInt32Array(keys))
	first_person = bool(file.get_value("camera", "primeira_pessoa", first_person))
	mouse_sensitivity = clampf(float(file.get_value("camera", "sensibilidade", mouse_sensitivity)), SENSITIVITY_MIN, SENSITIVITY_MAX)
	invert_y = bool(file.get_value("camera", "inverter_y", invert_y))
	fov = clampf(float(file.get_value("camera", "campo_de_visao", fov)), FOV_MIN, FOV_MAX)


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
