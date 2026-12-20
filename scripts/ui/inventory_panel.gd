class_name InventoryPanel
extends TavernPanel
## A tela de personagem e inventário, que abre e fecha com Tab (a ação
## "inventario") em qualquer lugar: na taverna, antes e durante o turno, e na
## masmorra. O jogo pausa enquanto ela está aberta.
##
## À esquerda, o boneco girando com o que está vestido e, em volta dele, os
## espaços (elmo, peitoral, escudo, botas e a espada); embaixo, o que isso dá
## na masmorra e o bônus de set. À direita, em abas: as peças achadas (um
## clique veste ou tira), a mochila da expedição, a despensa, as receitas e
## o Craft, onde se fabricam picaretas, espadas e tochas com os minerais.

## A armadura vestida mudou (quem abriu a tela veste o boneco de novo).
signal changed
## Fabricou uma ferramenta na aba Craft (ela já está na barra de 1 a 9).
signal crafted(item: ToolData)

const WIDTH := 1560.0
const LEFT_WIDTH := 560.0
const PREVIEW_SIZE := Vector2i(300, 360)
const SLOT_SIZE := 92.0
const CARD_SIZE := Vector2(282.0, 104.0)
const TAB_HEIGHT := 600.0
const SPIN_SPEED := 0.45
const TABS := ["Equipamento", "Mochila", "Despensa", "Receitas", "Craft"]

## Quem abriu diz se a tela pode abrir agora (por exemplo, não com outro
## painel aberto). Sem nada, sempre pode.
var can_open: Callable
## A expedição em curso (na masmorra); na taverna fica null.
var run: DungeonRun

var _preview_model: Node3D
var _preview_pivot: Node3D
var _left_slots: VBoxContainer
var _right_slots: VBoxContainer
var _stats: GridContainer
var _set_line: Label
var _tabs: TabContainer
var _pages: Dictionary = {}
var _paused_here := false


func _panel_title() -> String:
	return "Personagem e inventário"


func _panel_width() -> float:
	return WIDTH


func _panel_theme() -> Theme:
	var theme := super()
	# As dicas de mouse são montadas pelos botões (TipButton), com o
	# pergaminho e a margem delas; a moldura padrão some.
	theme.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
	return theme


# --- Abrir e fechar -------------------------------------------------------------

func open() -> void:
	_paused_here = not get_tree().paused
	get_tree().paused = true
	super()
	_tabs.current_tab = 1 if run != null else 0


func close() -> void:
	if not is_open():
		return
	super()
	if _paused_here:
		get_tree().paused = false
	_paused_here = false


func toggle() -> void:
	if is_open():
		close()
	elif not get_tree().paused and (not can_open.is_valid() or bool(can_open.call())):
		open()


## Tab abre e fecha; Esc também fecha. A tela vem depois do menu do Esc na
## árvore, então recebe as teclas antes dele.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if is_open() and (key.physical_keycode == KEY_ESCAPE or key.is_action_pressed("inventario")):
		get_viewport().set_input_as_handled()
		close()
	elif not is_open() and key.is_action_pressed("inventario"):
		get_viewport().set_input_as_handled()
		toggle()


func _process(delta: float) -> void:
	if not is_open():
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _preview_pivot != null:
		_preview_pivot.rotation.y += SPIN_SPEED * delta


# --- Montagem -------------------------------------------------------------------

func _build_content() -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	_content.add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LEFT_WIDTH
	left.add_theme_constant_override("separation", 10)
	columns.add_child(left)
	var doll := HBoxContainer.new()
	doll.add_theme_constant_override("separation", 12)
	doll.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(doll)
	_left_slots = _slot_column()
	doll.add_child(_left_slots)
	var stage_frame := PanelContainer.new()
	stage_frame.add_theme_stylebox_override("panel", UiTheme.parchment(10))
	var stage := ArmorPanel.make_stage(PREVIEW_SIZE)
	_preview_pivot = stage["pivot"]
	_preview_model = stage["model"]
	stage_frame.add_child(stage["control"])
	doll.add_child(stage_frame)
	_right_slots = _slot_column()
	doll.add_child(_right_slots)

	_stats = GridContainer.new()
	_stats.columns = 2
	_stats.add_theme_constant_override("h_separation", 18)
	_stats.add_theme_constant_override("v_separation", 4)
	left.add_child(_stats)
	_set_line = _label(22, _accent_color())
	_set_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_line.custom_minimum_size.x = LEFT_WIDTH
	left.add_child(_set_line)

	_tabs = TabContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.custom_minimum_size.y = TAB_HEIGHT
	_tabs.add_theme_font_size_override("font_size", 26)
	columns.add_child(_tabs)
	for title: String in TABS:
		var scroll := ScrollContainer.new()
		scroll.name = title
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_tabs.add_child(scroll)
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 10)
		scroll.add_child(page)
		_pages[title] = page


func _slot_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	return column


# --- Conteúdo -------------------------------------------------------------------

func _refresh() -> void:
	ArmorLook.apply(_preview_model, GameState.equipped_armor(), false)
	_clear(_left_slots)
	_clear(_right_slots)
	_left_slots.add_child(_slot_tile("head"))
	_left_slots.add_child(_slot_tile("chest"))
	_right_slots.add_child(_slot_tile("shield"))
	_right_slots.add_child(_slot_tile("feet"))
	_right_slots.add_child(_weapon_tile())
	_refresh_stats()
	_fill_equipment(_pages["Equipamento"])
	_fill_backpack(_pages["Mochila"])
	_fill_pantry(_pages["Despensa"])
	_fill_recipes(_pages["Receitas"])
	_fill_craft(_pages["Craft"])


## Um espaço do boneco: o ícone da peça vestida (ou apagado, se vazio) e o
## nome embaixo. Clicar tira a peça.
func _slot_tile(slot_key: String) -> Control:
	var piece := GameState.equipped_piece(slot_key)
	var slot := ArmorData.slot_from_key(slot_key)
	var tile := _tile(UiIcons.armor_slot(slot), piece.name if piece != null else ArmorData.SLOT_NAMES[slot], piece != null)
	var button: Button = tile.get_child(0)
	if piece != null:
		button.tooltip_text = "%s\n%s\n%s\nClique para tirar." % [piece.name, Catalog.armor_set_name(piece.set_id), piece.describe()]
		button.pressed.connect(_unequip.bind(slot_key))
	else:
		button.tooltip_text = "%s: nada vestido.\nAs peças vêm da masmorra." % ArmorData.SLOT_NAMES[slot]
	return tile


func _weapon_tile() -> Control:
	var damage := _sword_damage()
	var tile := _tile(UiIcons.SWORD, "Espada", true)
	var button: Button = tile.get_child(0)
	button.tooltip_text = "Espada do explorador\nTira %d por golpe." % damage
	return tile


func _tile(texture: Texture2D, caption: String, filled: bool) -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	var button := TipButton.new()
	button.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
	button.icon = texture
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_stylebox_override("normal", UiTheme.leather(14))
	button.add_theme_stylebox_override("hover", UiTheme.leather(12))
	button.add_theme_stylebox_override("pressed", UiTheme.leather(14))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if not filled:
		button.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.28))
		button.add_theme_color_override("icon_hover_color", Color(1, 1, 1, 0.4))
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(button)
	var label := _label(16, _text_color() if filled else Color(_text_color(), 0.55))
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.x = SLOT_SIZE + 26.0
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	column.add_child(label)
	return column


func _refresh_stats() -> void:
	_clear(_stats)
	var stats := GameState.armor_stats()
	var hearts := float(stats["hearts"])
	var hearts_text := "%d corações" % int(hearts)
	if run != null and run.explorer != null:
		hearts_text = "%s de %d corações" % [_number(run.explorer.health), int(run.explorer.max_health)]
	_stat_row(UiIcons.TIP, hearts_text)
	var reduction := roundi(float(stats["reduction"]) * 100.0)
	_stat_row(UiIcons.CHESTPLATE, "%d%% menos dano" % reduction if reduction > 0 else "Sem redução de dano")
	var block := float(stats["block"])
	_stat_row(UiIcons.SHIELD, "Escudo segura %d%% de frente" % roundi(block * 100.0) if block > 0.0 else "Sem escudo")
	_stat_row(UiIcons.SWORD, "Espada tira %d por golpe" % _sword_damage())
	_stat_row(UiIcons.TORCH, "Tocha dura %d s" % roundi(DungeonRun.TORCH_TIME + float(stats["torch"])))
	var dash := maxf(Explorer.DASH_COOLDOWN - float(stats["dash_cooldown"]), 0.15)
	_stat_row(UiIcons.DASH, "Dash recarrega em %s s" % _number(dash))
	_set_line.text = _set_text(stats)


func _stat_row(texture: Texture2D, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_icon(texture, 28.0))
	var label := _label(21)
	label.text = text
	row.add_child(label)
	_stats.add_child(row)


## O set completo, ou o set mais perto de ficar completo e quantas peças faltam.
func _set_text(stats: Dictionary) -> String:
	if String(stats["set"]) != "":
		return "Set completo, %s: %s." % [Catalog.armor_set_name(stats["set"]), Catalog.ARMOR_SETS[stats["set"]]["bonus"]]
	var best := ""
	var best_count := 0
	for set_id in Catalog.ARMOR_SETS:
		var count := 0
		for piece in Catalog.armor_set_pieces(set_id):
			if GameState.is_equipped(piece.id):
				count += 1
		if count > best_count:
			best = set_id
			best_count = count
	if best == "":
		return "Vista as quatro peças do mesmo set para ganhar o bônus dele."
	var missing := 4 - best_count
	return "%s: %d de 4 peças. %s para: %s." % [Catalog.armor_set_name(best), best_count,
			"Falta 1" if missing == 1 else "Faltam %d" % missing, String(Catalog.ARMOR_SETS[best]["bonus"]).to_lower()]


func _fill_equipment(page: VBoxContainer) -> void:
	_clear(page)
	var any := false
	for set_id in Catalog.ARMOR_SETS:
		var owned: Array[ArmorData] = []
		for piece in Catalog.armor_set_pieces(set_id):
			if GameState.owns_armor(piece.id):
				owned.append(piece)
		if owned.is_empty():
			continue
		any = true
		var heading := _heading(Catalog.armor_set_name(set_id), "%d de 4 achadas · set completo: %s" % [owned.size(), Catalog.ARMOR_SETS[set_id]["bonus"]])
		page.add_child(heading)
		var grid := _card_grid()
		page.add_child(grid)
		for piece in owned:
			grid.add_child(_armor_card(piece))
	if not any:
		page.add_child(_empty_note("Nenhuma peça de armadura ainda. Elas caem dos esqueletos guerreiros e estão no baú do fundo da masmorra."))


func _armor_card(piece: ArmorData) -> Control:
	var worn := GameState.is_equipped(piece.id)
	var card := _card(UiIcons.armor_slot(piece.slot), piece.name, ("Vestido · " if worn else "") + piece.describe(), true)
	card.tooltip_text = "%s (%s)\n%s\n%s" % [piece.name, piece.slot_name(), Catalog.armor_set_name(piece.set_id), piece.describe()] \
			+ ("\nClique para tirar." if worn else "\nClique para vestir.")
	if worn:
		card.add_theme_stylebox_override("normal", _worn_style())
		card.add_theme_stylebox_override("hover", _worn_style())
		card.pressed.connect(_unequip.bind(piece.slot_key()))
	else:
		card.pressed.connect(_equip.bind(piece.id))
	return card


func _fill_backpack(page: VBoxContainer) -> void:
	_clear(page)
	if run == null:
		page.add_child(_empty_note("A mochila só vai junto na masmorra: desça pela caverna e o que você pegar aparece aqui."))
		return
	if run.backpack.is_empty() and run.found_recipes.is_empty() and run.found_armor.is_empty():
		page.add_child(_empty_note("A mochila ainda está vazia. Os esqueletos derrubam ingredientes e o baú fica na sala mais funda."))
		return
	page.add_child(_heading("Nesta descida", "Sobe com você pela escada (desmaiando, volta só a metade dos ingredientes)"))
	var grid := _card_grid()
	page.add_child(grid)
	for ingredient_id in run.backpack:
		grid.add_child(_ingredient_card(ingredient_id, int(run.backpack[ingredient_id])))
	for recipe_id in run.found_recipes:
		var recipe := Catalog.recipe(recipe_id)
		if recipe != null:
			var card := _card(UiIcons.SCROLL, "Pergaminho", recipe.name, false)
			card.tooltip_text = "Pergaminho de receita: %s\nVocê aprende ao voltar para a taverna." % recipe.name
			grid.add_child(card)
	for armor_id in run.found_armor:
		var piece := Catalog.armor(armor_id)
		if piece != null:
			var card := _card(UiIcons.armor_slot(piece.slot), piece.name, "Nova · " + piece.describe(), false)
			card.tooltip_text = "%s\n%s\n%s\nJá dá para vestir na aba Equipamento." % [piece.name, Catalog.armor_set_name(piece.set_id), piece.describe()]
			grid.add_child(card)


func _fill_pantry(page: VBoxContainer) -> void:
	_clear(page)
	var grid := _card_grid()
	for ingredient in Catalog.ingredients():
		var amount := GameState.stock(ingredient.id)
		if amount > 0:
			grid.add_child(_ingredient_card(ingredient.id, amount))
	if grid.get_child_count() == 0:
		grid.free()
		page.add_child(_empty_note("A despensa está vazia. Compre na lousa do cardápio ou traga da masmorra."))
		_fill_minerals(page)
		return
	page.add_child(_heading("Na despensa da taverna", "Cada prato do cardápio gasta o que a receita pede"))
	page.add_child(grid)
	_fill_minerals(page)


## A pedra (e os minérios, no futuro) guardada, embaixo da despensa.
func _fill_minerals(page: VBoxContainer) -> void:
	var grid := _card_grid()
	for mineral in Catalog.minerals():
		var amount := GameState.mineral_stock(mineral.id)
		if amount > 0:
			grid.add_child(_ingredient_card(mineral.id, amount))
	if grid.get_child_count() == 0:
		grid.free()
		return
	page.add_child(_heading("Minerais", "O que veio das paredes mineradas da masmorra"))
	page.add_child(grid)


func _ingredient_card(ingredient_id: String, amount: int) -> Control:
	var ingredient := Catalog.ingredient(ingredient_id)
	var title := Catalog.item_name(ingredient_id)
	var card := _card(UiIcons.ingredient(ingredient_id), title, "× %d" % amount, false)
	var origin := "Vem do fornecedor por $%d o pacote." % ingredient.supplier_price if ingredient != null and ingredient.sold_by_supplier() \
			else "Não se compra: só na masmorra."
	if Catalog.mineral(ingredient_id) != null:
		origin = "Sai das paredes de rocha da masmorra, minerando."
	card.tooltip_text = "%s × %d\n%s" % [title, amount, origin]
	return card


func _fill_recipes(page: VBoxContainer) -> void:
	_clear(page)
	page.add_child(_heading("Receitas", "As conhecidas entram na lousa do cardápio"))
	var grid := _card_grid()
	page.add_child(grid)
	for recipe in Catalog.recipes():
		var known := GameState.knows(recipe.id)
		var found := run != null and run.found_recipes.has(recipe.id)
		var parts: PackedStringArray = []
		for ingredient_id in recipe.ingredients:
			var ingredient := Catalog.ingredient(ingredient_id)
			parts.append("%d %s" % [recipe.ingredients[ingredient_id], ingredient.name.to_lower() if ingredient != null else ingredient_id])
		var texture: Texture2D = recipe.icon if recipe.icon != null else UiIcons.PLATE
		var card: Button
		if known:
			card = _card(texture, recipe.name, "$%d · %s" % [recipe.price, ", ".join(parts)], false)
			card.tooltip_text = "%s\nPreço: $%d · preparo %d s\nLeva: %s" % [recipe.name, recipe.price, roundi(recipe.prep_time), ", ".join(parts)]
		elif found:
			card = _card(UiIcons.SCROLL, recipe.name, "Pergaminho na mochila", false)
			card.tooltip_text = "%s\nO pergaminho está na mochila: você aprende ao voltar." % recipe.name
		else:
			card = _card(UiIcons.SCROLL, "???", "Receita trancada", false)
			card.tooltip_text = "Uma receita que você ainda não conhece.\nDizem que o pergaminho está na masmorra."
			card.modulate = Color(1, 1, 1, 0.6)
		grid.add_child(card)


## O Craft: os minerais que dá para gastar (mochila e baú de casa), a barra
## de 1 a 9 como está e um cartão por ferramenta; clicar fabrica.
func _fill_craft(page: VBoxContainer) -> void:
	_clear(page)
	var backpack: Dictionary = run.backpack if run != null else {}
	var stock_parts: PackedStringArray = []
	for mineral in Catalog.minerals():
		stock_parts.append("%s %d" % [mineral.name, GameState.craft_stock(mineral.id, backpack)])
	page.add_child(_heading("Craft", "Gasta primeiro da mochila, depois do baú de casa · " + " · ".join(stock_parts)))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	for i in range(GameState.HOTBAR_SIZE):
		var item := GameState.hotbar_tool(i)
		var tile := _tile(item.icon if item != null else UiIcons.BACKPACK, str(i + 1), item != null)
		var button: Button = tile.get_child(0)
		button.custom_minimum_size = Vector2(64, 64)
		if item != null:
			button.tooltip_text = "%d · %s\n%s" % [i + 1, item.name, item.describe()] + ("\nSobram %d." % GameState.tool_count(item.id) if item.stacks() else "")
		else:
			button.tooltip_text = "%d · vazio\nO que você fabrica entra no primeiro espaço vazio." % (i + 1)
		(tile.get_child(1) as Label).custom_minimum_size.x = 64.0
		bar.add_child(tile)
	page.add_child(bar)
	var grid := _card_grid()
	page.add_child(grid)
	var items := Catalog.tools()
	items.sort_custom(func(a: ToolData, b: ToolData) -> bool: return a.order < b.order)
	for item in items:
		if not item.is_craftable():
			continue
		var reason := GameState.why_not_craft(item, backpack)
		var owned := GameState.tool_count(item.id)
		var status := "Pronto para fabricar" if reason.is_empty() else reason
		if item.stacks() and owned > 0:
			status += " · tem %d" % owned
		var card := _card(item.icon, item.name + (" × %d" % item.makes if item.makes > 1 else ""), "%s · %s" % [item.recipe_text(), status], reason.is_empty())
		card.name = "Craft_" + item.id
		card.tooltip_text = "%s\n%s\nLeva: %s\n%s" % [item.name, item.describe(), item.recipe_text(), "Clique para fabricar." if reason.is_empty() else reason]
		if reason.is_empty():
			card.pressed.connect(_craft.bind(item))
		else:
			card.modulate = Color(1, 1, 1, 0.6)
		grid.add_child(card)


func _craft(item: ToolData) -> void:
	var backpack: Dictionary = run.backpack if run != null else {}
	if GameState.craft(item, backpack):
		crafted.emit(item)
		_refresh()


# --- Peças ----------------------------------------------------------------------

func _card_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	return grid


## Um cartão de pergaminho com ícone, título e uma linha; é um botão (para a
## dica do mouse e, nas peças de armadura, para vestir).
func _card(texture: Texture2D, title: String, line: String, clickable: bool) -> Button:
	var card := TipButton.new()
	card.custom_minimum_size = CARD_SIZE
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if clickable else Control.CURSOR_ARROW
	var paper := UiTheme.parchment(10)
	card.add_theme_stylebox_override("normal", paper)
	card.add_theme_stylebox_override("pressed", paper)
	card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	card.add_theme_stylebox_override("hover", _hover_style() if clickable else paper)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12.0
	row.offset_right = -10.0
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var icon := _icon(texture, 52.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var text := VBoxContainer.new()
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 0)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var name_label := _label(20, UiTheme.INK)
	name_label.text = title
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(name_label)
	var detail := _label(16, Color(UiTheme.INK, 0.78))
	detail.text = line
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.max_lines_visible = 2
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(detail)
	return card


func _heading(title: String, note: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(UiTheme.title_label(title, 28, _accent_color()))
	var label := _label(18, Color(_text_color(), 0.75))
	label.text = note
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(label)
	return row


func _empty_note(text: String) -> Label:
	var label := _label(22, Color(_text_color(), 0.8))
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 700.0
	return label


func _icon(texture: Texture2D, icon_size: float) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(icon_size, icon_size)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


func _hover_style() -> StyleBox:
	var style := UiTheme.parchment(10).duplicate() as StyleBoxTexture
	style.modulate_color = Color(1.08, 1.04, 0.92)
	return style


func _worn_style() -> StyleBox:
	var style := UiTheme.parchment(10).duplicate() as StyleBoxTexture
	style.modulate_color = Color(1.0, 0.86, 0.55)
	return style


# --- Vestir ---------------------------------------------------------------------

func _equip(armor_id: String) -> void:
	var piece := Catalog.armor(armor_id)
	if GameState.equip_armor(armor_id):
		_hint.text = "%s: vestido." % piece.name
		changed.emit()
	_refresh_all.call_deferred()


func _unequip(slot_key: String) -> void:
	var piece := GameState.equipped_piece(slot_key)
	if piece == null:
		return
	GameState.unequip_armor(slot_key)
	_hint.text = "%s: guardado." % piece.name
	changed.emit()
	_refresh_all.call_deferred()


func _sword_damage() -> int:
	return Explorer.ATTACK_DAMAGE + int(GameState.armor_stats()["damage"])


func _number(value: float) -> String:
	var text := "%.1f" % value
	if text.ends_with(".0"):
		text = text.substr(0, text.length() - 2)
	return text.replace(".", ",")


## Botão com a dica do mouse num pedaço de pergaminho, com margem em volta
## do texto (a moldura padrão das dicas não dá margem a uma textura).
class TipButton extends Button:
	func _make_custom_tooltip(for_text: String) -> Object:
		var paper := PanelContainer.new()
		# A borda queimada do pergaminho é transparente: a margem desconta ela.
		var style := UiTheme.parchment(24)
		style.content_margin_left = 32.0
		style.content_margin_right = 32.0
		paper.add_theme_stylebox_override("panel", style)
		var label := Label.new()
		label.text = for_text
		label.add_theme_font_override("font", UiTheme.body_font())
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", UiTheme.INK)
		paper.add_child(label)
		return paper
