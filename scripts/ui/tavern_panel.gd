class_name TavernPanel
extends CanvasLayer
## Base dos painéis que o garçom abre com E em lugares da taverna antes de
## abrir o salão (a lousa do cardápio e o baú de melhorias). Mostra o cofre,
## solta o mouse enquanto está aberto e fecha com o botão Fechar ou com Esc.

signal closed

const PANEL_WIDTH := 1180.0
const FONT_SIZE := 26

var _root: Control
var _title: Label
var _status: Label
## Onde cada painel põe o seu conteúdo.
var _content: VBoxContainer
var _hint: Label


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_hint.text = ""
	_refresh_all()
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	if not _root.visible:
		return
	_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func _input(event: InputEvent) -> void:
	if not _root.visible or get_tree().paused:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()


func _process(_delta: float) -> void:
	# O menu do Esc prende o mouse ao fechar; com o painel aberto ele precisa
	# continuar solto para clicar.
	if _root.visible and not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Título do painel. As subclasses trocam.
func _panel_title() -> String:
	return ""


## Monta o conteúdo dentro de _content. As subclasses trocam.
func _build_content() -> void:
	pass


## Põe na tela o que está no GameState. As subclasses trocam.
func _refresh() -> void:
	pass


func _refresh_all() -> void:
	_status.text = "Dia %d     Cofre: %s     Reputação: %d estrelas" % [GameState.day, GameState.coins_text(), GameState.reputation]
	_refresh()


func _build() -> void:
	_root = Control.new()
	_root.name = "Panel"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = PauseMenu.make_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.add_theme_stylebox_override("panel", PauseMenu.box_style(UiIcons.PANEL, UiIcons.ACCENT, 4, 22, 32))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)

	_title = _label(44, UiIcons.ACCENT)
	_title.text = _panel_title()
	column.add_child(_title)
	_status = _label(FONT_SIZE)
	column.add_child(_status)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	column.add_child(_content)
	_build_content()

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 24)
	column.add_child(footer)
	_hint = _label(FONT_SIZE, UiIcons.ACCENT)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_hint)
	var close_button := Button.new()
	close_button.text = "Fechar (Esc)"
	close_button.pressed.connect(close)
	footer.add_child(close_button)


func _label(font_size: int, color: Color = UiIcons.CREAM) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _section(text: String) -> Label:
	var title := _label(32, UiIcons.ACCENT)
	title.text = text
	return title


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	return grid


func _clear(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()
