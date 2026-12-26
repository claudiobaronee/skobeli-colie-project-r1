class_name InventoryPanel
extends TavernPanel
## A tela de personagem e inventário, que abre e fecha com Tab (a ação
## "inventario") em qualquer lugar: na taverna, antes e durante o turno, e na
## masmorra. O jogo pausa enquanto ela está aberta.
##
## À esquerda, o boneco girando com o que está vestido e, em volta dele, os
## espaços (elmo, peitoral, escudo, botas e o que está na mão); embaixo, o que
## isso dá na masmorra e o bônus de set. À direita, em abas: a mochila (a barra
## de 1 a 9, todas as armas e ferramentas, as flechas e o que se pegou nesta
## descida), as peças de armadura achadas (um clique veste ou tira), a despensa
## e as receitas. É a mesma mochila em todo lugar.
## As ferramentas se fabricam na bancada de trabalho (WorkbenchPanel).

## A armadura vestida mudou (quem abriu a tela veste o boneco de novo).
signal changed
## A barra de 1 a 9 mudou.
signal bar_changed

const BAR_SLOT := 84.0
const WIDTH := 1560.0
const LEFT_WIDTH := 560.0
const PREVIEW_SIZE := Vector2i(300, 360)
const SLOT_SIZE := 92.0
const CARD_SIZE := Vector2(282.0, 104.0)
const TAB_HEIGHT := 600.0
const SPIN_SPEED := 0.45
const TABS := ["Mochila", "Equipamento", "Despensa", "Receitas"]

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
## A ferramenta escolhida na mochila, à espera de um lugar na barra.
var _moving := ""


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
	_moving = ""
	super()
	_tabs.current_tab = 0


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
		button.tooltip_text = "%s: nada vestido.\nAs peças vêm da masmorra ou da bancada." % ArmorData.SLOT_NAMES[slot]
	return tile


func _weapon_tile() -> Control:
	var tool := _in_hand()
	var tile := _tile(tool.icon if tool != null else UiIcons.HAND, tool.name if tool != null else "Mãos livres", tool != null)
	var button: Button = tile.get_child(0)
	button.tooltip_text = "%s\n%s" % [tool.name, tool.describe()] if tool != null else "Nada na mão: escolha com 1 a 9 ou a rodinha do mouse."
	return tile


func _in_hand() -> ToolData:
	return GameState.hotbar_tool(GameState.hand_slot) if GameState.hand_slot >= 0 else null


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
	var tool := _in_hand()
	_stat_row(UiIcons.SWORD, "%s: %d de dano" % [tool.name, _damage_of(tool)] if tool != null and _damage_of(tool) > 0 else "+%d de dano da armadura" % int(stats["damage"]))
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
	var moving := Catalog.tool(_moving)
	page.add_child(_heading("Barra de 1 a 9", "Escolha o lugar de %s; no mesmo lugar, ela sai da barra" % moving.name.to_lower() if moving != null
			else "Clique numa ferramenta e depois no lugar dela na barra"))
	var bar := HBoxContainer.new()
	bar.name = "Bar"
	bar.add_theme_constant_override("separation", 6)
	page.add_child(bar)
	for slot in range(GameState.HOTBAR_SIZE):
		bar.add_child(_bar_slot(slot))
	var bag := GameState.bag_tools()
	page.add_child(_heading("Armas e ferramentas", "Fora da barra" if not bag.is_empty() else "Tudo o que você tem já está na barra"))
	if not bag.is_empty():
		var tools := _card_grid()
		page.add_child(tools)
		for item in bag:
			tools.add_child(_tool_card(item))
	var quiver := GameState.arrows()
	if not quiver.is_empty():
		page.add_child(_heading("Flechas", "Clique para escolher a do próximo tiro, ou %s com o arco na mão" % GameSettings.key_text("next_arrow")))
		var arrows := _card_grid()
		page.add_child(arrows)
		for item in quiver:
			arrows.add_child(_arrow_card(item))
	if run == null:
		return
	if run.backpack.is_empty() and run.found_recipes.is_empty() and run.found_armor.is_empty():
		page.add_child(_heading("Nesta descida", "Nada ainda: os esqueletos derrubam ingredientes e o baú fica na sala mais funda"))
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


## Um lugar da barra: clicar pega o que está nele ou põe ali o que foi escolhido.
func _bar_slot(slot: int) -> Button:
	var item := GameState.hotbar_tool(slot)
	var button := TipButton.new()
	button.name = "Bar_%d" % (slot + 1)
	button.custom_minimum_size = Vector2(BAR_SLOT, BAR_SLOT)
	button.focus_mode = Control.FOCUS_NONE
	button.icon = item.icon if item != null else null
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, UiTheme.leather(12))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if item != null and item.id == _moving:
		button.modulate = Color(1.35, 1.2, 0.8)
	button.tooltip_text = "%d · %s\n%s" % [slot + 1, item.name, item.describe()] if item != null else "%d · vazio" % (slot + 1)
	var number := _label(16, Color(_text_color(), 0.85))
	number.text = str(slot + 1)
	number.position = Vector2(6, 2)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(number)
	if item != null and item.stacks():
		var count := _label(18, _text_color())
		count.text = str(GameState.tool_count(item.id))
		count.position = Vector2(BAR_SLOT - 28, BAR_SLOT - 28)
		count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(count)
	button.pressed.connect(press_slot.bind(slot))
	return button


func press_slot(slot: int) -> void:
	var here := GameState.hotbar[slot]
	if _moving == "":
		_moving = here
	else:
		if here == _moving:
			GameState.take_off_bar(slot)
		else:
			GameState.place_on_bar(_moving, slot)
		_moving = ""
		bar_changed.emit()
	_refresh_all.call_deferred()


## Escolhe uma ferramenta da mochila para pôr na barra (de novo, desiste).
func pick_tool(tool_id: String) -> void:
	_moving = "" if _moving == tool_id else tool_id
	_refresh_all.call_deferred()


func _tool_card(item: ToolData) -> Button:
	var card := _card(item.icon, item.name + (" × %d" % GameState.tool_count(item.id) if item.stacks() else ""), item.describe(), true)
	card.name = "Tool_" + item.id
	card.tooltip_text = "%s\n%s\nClique e escolha o lugar na barra." % [item.name, item.describe()]
	if item.id == _moving:
		card.add_theme_stylebox_override("normal", _worn_style())
		card.add_theme_stylebox_override("hover", _worn_style())
	card.pressed.connect(pick_tool.bind(item.id))
	return card


func _arrow_card(item: ToolData) -> Button:
	var card := _card(item.icon, "%s × %d" % [item.name, GameState.tool_count(item.id)], item.describe(), true)
	card.name = "Arrow_" + item.id
	card.tooltip_text = "%s\n%s" % [item.name, item.describe()]
	if item == GameState.arrow():
		card.add_theme_stylebox_override("normal", _worn_style())
		card.add_theme_stylebox_override("hover", _worn_style())
	card.pressed.connect(func() -> void:
		GameState.arrow_id = item.id
		_refresh_all.call_deferred())
	return card


func _fill_pantry(page: VBoxContainer) -> void:
	_clear(page)
	var grid := _card_grid()
	for ingredient in Catalog.ingredients():
		var amount := GameState.stock(ingredient.id)
		if amount > 0:
			grid.add_child(_ingredient_card(ingredient.id, amount))
	if grid.get_child_count() == 0:
		grid.free()
		page.add_child(_empty_note("A despensa está vazia. Compre na lousa do cardápio ou traga da masmorra, da floresta e do rio."))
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
	page.add_child(_heading("Materiais", "O que veio das paredes da masmorra e das árvores da floresta"))
	page.add_child(grid)


func _ingredient_card(ingredient_id: String, amount: int) -> Control:
	var ingredient := Catalog.ingredient(ingredient_id)
	var title := Catalog.item_name(ingredient_id)
	var card := _card(UiIcons.ingredient(ingredient_id), title, "× %d" % amount, false)
	var origin := "Compra-se na vila." if ingredient != null and ingredient.common \
			else "Vem %s." % (ingredient.origin() if ingredient != null else "da masmorra")
	var shop := Catalog.shop_selling(ingredient_id)
	if shop != null:
		origin += " %s vende, %s." % [shop.owner_name, shop.where]
	if ingredient != null and ingredient.keeps > 0:
		origin += "\nDura %d dias." % ingredient.keeps
		if GameState.spoiling_today(ingredient_id) > 0:
			origin += " Hoje estragam %d." % GameState.spoiling_today(ingredient_id)
	var mineral := Catalog.mineral(ingredient_id)
	if mineral != null:
		origin = "Sai das árvores da floresta, com o machado." if mineral.outdoors else "Sai das paredes de rocha da masmorra, minerando."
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
			if recipe.drink:
				card.tooltip_text += "\nUma rodada serve o grupo todo. Sai da chaleira, perto do barril."
		elif found:
			card = _card(UiIcons.SCROLL, recipe.name, "Pergaminho na mochila", false)
			card.tooltip_text = "%s\nO pergaminho está na mochila: você aprende ao voltar." % recipe.name
		else:
			card = _card(UiIcons.SCROLL, "???", "Receita trancada", false)
			card.tooltip_text = "Uma receita que você ainda não conhece.\n" + recipe.where_to_learn()
			card.modulate = Color(1, 1, 1, 0.6)
		grid.add_child(card)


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


func _damage_of(tool: ToolData) -> int:
	return tool.damage + int(GameState.armor_stats()["damage"]) if tool.damage > 0 else 0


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
