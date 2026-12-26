class_name DayNote
extends PanelContainer
## O bilhete do dia, num pergaminho no canto da tela: o evento, o prato em
## alta, quanto se tem de cada ingrediente e onde buscar. Na taverna
## aparece antes de abrir o salão; na masmorra, só com os ingredientes que se
## acham lá (`in_dungeon`).

const WIDTH := 400.0

var in_dungeon := false
var _column: VBoxContainer
var _shown := ""


func _init(p_in_dungeon := false) -> void:
	in_dungeon = p_in_dungeon
	name = "DayNote"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sheet := UiTheme.parchment(0.0)
	sheet.content_margin_left = 28
	sheet.content_margin_right = 28
	sheet.content_margin_top = 22
	sheet.content_margin_bottom = 24
	add_theme_stylebox_override("panel", sheet)
	_column = VBoxContainer.new()
	_column.custom_minimum_size.x = 0.0 if in_dungeon else WIDTH
	_column.add_theme_constant_override("separation", 8)
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)


## `groups` é quantos grupos se espera hoje; `capped`, se faltam mesas para vir
## mais gente. Só refaz o bilhete quando algo mudou.
func show_plan(plan: DayPlan, backpack: Dictionary = {}, groups := 0, capped := false) -> void:
	var list := plan.ingredients(backpack)
	if in_dungeon:
		list = list.filter(func(item: Dictionary) -> bool: return int(item["level"]) > 0)
	var state := str(plan.to_dict(), list, groups, capped, GameState.reputation, Story.goal(), GameState.pantry)
	if state == _shown:
		return
	_shown = state
	for child in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	visible = not in_dungeon or not list.is_empty()
	if not visible:
		return
	var dish := plan.recipe()
	if in_dungeon:
		_text("Em alta: %s" % dish.name.to_lower(), 24, dish.icon)
	else:
		_column.add_child(UiTheme.title_label("Hoje no restaurante", 32, UiIcons.INK, null, false))
		_text(Story.goal(), 23, UiIcons.SCROLL)
		if not plan.event_id.is_empty():
			_text(String(plan.event()["name"]), 28, UiIcons.STAR)
			_text(String(plan.event()["text"]), 21)
		if dish != null:
			_text("Hoje o prato %s está em alta!" % dish.name.to_lower().trim_prefix("prato "), 26, dish.icon)
			_text("Muita gente vai pedir, e ele vale $%d em vez de $%d." % [plan.price_of(dish), dish.price], 21)
	for item in list:
		_ingredient(item)
	if not in_dungeon:
		_text("Hoje devem vir cerca de %d grupos de clientes. No meio do turno, eles chegam mais juntos." % groups, 21, UiIcons.PERSON)
		var fame := Reputation.fame(GameState.reputation)
		if Reputation.fame_level(GameState.reputation) > 0:
			var dishes := int(fame["dishes"])
			_text("Fama: %s. Os clientes têm mais pressa%s." % [fame["name"], " e esperam %d pratos na lousa" % dishes if dishes > 1 else ""], 21, UiIcons.STAR)
		var spoiling := {}
		for ingredient_id: String in GameState.pantry:
			if GameState.spoiling_today(ingredient_id) > 0:
				spoiling[ingredient_id] = GameState.spoiling_today(ingredient_id)
		if not spoiling.is_empty():
			_text("Estraga no fim do dia: %s." % GameState.items_text(spoiling), 21, UiIcons.CLOCK)
		if capped and FirstDays.is_open("construir"):
			_text("Viria mais gente se houvesse mais mesas.", 21)
	reset_size.call_deferred()


func _ingredient(item: Dictionary) -> void:
	var text := "%s: tem %d" % [Catalog.item_name(String(item["id"])), int(item["have"])]
	if not in_dungeon and FirstDays.is_open("lojas"):
		var level := int(item["level"])
		var place := String(item["place"])
		var source := String(DungeonLevels.get_level(level)["name"]) if level > 0 else ""
		if not place.is_empty():
			source += (" ou " if level > 0 else "") + place
		var shop := Catalog.shop_selling(String(item["id"]))
		if shop != null:
			source += (" ou " if not source.is_empty() else "") + "com %s, %s" % [shop.owner_name, shop.where]
		text += " (%s)" % source
	_text(text, 21, UiIcons.ingredient(String(item["id"])))


func _text(text: String, font_size: int, icon: Texture2D = null) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon != null:
		var picture := TextureRect.new()
		picture.texture = icon
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.custom_minimum_size = Vector2.ONE * (float(font_size) + 8.0)
		picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(picture)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", UiIcons.INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not in_dungeon:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_column.add_child(row)
