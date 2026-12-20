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


## Largura do painel. As subclasses trocam.
func _panel_width() -> float:
	return PANEL_WIDTH


## Título do painel. As subclasses trocam.
func _panel_title() -> String:
	return ""


## Monta o conteúdo dentro de _content. As subclasses trocam.
func _build_content() -> void:
	pass


## Põe na tela o que está no GameState. As subclasses trocam.
func _refresh() -> void:
	pass


## O visual do painel. As subclasses trocam (a lousa é quadro-negro, o baú é
## madeira com cartas de pergaminho).
func _panel_style() -> StyleBox:
	return UiTheme.wood_panel(40)


## Cor do texto comum e dos destaques sobre o fundo do painel.
func _text_color() -> Color:
	return UiTheme.CREAM


func _accent_color() -> Color:
	return UiTheme.GOLD


## Fonte dos títulos e das seções; null usa a de título da taverna.
func _heading_font() -> Font:
	return null


func _panel_theme() -> Theme:
	return PauseMenu.make_theme()


func _refresh_all() -> void:
	_status.text = "Dia %d     Cofre: %s     Reputação: %d estrelas     Avaliação: %.1f" % [GameState.day, GameState.coins_text(), GameState.reputation, GameState.rating()]
	_refresh()


func _build() -> void:
	_root = Control.new()
	_root.name = "Panel"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = _panel_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = _panel_width()
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 24)
	column.add_child(heading)
	_title = UiTheme.title_label(_panel_title(), 50, _accent_color(), _heading_font(), _heading_font() == null)
	heading.add_child(_title)
	_status = _label(FONT_SIZE)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_child(_status)
	column.add_child(UiTheme.divider(_panel_width() - 80.0, _accent_color() if _heading_font() != null else UiTheme.BRASS))

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 12)
	column.add_child(_content)
	_build_content()

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 24)
	column.add_child(footer)
	_hint = _label(FONT_SIZE, _accent_color())
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_hint)
	var close_button := Button.new()
	close_button.text = "Fechar (Esc)"
	close_button.pressed.connect(close)
	footer.add_child(close_button)


## Sem cor (alfa 0), usa a cor de texto do painel.
func _label(font_size: int, color: Color = Color(0, 0, 0, 0)) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color if color.a > 0.0 else _text_color())
	return label


func _section(text: String) -> Label:
	return UiTheme.title_label(text, 34, _accent_color(), _heading_font(), _heading_font() == null)


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 8)
	return grid


func _clear(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()
