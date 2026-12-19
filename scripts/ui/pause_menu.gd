class_name PauseMenu
extends CanvasLayer
## O menu do Esc: pausa o turno e mostra duas abas.
## - Controles: cada ação com a tecla dela; clicar na tecla e apertar outra
##   troca (Esc cancela). Se a tecla nova já era de outra ação, as duas trocam.
## - Câmera: terceira ou primeira pessoa, sensibilidade do mouse, campo de
##   visão e eixo Y invertido.
## Tudo fica salvo pelo GameSettings.

## A câmera mudou (modo, sensibilidade, campo de visão ou eixo Y).
signal camera_changed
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
var _mode_option: OptionButton
var _sensitivity_slider: HSlider
var _sensitivity_label: Label
var _fov_slider: HSlider
var _fov_label: Label
var _invert_check: CheckButton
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
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume_button.grab_focus()


func close() -> void:
	_cancel_rebind()
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## A tecla de alternar a câmera, fora do menu.
func toggle_camera_mode() -> void:
	settings.first_person = not settings.first_person
	settings.save_file()
	_refresh()
	camera_changed.emit()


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
	panel.add_theme_stylebox_override("panel", box_style(UiIcons.PANEL, UiIcons.ACCENT, 4, 22, 32))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)

	var title := Label.new()
	title.text = "Pausa"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", UiIcons.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	_tabs = TabContainer.new()
	_tabs.custom_minimum_size.y = LIST_HEIGHT
	column.add_child(_tabs)
	_tabs.add_child(_build_controls_tab())
	_tabs.add_child(_build_camera_tab())
	_tabs.tab_changed.connect(func(_tab: int) -> void: _cancel_rebind())

	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 22)
	_hint.add_theme_color_override("font_color", Color(UiIcons.CREAM, 0.75))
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
	_resume_button = Button.new()
	_resume_button.text = "Continuar"
	_resume_button.add_theme_stylebox_override("normal", box_style(UiIcons.ACCENT, UiIcons.INK, 3, 12, 12))
	_resume_button.add_theme_stylebox_override("hover", box_style(UiIcons.CREAM, UiIcons.INK, 3, 12, 12))
	_resume_button.add_theme_stylebox_override("focus", box_style(Color(0, 0, 0, 0), UiIcons.CREAM, 3, 12, 12))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		_resume_button.add_theme_color_override(state, UiIcons.INK)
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
	var esc_row := HBoxContainer.new()
	var esc_label := Label.new()
	esc_label.text = "Menu e pausa"
	esc_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	esc_row.add_child(esc_label)
	var esc_key := Button.new()
	esc_key.text = "Esc"
	esc_key.disabled = true
	esc_key.custom_minimum_size = Vector2(240, 48)
	esc_row.add_child(esc_key)
	list.add_child(esc_row)
	return scroll


func _build_camera_tab() -> Control:
	var box := VBoxContainer.new()
	box.name = "Câmera"
	box.add_theme_constant_override("separation", 22)

	_mode_option = OptionButton.new()
	_mode_option.add_item("Terceira pessoa (atrás do garçom)")
	_mode_option.add_item("Primeira pessoa (nos olhos do garçom)")
	_mode_option.custom_minimum_size.x = 520
	_mode_option.item_selected.connect(func(index: int) -> void:
		settings.first_person = index == 1
		_camera_setting_changed())
	box.add_child(_setting_row("Modo", _mode_option))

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

	_invert_check = CheckButton.new()
	_invert_check.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_invert_check.toggled.connect(func(on: bool) -> void:
		settings.invert_y = on
		_camera_setting_changed())
	box.add_child(_setting_row("Inverter eixo Y do mouse", _invert_check))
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


func _on_restore_defaults() -> void:
	_cancel_rebind()
	if _tabs.current_tab == 0:
		settings.restore_default_keys()
		_hint.text = "Teclas padrão de volta."
		keys_changed.emit()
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
	_mode_option.select(1 if settings.first_person else 0)
	_sensitivity_slider.value = settings.mouse_sensitivity
	_sensitivity_label.text = "%.2fx" % settings.mouse_sensitivity
	_fov_slider.value = settings.fov
	_fov_label.text = "%d°" % roundi(settings.fov)
	_invert_check.button_pressed = settings.invert_y
	_syncing = false


## O tema do menu, também usado pelo quadro do dia.
static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = FONT_SIZE
	for type in ["Label", "Button", "OptionButton", "CheckButton"]:
		theme.set_color("font_color", type, UiIcons.CREAM)
	theme.set_stylebox("normal", "Button", box_style(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.25), 2, 10, 10))
	theme.set_stylebox("hover", "Button", box_style(Color(1, 1, 1, 0.16), UiIcons.ACCENT, 2, 10, 10))
	theme.set_stylebox("pressed", "Button", box_style(Color(1, 1, 1, 0.22), UiIcons.ACCENT, 2, 10, 10))
	theme.set_stylebox("focus", "Button", box_style(Color(0, 0, 0, 0), UiIcons.ACCENT, 2, 10, 10))
	theme.set_stylebox("disabled", "Button", box_style(Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.12), 2, 10, 10))
	theme.set_color("font_hover_color", "Button", UiIcons.ACCENT)
	theme.set_color("font_disabled_color", "Button", Color(UiIcons.CREAM, 0.5))
	var track := box_style(Color(1, 1, 1, 0.18), Color(0, 0, 0, 0), 0, 4, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var filled := box_style(UiIcons.ACCENT, Color(0, 0, 0, 0), 0, 4, 0)
	filled.content_margin_top = 4
	filled.content_margin_bottom = 4
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	theme.set_stylebox("panel", "TabContainer", box_style(Color(0, 0, 0, 0.18), Color(0, 0, 0, 0), 0, 12, 18))
	theme.set_color("font_selected_color", "TabContainer", UiIcons.ACCENT)
	theme.set_color("font_unselected_color", "TabContainer", Color(UiIcons.CREAM, 0.7))
	return theme


static func box_style(fill: Color, border: Color, border_width: int, radius: int, margin: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style
