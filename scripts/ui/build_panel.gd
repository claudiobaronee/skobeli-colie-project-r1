class_name BuildPanel
extends TavernPanel
## O catálogo do modo de construir: as peças do lugar em abas, com o desenho, o
## preço e o material de cada uma. Escolher uma fecha o painel e a põe na mão
## (BuildMode).

signal piece_chosen(piece: PieceData)

const COLUMNS := 5
const CARD_WIDTH := 252.0
const PREVIEW_SIZE := Vector2i(220, 130)
const TABS := {
	"Paredes": [PieceData.Kind.WALL, PieceData.Kind.WINDOW, PieceData.Kind.DOOR],
	"Chão": [PieceData.Kind.FLOOR, PieceData.Kind.RUG],
	"Móveis": [PieceData.Kind.FURNITURE],
	"Na parede": [PieceData.Kind.HANG],
}

var _site: BuildSite
var _missing: PackedStringArray = []
var _tab := "Paredes"
var _tabs: HBoxContainer
var _cards: GridContainer
var _note: Label


func _panel_width() -> float:
	return CARD_WIDTH * COLUMNS + 160.0


func _panel_title() -> String:
	return "Construir"


func _build_content() -> void:
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 10)
	_content.add_child(_tabs)
	_cards = GridContainer.new()
	_cards.columns = COLUMNS
	_cards.add_theme_constant_override("h_separation", 14)
	_cards.add_theme_constant_override("v_separation", 14)
	_content.add_child(_cards)
	_note = _label(22, Color(_text_color(), 0.85))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = _panel_width() - 80.0
	_content.add_child(_note)


func open_for(site: BuildSite, missing: PackedStringArray) -> void:
	_site = site
	_missing = missing
	open()


func _refresh() -> void:
	if _site == null:
		return
	_status.text = "Cofre: %s     Madeira: %d     Pedra: %d" % [GameState.coins_text(), GameState.mineral_stock("madeira"), GameState.mineral_stock("pedra")]
	_clear(_tabs)
	for tab_name: String in TABS:
		var tab := Button.new()
		tab.text = tab_name
		tab.toggle_mode = true
		tab.button_pressed = tab_name == _tab
		tab.pressed.connect(func() -> void:
			_tab = tab_name
			_refresh_all.call_deferred())
		_tabs.add_child(tab)
	_clear(_cards)
	for piece in Catalog.pieces():
		if _site.allows(piece) and TABS[_tab].has(piece.kind):
			_cards.add_child(_make_card(piece))
	_note.text = _note_text()


func _note_text() -> String:
	if _site.walled:
		return "Conforto: +%d%% de gorjeta (até %d%%; a mesma peça conta até %d vezes). Paredes inteiras entre as mesas seguram o barulho." % [
			roundi(GameState.comfort(_site.id) * 100.0), roundi(GameState.COMFORT_MAX * 100.0), GameState.COMFORT_REPEATS]
	if _missing.is_empty():
		return "O lugar está pronto: tem paredes, porta e um caminho até o balcão. O telhado aparece sozinho."
	return "Para virar um comércio, falta: %s. O telhado aparece sozinho quando as paredes fecham." % "; ".join(_missing)


func _make_card(piece: PieceData) -> Control:
	var reason := GameState.why_not_build(piece)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = CARD_WIDTH
	card.add_theme_stylebox_override("panel", UiTheme.parchment(16))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	column.add_child(UpgradePreview.make_of(func(parent: Node3D) -> void: parent.add_child(PieceModels.make(piece)), PREVIEW_SIZE, 1.3))
	column.add_child(UiTheme.title_label(piece.name, 21, UiTheme.INK, null, false))
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 10)
	column.add_child(tags)
	tags.add_child(UpgradePanel.make_tag(UiIcons.COIN, "$%d" % piece.cost, GameState.can_afford(piece.cost)))
	for material_id: String in piece.materials:
		var needed := int(piece.materials[material_id])
		tags.add_child(UpgradePanel.make_tag(UiIcons.ingredient(material_id), "%d" % needed, GameState.mineral_stock(material_id) >= needed))
	if _site.walled and piece.comfort > 0:
		tags.add_child(UpgradePanel.make_tag(UiIcons.TIP, "+%d%%" % piece.comfort, true))
	var about := _label(17, Color(UiTheme.INK, 0.85))
	about.text = piece.description
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(CARD_WIDTH - 36.0, 54.0)
	column.add_child(about)
	var pick := Button.new()
	pick.name = "Pick"
	pick.add_theme_font_size_override("font_size", 20)
	pick.text = "Escolher" if reason == "" else reason
	pick.disabled = reason != ""
	pick.pressed.connect(func() -> void:
		close()
		piece_chosen.emit(piece))
	column.add_child(pick)
	return card
