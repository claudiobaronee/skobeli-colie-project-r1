class_name DayBoard
extends CanvasLayer
## O quadro do dia, antes de abrir o salão: o jogador escolhe até três pratos
## para o turno entre as receitas que conhece, vê quantas porções a despensa
## dá de cada um, compra ingredientes do fornecedor e melhorias para o salão
## com as moedas do cofre.
## Tudo vem do GameState e volta para ele.

## O jogador apertou "Abrir o salão".
signal open_requested
## Uma melhoria acabou de ser comprada (uma mesa nova já pode aparecer).
signal upgrade_bought(upgrade: UpgradeData)

const PANEL_WIDTH := 1280.0
const FONT_SIZE := 26

var _root: Control
var _title: Label
var _status: Label
var _recipe_list: VBoxContainer
var _pantry_list: GridContainer
var _upgrade_list: GridContainer
var _hint: Label
var _open_button: Button


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func is_open() -> bool:
	return _root.visible


func open() -> void:
	_hint.text = ""
	_refresh()
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_open_button.grab_focus()


func close() -> void:
	_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	# O menu do Esc prende o mouse ao fechar; com o quadro aberto ele precisa
	# continuar solto para clicar.
	if _root.visible and not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Montagem -------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.name = "DayBoard"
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
	column.add_child(_title)
	_status = _label(FONT_SIZE)
	column.add_child(_status)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 48)
	column.add_child(columns)

	var menu_column := VBoxContainer.new()
	menu_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_column.add_theme_constant_override("separation", 10)
	columns.add_child(menu_column)
	var menu_title := _label(32, UiIcons.ACCENT)
	menu_title.text = "Cardápio (até %d pratos)" % GameState.BOARD_SLOTS
	menu_column.add_child(menu_title)
	_recipe_list = VBoxContainer.new()
	_recipe_list.add_theme_constant_override("separation", 8)
	menu_column.add_child(_recipe_list)

	var pantry_column := VBoxContainer.new()
	pantry_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pantry_column.add_theme_constant_override("separation", 10)
	columns.add_child(pantry_column)
	var pantry_title := _label(32, UiIcons.ACCENT)
	pantry_title.text = "Despensa e fornecedor"
	pantry_column.add_child(pantry_title)
	_pantry_list = GridContainer.new()
	_pantry_list.columns = 2
	_pantry_list.add_theme_constant_override("h_separation", 24)
	_pantry_list.add_theme_constant_override("v_separation", 8)
	pantry_column.add_child(_pantry_list)

	var upgrades_title := _label(32, UiIcons.ACCENT)
	upgrades_title.text = "Melhorias"
	column.add_child(upgrades_title)
	_upgrade_list = GridContainer.new()
	_upgrade_list.columns = 2
	_upgrade_list.add_theme_constant_override("h_separation", 24)
	_upgrade_list.add_theme_constant_override("v_separation", 8)
	column.add_child(_upgrade_list)

	var note := _label(22, Color(UiIcons.CREAM, 0.75))
	note.text = "Cada pessoa do grupo come uma porção. Um prato que esgota sai do cardápio no meio do turno, e quem não tem o que pedir vai embora."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = PANEL_WIDTH - 64.0
	column.add_child(note)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 24)
	column.add_child(footer)
	_hint = _label(FONT_SIZE, UiIcons.ACCENT)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_hint)
	_open_button = Button.new()
	_open_button.text = "Abrir o salão"
	_open_button.add_theme_color_override("font_color", UiIcons.INK)
	_open_button.add_theme_color_override("font_hover_color", UiIcons.INK)
	_open_button.add_theme_color_override("font_focus_color", UiIcons.INK)
	_open_button.add_theme_stylebox_override("normal", PauseMenu.box_style(UiIcons.ACCENT, UiIcons.INK, 3, 12, 12))
	_open_button.add_theme_stylebox_override("hover", PauseMenu.box_style(UiIcons.CREAM, UiIcons.INK, 3, 12, 12))
	_open_button.add_theme_stylebox_override("focus", PauseMenu.box_style(UiIcons.ACCENT, UiIcons.CREAM, 3, 12, 12))
	_open_button.pressed.connect(_on_open_pressed)
	footer.add_child(_open_button)


## Põe na tela o que está no GameState.
func _refresh() -> void:
	if _root == null:
		return
	_title.text = "Quadro do dia %d" % GameState.day
	_status.text = "Cofre: $%d     Reputação: %d estrelas" % [GameState.coins, GameState.reputation]

	for child in _recipe_list.get_children():
		child.queue_free()
	var board_full := GameState.menu_board.size() >= GameState.BOARD_SLOTS
	for recipe in Catalog.recipes():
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
		if GameState.knows(recipe.id):
			check.text = "%s   $%d   %d porções" % [recipe.name, recipe.price, GameState.portions_available(recipe)]
			check.button_pressed = GameState.is_on_board(recipe.id)
			check.disabled = board_full and not check.button_pressed
			var recipe_id := recipe.id
			check.toggled.connect(func(_on: bool) -> void:
				GameState.toggle_on_board(recipe_id)
				_refresh.call_deferred())
		else:
			check.text = "%s   (receita da masmorra)" % recipe.name
			check.disabled = true
			icon.modulate = Color(1, 1, 1, 0.3)
		row.add_child(check)

	for child in _pantry_list.get_children():
		child.queue_free()
	for ingredient in Catalog.ingredients():
		var amount := _label(FONT_SIZE)
		amount.text = "%s: %d" % [ingredient.name, GameState.stock(ingredient.id)]
		amount.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pantry_list.add_child(amount)
		var buy := Button.new()
		if ingredient.sold_by_supplier():
			buy.text = "+%d por $%d" % [GameState.SUPPLIER_PACK, GameState.pack_price(ingredient)]
			buy.disabled = GameState.coins < GameState.pack_price(ingredient)
			buy.pressed.connect(func() -> void:
				GameState.buy_pack(ingredient)
				_refresh.call_deferred())
		else:
			buy.text = "só na masmorra"
			buy.disabled = true
		_pantry_list.add_child(buy)

	for child in _upgrade_list.get_children():
		child.queue_free()
	for upgrade in Catalog.upgrades():
		var about := _label(FONT_SIZE)
		about.text = "%s: %s" % [upgrade.name, upgrade.description]
		about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_upgrade_list.add_child(about)
		var buy := Button.new()
		buy.custom_minimum_size.x = 300.0
		if GameState.owns(upgrade.id):
			buy.text = "Comprada"
			buy.disabled = true
		elif GameState.reputation < upgrade.min_reputation:
			buy.text = "Precisa de %d estrelas" % upgrade.min_reputation
			buy.disabled = true
		else:
			buy.text = "Comprar por $%d" % upgrade.cost
			buy.disabled = GameState.coins < upgrade.cost
			buy.pressed.connect(func() -> void:
				if GameState.buy_upgrade(upgrade):
					_hint.text = "%s comprada." % upgrade.name
					upgrade_bought.emit(upgrade)
				_refresh.call_deferred())
		_upgrade_list.add_child(buy)

	_open_button.disabled = GameState.menu_board.is_empty()


func _on_open_pressed() -> void:
	var recipes := GameState.board_recipes()
	if recipes.is_empty():
		_hint.text = "Escolha pelo menos um prato."
		return
	var servable := false
	for recipe in recipes:
		if GameState.portions_available(recipe) > 0:
			servable = true
	if not servable:
		_hint.text = "A despensa não dá nenhuma porção desses pratos."
		return
	close()
	open_requested.emit()


func _label(font_size: int, color: Color = UiIcons.CREAM) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
