class_name PauseMenu
extends CanvasLayer
## O menu do Esc: pausa o turno e mostra três abas.
## - Controles: cada ação com a tecla dela; clicar na tecla e apertar outra
##   troca (Esc cancela). Se a tecla nova já era de outra ação, as duas trocam.
## - Câmera: sensibilidade do mouse, campo de visão e eixo Y invertido.
## - Som: volume da música e dos efeitos.
## Tudo fica salvo pelo GameSettings.

## A câmera mudou (sensibilidade, campo de visão ou eixo Y).
signal camera_changed
## Pediu para pular os primeiros dias (FirstDays).
signal first_days_skipped
## Alguma tecla mudou.
signal keys_changed

const PANEL_WIDTH := 960.0
const LIST_HEIGHT := 560.0
const FONT_SIZE := 26

var settings: GameSettings
var _root: Control
var _tabs: TabContainer
var _key_buttons := {}
var _waiting_action := StringName()
var _hint: Label
var _resume_button: Button
var _skip_button: Button
var _sensitivity_slider: HSlider
var _sensitivity_label: Label
var _fov_slider: HSlider
var _shake_slider: HSlider
var _shake_label: Label
var _fov_label: Label
var _invert_check: CheckButton
var _music_slider: HSlider
var _music_label: Label
var _effects_slider: HSlider
var _effects_label: Label
var _syncing := false


func _init(p_settings: GameSettings) -> void:
	settings = p_settings


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_cancel_rebind()
	_refresh()
	_skip_button.visible = FirstDays.is_active()
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus()


func close() -> void:
	_cancel_rebind()
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var physical := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if _waiting_action != StringName():
		get_viewport().set_input_as_handled()
		if physical == KEY_ESCAPE:
			_cancel_rebind()
			return
		var action := _waiting_action
		_waiting_action = StringName()
		var swapped := settings.rebind(action, physical)
		_refresh()
		if swapped != StringName():
			_hint.text = "%s agora usa %s." % [GameSettings.action_label(swapped), GameSettings.key_text(swapped)]
		else:
			_hint.text = "Pronto."
		keys_changed.emit()
		return
	if physical == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if is_open():
			close()
		else:
			open()


# --- Montagem -------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.name = "PauseMenu"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = make_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.add_theme_stylebox_override("panel", UiTheme.wood_panel(40))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)

	var title := UiTheme.title_label("Pausa", 52)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var ornament := UiTheme.divider(360)
	ornament.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(ornament)

	_tabs = TabContainer.new()
	_tabs.custom_minimum_size.y = LIST_HEIGHT
	column.add_child(_tabs)
	_tabs.add_child(_build_controls_tab())
	_tabs.add_child(_build_camera_tab())
	_tabs.add_child(_build_sound_tab())
	_tabs.tab_changed.connect(func(_tab: int) -> void: _cancel_rebind())

	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_color", Color(UiTheme.CREAM, 0.8))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_hint)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(buttons)
	var defaults := Button.new()
	defaults.text = "Restaurar padrões"
	defaults.pressed.connect(_on_restore_defaults)
	buttons.add_child(defaults)
	_skip_button = Button.new()
	_skip_button.text = "Pular os primeiros dias"
	_skip_button.tooltip_text = "Abre já as lojas, a construção, a floresta e a masmorra."
	_skip_button.pressed.connect(func() -> void:
		close()
		first_days_skipped.emit())
	buttons.add_child(_skip_button)
	_resume_button = Button.new()
	_resume_button.text = "Continuar"
	# O botão principal é a placa de madeira mais clara, com letras douradas.
	var resume_style := UiTheme.button("normal")
	resume_style.modulate_color = Color(1.5, 1.3, 1.0)
	_resume_button.add_theme_stylebox_override("normal", resume_style)
	_resume_button.add_theme_color_override("font_color", UiTheme.GOLD)
	_resume_button.pressed.connect(close)
	buttons.add_child(_resume_button)


func _build_controls_tab() -> Control:
	var scroll := ScrollContainer.new()
	scroll.name = "Controles"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for action in GameSettings.rebindable_actions():
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = GameSettings.action_label(action)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var button := Button.new()
		button.custom_minimum_size = Vector2(240, 48)
		button.pressed.connect(_start_rebind.bind(action))
		row.add_child(button)
		list.add_child(row)
		_key_buttons[action] = button
	list.add_child(_fixed_row("Cavar e atacar (segurar; na masmorra)", "Clique"))
	list.add_child(_fixed_row("Menu e pausa", "Esc"))
	return scroll


## Uma linha que só informa: esta tecla não se troca.
func _fixed_row(text: String, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var button := Button.new()
	button.text = key
	button.disabled = true
	button.custom_minimum_size = Vector2(240, 48)
	row.add_child(button)
	return row


func _build_camera_tab() -> Control:
	var box := VBoxContainer.new()
	box.name = "Câmera"
	box.add_theme_constant_override("separation", 22)

	_sensitivity_slider = _make_slider(GameSettings.SENSITIVITY_MIN, GameSettings.SENSITIVITY_MAX, 0.05)
	_sensitivity_label = Label.new()
	_sensitivity_slider.value_changed.connect(func(value: float) -> void:
		settings.mouse_sensitivity = value
		_camera_setting_changed())
	box.add_child(_setting_row("Sensibilidade do mouse", _sensitivity_slider, _sensitivity_label))

	_fov_slider = _make_slider(GameSettings.FOV_MIN, GameSettings.FOV_MAX, 1.0)
	_fov_label = Label.new()
	_fov_slider.value_changed.connect(func(value: float) -> void:
		settings.fov = value
		_camera_setting_changed())
	box.add_child(_setting_row("Campo de visão", _fov_slider, _fov_label))

	_shake_slider = _make_slider(0.0, 1.0, 0.05)
	_shake_label = Label.new()
	_shake_slider.value_changed.connect(func(value: float) -> void:
		settings.camera_shake = value
		_camera_setting_changed())
	box.add_child(_setting_row("Tremor da câmera", _shake_slider, _shake_label))

	_invert_check = CheckButton.new()
	_invert_check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_invert_check.toggled.connect(func(on: bool) -> void:
		settings.invert_y = on
		_camera_setting_changed())
	box.add_child(_setting_row("Inverter eixo Y do mouse", _invert_check))
	return box


func _build_sound_tab() -> Control:
	var box := VBoxContainer.new()
	box.name = "Som"
	box.add_theme_constant_override("separation", 22)

	_music_slider = _make_slider(0.0, 1.0, 0.05)
	_music_label = Label.new()
	_music_slider.value_changed.connect(func(value: float) -> void:
		settings.music_volume = value
		_sound_setting_changed())
	box.add_child(_setting_row("Música", _music_slider, _music_label))

	_effects_slider = _make_slider(0.0, 1.0, 0.05)
	_effects_label = Label.new()
	_effects_slider.value_changed.connect(func(value: float) -> void:
		settings.effects_volume = value
		_sound_setting_changed())
	# Ao soltar a barra, uma moeda mostra como ficou.
	_effects_slider.drag_ended.connect(func(_changed: bool) -> void: Sfx.play("moeda"))
	box.add_child(_setting_row("Efeitos e burburinho", _effects_slider, _effects_label))
	return box


func _setting_row(text: String, control: Control, value_label: Label = null) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 330
	row.add_child(label)
	if control.size_flags_horizontal != Control.SIZE_SHRINK_BEGIN:
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
	if value_label != null:
		value_label.custom_minimum_size.x = 90
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value_label)
	return row


func _make_slider(low: float, high: float, step: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.custom_minimum_size = Vector2(300, 32)
	return slider


# --- Comportamento ----------------------------------------------------------

func _start_rebind(action: StringName) -> void:
	_cancel_rebind()
	_waiting_action = action
	(_key_buttons[action] as Button).text = "aperte uma tecla…"
	_hint.text = "Aperte a nova tecla para \"%s\". Esc cancela." % GameSettings.action_label(action)


func _cancel_rebind() -> void:
	if _waiting_action == StringName():
		return
	_waiting_action = StringName()
	_refresh()
	_hint.text = ""


func _camera_setting_changed() -> void:
	if _syncing:
		return
	settings.save_file()
	_refresh()
	camera_changed.emit()


func _sound_setting_changed() -> void:
	if _syncing:
		return
	settings.apply_volumes()
	settings.save_file()
	_refresh()


func _on_restore_defaults() -> void:
	_cancel_rebind()
	if _tabs.current_tab == 0:
		settings.restore_default_keys()
		_hint.text = "Teclas padrão de volta."
		keys_changed.emit()
	elif _tabs.current_tab == 2:
		settings.restore_default_sound()
		_hint.text = "Volumes padrão de volta."
	else:
		settings.restore_default_camera()
		_hint.text = "Câmera padrão de volta."
		camera_changed.emit()
	_refresh()


## Põe na tela o que está nas configurações.
func _refresh() -> void:
	for action in _key_buttons:
		(_key_buttons[action] as Button).text = GameSettings.key_text(action)
	_syncing = true
	_sensitivity_slider.value = settings.mouse_sensitivity
	_sensitivity_label.text = "%.2fx" % settings.mouse_sensitivity
	_fov_slider.value = settings.fov
	_fov_label.text = "%d°" % roundi(settings.fov)
	_shake_slider.value = settings.camera_shake
	_shake_label.text = "%d%%" % roundi(settings.camera_shake * 100.0)
	_invert_check.button_pressed = settings.invert_y
	_music_slider.value = settings.music_volume
	_music_label.text = "%d%%" % roundi(settings.music_volume * 100.0)
	_effects_slider.value = settings.effects_volume
	_effects_label.text = "%d%%" % roundi(settings.effects_volume * 100.0)
	_syncing = false


## O tema do menu, também usado pelos painéis da taverna: o de UiTheme
## (madeira, latão, fontes serifadas), com o fundo das abas escurecido para o
## texto claro.
static func make_theme() -> Theme:
	var theme := UiTheme.make_theme()
	theme.default_font_size = FONT_SIZE
	var inset := box_style(Color(UiTheme.WOOD_EDGE, 0.6), UiTheme.BRASS_DARK, 2, 6, 18)
	theme.set_stylebox("panel", "TabContainer", inset)
	return theme


static func box_style(fill: Color, border: Color, border_width: int, radius: int, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style
