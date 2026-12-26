class_name BuildPanel
extends CanvasLayer
## A barra do modo de construir (BuildMode), embaixo da tela: a mão, a marreta, o
## desfazer, as abas e as peças de cada uma, com o desenho e o preço. Em cima dela, o
## cofre, os materiais e o que falta para abrir; ao lado do mouse, o preço do que o
## clique faria.

signal piece_chosen(piece: PieceData)
signal hand_chosen
signal hammer_chosen
signal undo_chosen
signal exit_chosen

const CARD := Vector2(172.0, 176.0)
const PREVIEW_SIZE := Vector2i(150, 84)

var _root: Control
var _bar: PanelContainer
var _status: Label
var _about: Label
var _tabs: HBoxContainer
var _cards: HBoxContainer
var _note: PanelContainer
var _note_label: Label
var _tab := "Paredes"


## A aba de cada peça.
static func tab_of(piece: PieceData) -> String:
	if piece.place == PieceData.Place.OUTSIDE or piece.look.begins_with("fence") or piece.look == "floor_path":
		return "Quintal"
	match piece.kind:
		PieceData.Kind.WALL, PieceData.Kind.WINDOW, PieceData.Kind.DOOR:
			return "Paredes"
		PieceData.Kind.FLOOR, PieceData.Kind.RUG:
			return "Chão"
		PieceData.Kind.HANG:
			return "Enfeites"
	return "Mesas e cozinha" if piece.role != "" else "Enfeites"


const TABS: Array[String] = ["Paredes", "Chão", "Mesas e cozinha", "Quintal", "Enfeites"]


func _ready() -> void:
	layer = 6
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = PauseMenu.make_theme()
	_root.visible = false
	add_child(_root)

	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", UiTheme.wood_panel(18))
	_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_root.add_child(_bar)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_bar.add_child(column)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	_tool(top, "Mão", hand_chosen, "Pega um móvel para mudar de lugar")
	_tool(top, "Marreta", hammer_chosen, "Derruba o que você clicar, e devolve parte do preço")
	_tool(top, "Desfazer", undo_chosen, "O mesmo que Ctrl+Z")
	top.add_child(VSeparator.new())
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_tabs)
	_tool(top, "Pronto", exit_chosen, "Volta a andar pelo restaurante")

	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = CARD.y + 14.0
	column.add_child(scroll)
	_cards = HBoxContainer.new()
	_cards.add_theme_constant_override("separation", 10)
	scroll.add_child(_cards)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 30)
	column.add_child(bottom)
	_status = _label(22, UiTheme.GOLD)
	bottom.add_child(_status)
	_about = _label(21, UiTheme.CREAM)
	_about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_about.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bottom.add_child(_about)

	_note = PanelContainer.new()
	_note.add_theme_stylebox_override("panel", UiTheme.wood(10))
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_note)
	_note_label = _label(22, UiTheme.CREAM)
	_note.add_child(_note_label)


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _tool(parent: Control, text: String, picked: Signal, tip: String) -> void:
	var button := Button.new()
	button.name = text
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(func() -> void: picked.emit())
	_explain(button, tip)
	parent.add_child(button)


## Passar o mouse em cima mostra a explicação na linha de baixo.
func _explain(control: Control, tip: String) -> void:
	control.mouse_entered.connect(func() -> void: _about.text = tip)
	control.mouse_exited.connect(func() -> void: _about.text = _advice())


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_root.visible = true
	_show_tab(_tab)


func close() -> void:
	_root.visible = false
	_clear(_cards)


## O mouse está em cima da barra?
func covers(point: Vector2) -> bool:
	return _root.visible and _bar.get_global_rect().has_point(point)


static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _show_tab(tab: String) -> void:
	_tab = tab
	_clear(_tabs)
	for tab_name in TABS:
		var button := Button.new()
		button.text = tab_name
		button.toggle_mode = true
		button.button_pressed = tab_name == tab
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 22)
		button.pressed.connect(func() -> void: _show_tab.call_deferred(tab_name))
		_tabs.add_child(button)
	_clear(_cards)
	for piece in Catalog.pieces():
		if not piece.unique and tab_of(piece) == tab:
			_cards.add_child(_make_card(piece))
	refresh_status()


## Refaz o que muda a cada obra: o cofre, os materiais e as peças que não dá para
## comprar agora.
func refresh_status() -> void:
	_status.text = "Cofre: %s   Madeira: %d   Pedra: %d   Ferro: %d" % [GameState.coins_text(), GameState.mineral_stock("madeira"), GameState.mineral_stock("pedra"), GameState.mineral_stock("ferro")]
	_about.text = _advice()
	for card: Button in _cards.get_children():
		var piece := Catalog.piece(card.name)
		card.modulate = Color.WHITE if GameState.why_not_build(piece) == "" else Color(1.0, 1.0, 1.0, 0.55)


func _advice() -> String:
	var missing := BuildRules.missing(BuildSite.PLOT, GameState.building)
	if not missing.is_empty():
		return "Para abrir o salão, %s." % missing[0]
	return "Conforto: +%d%% de gorjeta (até %d%%). Parede inteira entre as mesas segura o barulho." % [roundi(GameState.comfort() * 100.0), roundi(GameState.COMFORT_MAX * 100.0)]


func _make_card(piece: PieceData) -> Button:
	var card := Button.new()
	card.name = piece.id
	card.custom_minimum_size = CARD
	card.focus_mode = Control.FOCUS_NONE
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	column.add_child(PiecePreview.make_of(func(parent: Node3D) -> void: parent.add_child(PieceModels.make(piece)), PREVIEW_SIZE, 1.3))
	var title := _label(18, UiTheme.CREAM)
	title.text = piece.name
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(title)
	var price := _label(19, UiTheme.GOLD)
	price.text = "$%d" % piece.cost
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(price)
	var needs := _label(16, Color(UiTheme.CREAM, 0.85))
	needs.text = Catalog.recipe_text(piece.materials) if not piece.materials.is_empty() else ""
	if GameState.reputation < piece.min_reputation and not GameState.debug_mode:
		needs.text = "%d estrelas" % piece.min_reputation
	needs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(needs)
	var tip := "%s: %s" % [piece.name, piece.description]
	if piece.comfort > 0:
		tip += " Conforto: +%d%% de gorjeta." % piece.comfort
	_explain(card, tip)
	card.pressed.connect(func() -> void: piece_chosen.emit(piece))
	return card


## O preço (ou o porquê do não) ao lado do mouse.
func show_note(text: String, good: bool, mouse: Vector2) -> void:
	_note.visible = text != "" and not covers(mouse)
	if not _note.visible:
		return
	_note_label.text = text
	_note_label.add_theme_color_override("font_color", UiTheme.CREAM if good else Color("ff9a7a"))
	_note.reset_size()
	var screen := _root.get_viewport_rect().size
	_note.position = (mouse + Vector2(26.0, 18.0)).min(screen - _note.size - Vector2(8.0, 8.0))
