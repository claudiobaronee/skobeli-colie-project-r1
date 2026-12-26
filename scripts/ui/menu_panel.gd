class_name MenuPanel
extends TavernPanel
## A lousa do cardápio, na parede da taverna: o jogador escolhe até três
## pratos para o turno entre as receitas que conhece, vê quantas porções a
## despensa dá de cada um, o que estraga hoje e quem vende cada ingrediente.

var _recipe_list: VBoxContainer
var _pantry_list: GridContainer


func _panel_title() -> String:
	return "Lousa do cardápio"


## Um quadro-negro de verdade: ardósia, moldura de madeira e tudo a giz.
func _panel_style() -> StyleBox:
	return UiTheme.chalkboard(52)


func _text_color() -> Color:
	return UiTheme.CHALK


func _accent_color() -> Color:
	return Color("f6e7a1")


func _heading_font() -> Font:
	return UiTheme.chalk_font()


func _panel_theme() -> Theme:
	var theme := PauseMenu.make_theme()
	theme.default_font = UiTheme.chalk_font()
	for type in ["Label", "CheckBox"]:
		theme.set_color("font_color", type, UiTheme.CHALK)
		theme.set_constant("outline_size", type, 0)
	theme.set_color("font_disabled_color", "CheckBox", Color(UiTheme.CHALK, 0.4))
	theme.set_color("font_hover_color", "CheckBox", _accent_color())
	theme.set_color("font_pressed_color", "CheckBox", _accent_color())
	theme.set_color("font_hover_pressed_color", "CheckBox", _accent_color())
	return theme


func _build_content() -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 48)
	_content.add_child(columns)

	var menu_column := VBoxContainer.new()
	menu_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_column.add_theme_constant_override("separation", 10)
	columns.add_child(menu_column)
	menu_column.add_child(_section("Cardápio (até %d pratos)" % GameState.BOARD_SLOTS))
	_recipe_list = VBoxContainer.new()
	_recipe_list.add_theme_constant_override("separation", 8)
	menu_column.add_child(_recipe_list)

	var pantry_column := VBoxContainer.new()
	pantry_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pantry_column.add_theme_constant_override("separation", 10)
	columns.add_child(pantry_column)
	pantry_column.add_child(_section("Despensa"))
	_pantry_list = _grid()
	_pantry_list.add_theme_constant_override("v_separation", 2)
	pantry_column.add_child(_pantry_list)

	var note := _label(24, Color(_text_color(), 0.75))
	note.text = "Cada pessoa do grupo come uma porção. Um prato que esgota sai do cardápio no meio do turno, e quem não tem o que pedir vai embora."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	menu_column.add_child(note)


func _refresh() -> void:
	_clear(_recipe_list)
	var board_full := GameState.menu_board.size() >= GameState.BOARD_SLOTS
	var board := GameState.board_recipes()
	var odds := OrderOdds.new(Menu.from_board(board), GameState.day_plan)
	var hidden := 0
	for recipe in Catalog.recipes():
		if recipe.drink:
			continue
		if not GameState.knows(recipe.id):
			# As que faltam descobrir viram uma linha só, para a lousa caber na tela.
			hidden += 1
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_recipe_list.add_child(row)
		var icon := TextureRect.new()
		icon.texture = recipe.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(44, 44)
		row.add_child(icon)
		var check := CheckBox.new()
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		check.text = "%s   $%d   %d porções" % [recipe.name, recipe.price, GameState.portions_available(recipe)]
		var details: PackedStringArray = []
		if recipe.id == GameState.day_plan.recipe_id:
			details.append("Em alta: hoje vale $%d" % GameState.day_plan.price_of(recipe))
		if GameState.is_on_board(recipe.id):
			details.append("chance de pedirem: %d%%" % roundi(odds.chance_today(recipe.id, GameState.usable_pantry()) * 100.0))
		if not details.is_empty():
			var line := ", ".join(details)
			check.text += "\n" + line.left(1).to_upper() + line.substr(1)
		check.button_pressed = GameState.is_on_board(recipe.id)
		check.disabled = board_full and not check.button_pressed
		var recipe_id := recipe.id
		check.toggled.connect(func(_on: bool) -> void:
			GameState.toggle_on_board(recipe_id)
			_refresh_all.call_deferred())
		row.add_child(check)
	var expected := int(Reputation.fame(GameState.reputation)["dishes"])
	if expected > 1:
		var fame := _label(24, _accent_color())
		fame.text = "Com a sua fama, os clientes esperam %d pratos na lousa." % expected
		fame.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_recipe_list.add_child(fame)
	if hidden > 0:
		var more := _label(24, Color(_text_color(), 0.6))
		more.text = "Mais %d receitas por descobrir: na masmorra, na floresta e no rio." % hidden
		more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_recipe_list.add_child(more)
	if GameState.knows(Drink.TEA_RECIPE):
		var tea := _label(24, Color(_text_color(), 0.75))
		tea.text = "%s: $%d por pessoa, %d rodadas. Sai da chaleira, perto do barril." % [Drink.tea().name, Drink.tea().price, GameState.portions_available(Drink.tea())]
		_recipe_list.add_child(tea)

	_clear(_pantry_list)
	for ingredient in Catalog.ingredients():
		if not ingredient.common and GameState.stock(ingredient.id) <= 0:
			continue
		var amount := _label(FONT_SIZE)
		amount.text = "%s: %d" % [ingredient.name, GameState.stock(ingredient.id)]
		var spoiling := GameState.spoiling_today(ingredient.id)
		if spoiling > 0:
			amount.text += " (%d %s hoje)" % [spoiling, "estragam" if spoiling > 1 else "estraga"]
		amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pantry_list.add_child(amount)
		var source := _label(FONT_SIZE, Color(_text_color(), 0.55))
		var shop := Catalog.shop_selling(ingredient.id)
		source.text = shop.owner_name if ingredient.common and shop != null else ingredient.origin()
		source.visible = FirstDays.is_open("lojas")
		source.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_pantry_list.add_child(source)
