class_name WorkbenchPanel
extends TavernPanel
## A bancada de trabalho, do lado de fora da taverna: onde se fabricam as
## picaretas, as espadas e as tochas com os minerais trazidos da masmorra (o
## que está no baú de casa, GameState.minerals). Em cima, o estoque e a barra
## de 1 a 9 como está; embaixo, um cartão por ferramenta (ToolData), e
## clicar num cartão pronto fabrica (GameState.craft). O que se fabrica
## entra no primeiro espaço vazio da barra.

## Fabricou uma ferramenta (ela já está na barra de 1 a 9).
signal crafted(item: ToolData)

const WIDTH := 1240.0
const CARD_SIZE := Vector2(372.0, 112.0)
const SLOT_SIZE := 78.0

var _stock: HBoxContainer
var _bar: HBoxContainer
var _cards: GridContainer


func _panel_title() -> String:
	return "Bancada de trabalho"


func _panel_width() -> float:
	return WIDTH


func _panel_theme() -> Theme:
	var theme := super()
	theme.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
	return theme


func _build_content() -> void:
	_stock = HBoxContainer.new()
	_stock.add_theme_constant_override("separation", 22)
	_content.add_child(_stock)
	var bar_title := UiTheme.title_label("Barra de 1 a 9", 28, _accent_color())
	_content.add_child(bar_title)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 8)
	_content.add_child(_bar)
	_content.add_child(UiTheme.title_label("Fabricar", 28, _accent_color()))
	_cards = GridContainer.new()
	_cards.columns = 3
	_cards.add_theme_constant_override("h_separation", 12)
	_cards.add_theme_constant_override("v_separation", 12)
	_content.add_child(_cards)
	var note := _label(19, Color(_text_color(), 0.75))
	note.text = "Os minerais vêm da masmorra: cave a rocha e traga na mochila. Na masmorra, troque o que está na mão com 1 a 9 ou a rodinha do mouse."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = WIDTH - 80.0
	_content.add_child(note)


func _refresh() -> void:
	_clear(_stock)
	var stock_label := _label(22, _text_color())
	stock_label.text = "No baú de casa:"
	_stock.add_child(stock_label)
	for mineral in Catalog.minerals():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(_icon(mineral.icon, 34.0))
		var amount := _label(22, _text_color())
		amount.text = "%s %d" % [mineral.name, GameState.mineral_stock(mineral.id)]
		row.add_child(amount)
		_stock.add_child(row)
	_clear(_bar)
	for i in range(GameState.HOTBAR_SIZE):
		_bar.add_child(_slot(i))
	_clear(_cards)
	var items := Catalog.tools()
	items.sort_custom(func(a: ToolData, b: ToolData) -> bool: return a.order < b.order)
	for item in items:
		if item.is_craftable():
			_cards.add_child(_card(item))


## Um espaço da barra: o ícone do que está nele e o número da tecla.
func _slot(index: int) -> Control:
	var item := GameState.hotbar_tool(index)
	var button := InventoryPanel.TipButton.new()
	button.name = "Slot_%d" % (index + 1)
	button.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	button.focus_mode = Control.FOCUS_NONE
	button.icon = item.icon if item != null else null
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, UiTheme.leather(12))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if item != null:
		button.tooltip_text = "%d · %s\n%s" % [index + 1, item.name, item.describe()] + ("\nTem %d." % GameState.tool_count(item.id) if item.stacks() else "")
	else:
		button.tooltip_text = "%d · vazio\nO que você fabrica entra no primeiro espaço vazio." % (index + 1)
	var number := _label(16, Color(_text_color(), 0.85))
	number.text = str(index + 1)
	number.position = Vector2(6, 2)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(number)
	if item != null and item.stacks():
		var count := _label(18, _text_color())
		count.text = str(GameState.tool_count(item.id))
		count.position = Vector2(SLOT_SIZE - 26, SLOT_SIZE - 28)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(count)
	return button


## Um cartão de pergaminho por ferramenta: ícone, nome, receita e se dá para
## fabricar agora. Pronto, ele é clicável.
func _card(item: ToolData) -> Button:
	var reason := GameState.why_not_craft(item, {})
	var owned := GameState.tool_count(item.id)
	var status := "Pronto para fabricar" if reason.is_empty() else reason
	if item.stacks() and owned > 0:
		status += " · tem %d" % owned
	var card := InventoryPanel.TipButton.new()
	card.name = "Craft_" + item.id
	card.custom_minimum_size = CARD_SIZE
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if reason.is_empty() else Control.CURSOR_ARROW
	var paper := UiTheme.parchment(10)
	var hover := paper.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.08, 1.04, 0.92)
	card.add_theme_stylebox_override("normal", paper)
	card.add_theme_stylebox_override("pressed", paper)
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	card.add_theme_stylebox_override("hover", hover if reason.is_empty() else paper)
	card.tooltip_text = "%s\n%s\nLeva: %s\n%s" % [item.name, item.describe(), item.recipe_text(), "Clique para fabricar." if reason.is_empty() else reason]
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14.0
	row.offset_right = -10.0
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var icon := _icon(item.icon, 58.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var title := _label(22, UiTheme.INK)
	title.text = item.name + (" × %d" % item.makes if item.makes > 1 else "")
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(title)
	var detail := _label(17, Color(UiTheme.INK, 0.78))
	detail.text = "%s · %s" % [item.recipe_text(), status]
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.max_lines_visible = 2
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(detail)
	if reason.is_empty():
		card.pressed.connect(craft.bind(item))
	else:
		card.modulate = Color(1, 1, 1, 0.6)
	return card


## Fabrica a ferramenta com o que está no baú de casa.
func craft(item: ToolData) -> bool:
	if not GameState.craft(item, {}):
		return false
	crafted.emit(item)
	_hint.text = "%s pronta: está na barra de 1 a 9." % item.name if not item.stacks() else "+%d %s." % [item.makes, item.name.to_lower()]
	_refresh_all()
	return true


func _icon(texture: Texture2D, icon_size: float) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(icon_size, icon_size)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image
