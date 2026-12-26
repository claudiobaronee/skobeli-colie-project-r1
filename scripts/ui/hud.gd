class_name Hud
extends CanvasLayer
## A interface do turno, feita de ícones em vez de texto:
## - no topo, pílulas com o tempo, o caixa, as gorjetas, os atendidos e os perdidos
##   e o cardápio do turno com as porções que restam de cada prato;
## - embaixo, as duas mãos do atendente com o que cada uma carrega e, antes de
##   abrir o salão, a barra de 1 a 9 (Hotbar) no lugar delas;
## - sobre o salão, balões nas mesas e na fila e a tecla da ação sobre o atendente;
## - no fim do turno, um cartão com o resumo e as estrelas.

## Altura reservada para as pílulas do topo; o atendente não anda por baixo delas.
const TOP_BAR_HEIGHT := 96.0
const MARGIN := 20.0
const PILL_ICON := 44.0
const PILL_FONT := 32
const SLOT_SIZE := 104.0
## Com menos tempo que isso, a barra do relógio fica vermelha.
const TIME_WARNING := 20.0

var _world_layer: Control
var _bubbles: Dictionary = {}
var _time_label: Label
var _time_bar: ProgressBar
var _time_fill: StyleBoxFlat
var _time_pill: Control
var _cash_label: Label
var _cash_pill: Control
var _tips_label: Label
var _tips_pill: Control
var _served_label: Label
var _lost_label: Label
var _score_pill: Control
var _combo_label: Label
var _combo_pill: Control
var _hand_slots: Array[Dictionary] = []
var _hands_row: HBoxContainer
## A barra de 1 a 9, no lugar das mãos antes de abrir o salão.
var hotbar: Hotbar
var _prompt: PanelContainer
var _prompt_icon: TextureRect
var _prompt_badge: TextureRect
var _prompt_key: PanelContainer
## A ação cuja tecla o balão mostra.
var _prompt_action: StringName = &"interact"
var _summary: Control
var _top_bar: HBoxContainer
## A dica do momento no alto da tela (como abrir o salão) e um aviso curto.
var _hint_pill: PanelContainer
var _hint_row: HBoxContainer
var _hint_key: PanelContainer
var _hint_text := ""
var _notice: Label
var _notice_tween: Tween
## A pílula do cardápio: um ícone e o número de porções por prato.
var _stock_pill: PanelContainer
var _stock_row: HBoxContainer
var _stock_labels: Array[Label] = []
var _stock_icons: Array[TextureRect] = []
var _last_values := {}
## O bilhete do dia, antes de abrir o salão.
var _day_note: DayNote


func _ready() -> void:
	_world_layer = Control.new()
	_world_layer.name = "WorldBubbles"
	_world_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_world_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world_layer)
	_build_prompt()
	_build_top_bar()
	_build_hands()
	hotbar = Hotbar.new()
	hotbar.visible = false
	add_child(hotbar)
	_build_menu_hint()
	_build_hint()
	_day_note = DayNote.new()
	_day_note.position = Vector2(MARGIN, TOP_BAR_HEIGHT + MARGIN)
	_day_note.visible = false
	add_child(_day_note)


# --- Topo ---------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := HBoxContainer.new()
	bar.name = "TopBar"
	bar.position = Vector2(MARGIN, MARGIN)
	bar.add_theme_constant_override("separation", 16)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	_top_bar = bar

	var time_parts := _make_pill(UiIcons.CLOCK)
	_time_pill = time_parts[0]
	_time_label = time_parts[1]
	_time_label.custom_minimum_size.x = 84.0
	_time_bar = ProgressBar.new()
	_time_bar.show_percentage = false
	_time_bar.custom_minimum_size = Vector2(110, 14)
	_time_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_time_bar.max_value = 1.0
	_time_bar.step = 0.0
	# Um tubo de latão por onde a areia escorre.
	var background := StyleBoxFlat.new()
	background.bg_color = UiTheme.WOOD_EDGE
	background.border_color = UiTheme.BRASS
	background.set_border_width_all(2)
	background.set_corner_radius_all(3)
	_time_fill = StyleBoxFlat.new()
	_time_fill.bg_color = Color("d9b25c")
	_time_fill.set_corner_radius_all(2)
	_time_fill.set_expand_margin_all(-2.0)
	_time_bar.add_theme_stylebox_override("background", background)
	_time_bar.add_theme_stylebox_override("fill", _time_fill)
	(time_parts[2] as HBoxContainer).add_child(_time_bar)
	bar.add_child(_time_pill)

	# O caixa é um saquinho de couro costurado.
	var cash_parts := _make_pill(UiIcons.COIN, UiTheme.leather())
	_cash_pill = cash_parts[0]
	_cash_label = cash_parts[1]
	bar.add_child(_cash_pill)

	var tips_parts := _make_pill(UiIcons.TIP)
	_tips_pill = tips_parts[0]
	_tips_label = tips_parts[1]
	bar.add_child(_tips_pill)

	var score_parts := _make_pill(UiIcons.CHECK)
	_score_pill = score_parts[0]
	_served_label = score_parts[1]
	var row := score_parts[2] as HBoxContainer
	row.add_child(_make_icon(UiIcons.LOST, PILL_ICON))
	_lost_label = _make_label(PILL_FONT)
	row.add_child(_lost_label)
	bar.add_child(_score_pill)

	# O combo só aparece quando há um, ao lado das mãos (o topo já está cheio).
	var combo_parts := _make_pill(UiIcons.STAR)
	_combo_pill = combo_parts[0]
	_combo_label = combo_parts[1]
	_combo_label.add_theme_color_override("font_color", UiIcons.ACCENT)
	_combo_pill.visible = false
	_combo_pill.anchor_left = 0.5
	_combo_pill.anchor_right = 0.5
	_combo_pill.anchor_top = 1.0
	_combo_pill.anchor_bottom = 1.0
	_combo_pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_combo_pill.offset_left = SLOT_SIZE + 36.0
	_combo_pill.offset_right = SLOT_SIZE + 36.0
	_combo_pill.offset_bottom = -MARGIN - 20.0
	add_child(_combo_pill)


## Devolve [pílula, rótulo, linha] para quem quiser pôr mais coisas na linha.
## As pílulas são plaquinhas de madeira com cravos (ou couro, se `style` vier),
## e o ícone fica num medalhão de latão.
func _make_pill(icon: Texture2D, style: StyleBox = null) -> Array:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBox = style if style != null else UiTheme.wood()
	box.content_margin_left = 10
	box.content_margin_right = 22
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	pill.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)
	row.add_child(_make_medallion(icon, PILL_ICON))
	var label := _make_label(PILL_FONT)
	row.add_child(label)
	return [pill, label, row]


func update_stats(time_left: float, time_fraction: float, closing: bool, closing_time: float, cash: int, tips: int, served: int, lost: int) -> void:
	if closing:
		_time_label.text = "+%ds" % roundi(closing_time)
		_time_bar.value = 0.0
	else:
		var total_seconds := int(ceil(time_left))
		_time_label.text = "%d:%02d" % [total_seconds / 60, total_seconds % 60]
		_time_bar.value = time_fraction
		_time_fill.bg_color = Color("c8462e") if time_left <= TIME_WARNING else Color("d9b25c")
	_set_value(_cash_label, _cash_pill, "cash", cash)
	_set_value(_tips_label, _tips_pill, "tips", tips)
	_set_value(_served_label, _score_pill, "served", served)
	_set_value(_lost_label, _score_pill, "lost", lost)


## O combo de servir depressa: quantos pratos seguidos e quanto a gorjeta sobe.
func update_combo(count: int, bonus: float) -> void:
	_combo_pill.visible = count > 1
	_set_value(_combo_label, _combo_pill, "combo", count)
	_combo_label.text = "x%d  +%d%%" % [count, roundi(bonus * 100.0)]


# --- Dica e aviso -------------------------------------------------------

func _build_hint() -> void:
	var holder := VBoxContainer.new()
	holder.set_anchors_preset(Control.PRESET_CENTER_TOP)
	holder.position.y = TOP_BAR_HEIGHT + MARGIN
	holder.grow_horizontal = Control.GROW_DIRECTION_BOTH
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_constant_override("separation", 10)
	add_child(holder)
	_hint_pill = PanelContainer.new()
	_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# A dica é um bilhete de pergaminho pregado no alto da tela.
	var note := UiTheme.parchment(0.0)
	note.content_margin_left = 30
	note.content_margin_right = 34
	note.content_margin_top = 18
	note.content_margin_bottom = 20
	_hint_pill.add_theme_stylebox_override("panel", note)
	holder.add_child(_hint_pill)
	_hint_row = HBoxContainer.new()
	_hint_row.add_theme_constant_override("separation", 12)
	_hint_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_pill.add_child(_hint_row)
	_hint_pill.visible = false
	_notice = _make_label(32, UiIcons.ACCENT)
	_notice.add_theme_font_override("font", UiTheme.title_font())
	_notice.add_theme_constant_override("outline_size", 10)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_notice.visible = false
	holder.add_child(_notice)


## A dica fixa no alto da tela: uma tecla desenhada e o que ela faz. Sem
## texto, a dica some. Pode ter mais de uma tecla: [["Enter", "abrir o salão"], ...].
func set_hint(parts: Array) -> void:
	var text := str(parts)
	if text == _hint_text:
		return
	_hint_text = text
	for child in _hint_row.get_children():
		child.queue_free()
	_hint_pill.visible = not parts.is_empty()
	for part in parts:
		_hint_row.add_child(_make_key(String(part[0])))
		var label := _make_label(30, UiIcons.INK)
		label.text = String(part[1])
		_hint_row.add_child(label)
		_hint_row.add_child(_make_spacer(8))


## O bilhete do dia no canto; sem plano, some.
func show_day_note(plan: DayPlan, groups := 0, capped := false) -> void:
	_day_note.visible = plan != null
	if plan != null:
		_day_note.show_plan(plan, {}, groups, capped)


## Um aviso curto que some sozinho.
func flash(text: String) -> void:
	_notice.text = text
	_notice.visible = true
	_notice.modulate = Color.WHITE
	if _notice_tween != null:
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.tween_interval(2.5)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.5)
	_notice_tween.tween_callback(func() -> void: _notice.visible = false)


## Os pratos do cardápio do turno e quantas porções a despensa ainda dá de
## cada um. items: [[ícone, porções, em alta], ...]; o prato em alta fica
## dourado. Um prato esgotado fica apagado.
func update_menu_stock(items: Array) -> void:
	if _stock_pill == null:
		var parts := _make_pill(UiIcons.NOTEPAD)
		_stock_pill = parts[0]
		_stock_row = parts[2]
		(parts[1] as Label).queue_free()
		_top_bar.add_child(_stock_pill)
	if _stock_labels.size() != items.size():
		for child in _stock_row.get_children().slice(1):
			child.queue_free()
		_stock_labels.clear()
		_stock_icons.clear()
		for item in items:
			var icon := _make_icon(item[0], PILL_ICON)
			_stock_row.add_child(icon)
			_stock_icons.append(icon)
			var label := _make_label(PILL_FONT)
			_stock_row.add_child(label)
			_stock_labels.append(label)
	_stock_pill.visible = not items.is_empty()
	for index in range(items.size()):
		var portions := int(items[index][1])
		_stock_icons[index].texture = items[index][0]
		_stock_icons[index].modulate = Color.WHITE if portions > 0 else Color(1, 1, 1, 0.3)
		_set_value(_stock_labels[index], _stock_pill, "stock_%d" % index, portions)
		_stock_labels[index].add_theme_color_override("font_color", UiIcons.ACCENT if items[index][2] else UiIcons.CREAM)


## Atualiza um número e, se ele mudou, dá um pulinho na pílula.
func _set_value(label: Label, pill: Control, key: String, value: int) -> void:
	label.text = str(value)
	var previous: int = _last_values.get(key, value)
	_last_values[key] = value
	if value != previous:
		_punch(pill)


func _punch(control: Control) -> void:
	control.pivot_offset = control.size * 0.5
	control.scale = Vector2.ONE * 1.18
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Mãos -----------------------------------------------------------------

func _build_hands() -> void:
	var row := HBoxContainer.new()
	row.name = "Hands"
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_bottom = -MARGIN
	add_child(row)
	_hands_row = row
	for index in range(2):
		var slot := Panel.new()
		slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_theme_stylebox_override("panel", UiTheme.wood())
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 14
		icon.offset_top = 14
		icon.offset_right = -14
		icon.offset_bottom = -14
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(icon)
		row.add_child(slot)
		_hand_slots.append({"slot": slot, "icon": icon, "content": null})


## A barra (antes do turno) ou as mãos (durante).
func show_hotbar(shown: bool) -> void:
	hotbar.visible = shown
	_hands_row.visible = not shown


## Cada item é o ícone do que a mão carrega, ou null se ela está livre.
func update_hands(contents: Array) -> void:
	for index in range(_hand_slots.size()):
		var hand: Dictionary = _hand_slots[index]
		var content: Texture2D = contents[index] if index < contents.size() else null
		var icon: TextureRect = hand["icon"]
		icon.texture = content if content != null else UiIcons.HAND
		icon.modulate = Color.WHITE if content != null else Color(1, 1, 1, 0.3)
		if content != hand["content"]:
			hand["content"] = content
			_punch(hand["slot"])


# --- Dica do menu ------------------------------------------------------

## Os atalhos ficam só no menu do Esc; na tela, só a dica de como abri-lo.
func _build_menu_hint() -> void:
	# Esc abre o menu de pausa, com as teclas e a câmera.
	var menu_hint := HBoxContainer.new()
	menu_hint.name = "MenuHint"
	menu_hint.add_theme_constant_override("separation", 8)
	menu_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_hint.anchor_left = 1.0
	menu_hint.anchor_right = 1.0
	menu_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	menu_hint.offset_right = -MARGIN
	menu_hint.offset_top = MARGIN
	menu_hint.modulate = Color(1, 1, 1, 0.9)
	menu_hint.add_child(_make_key("Esc"))
	var menu_label := _make_label(26)
	menu_label.text = "Menu"
	menu_hint.add_child(menu_label)
	add_child(menu_hint)


## Atualiza a tecla do balão de ação com a tecla atual da ação que ele
## mostra (o jogador pode trocá-la no menu).
func refresh_controls() -> void:
	if _prompt_key == null:
		return
	var label := _prompt_key.get_child(0) as Label
	label.text = GameSettings.key_text(_prompt_action).get_slice(" / ", 0)


# --- Ação sobre o atendente -------------------------------------------------

func _build_prompt() -> void:
	_prompt = PanelContainer.new()
	_prompt.name = "ActionPrompt"
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plank := UiTheme.wood(0.0)
	plank.content_margin_left = 10
	plank.content_margin_right = 14
	plank.content_margin_top = 8
	plank.content_margin_bottom = 8
	_prompt.add_theme_stylebox_override("panel", plank)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_child(row)
	_prompt_key = _make_key("E")
	row.add_child(_prompt_key)
	var icon_holder := Control.new()
	icon_holder.custom_minimum_size = Vector2(48, 48)
	icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_icon = _make_icon(null, 48)
	icon_holder.add_child(_prompt_icon)
	_prompt_badge = _make_icon(null, 26)
	_prompt_badge.position = Vector2(30, -8)
	icon_holder.add_child(_prompt_badge)
	row.add_child(icon_holder)
	_prompt.visible = false
	add_child(_prompt)


## Mostra sobre a cabeça do atendente a tecla da ação (E, se nenhuma outra
## for dada) e o ícone do que ela faz. Sem ação (icon null) o balão some. blocked marca a ação como impossível.
func show_action(head: Vector2, icon: Texture2D, blocked := false, input_action: StringName = &"interact") -> void:
	if icon == null:
		_prompt.visible = false
		return
	if _prompt_action != input_action:
		_prompt_action = input_action
		refresh_controls()
	var changed := not _prompt.visible or _prompt_icon.texture != icon
	_prompt_icon.texture = icon
	_prompt_badge.texture = UiIcons.LOST if blocked else null
	_prompt.modulate = Color(1, 1, 1, 0.75) if blocked else Color.WHITE
	_prompt.visible = true
	_prompt.reset_size()
	_prompt.position = (head - Vector2(_prompt.size.x * 0.5, _prompt.size.y + 8.0)).round()
	if changed:
		_punch(_prompt)


# --- Balões do salão ------------------------------------------------------

## O balão com essa chave, criado na primeira vez que é pedido.
func bubble(key: String) -> WorldBubble:
	if not _bubbles.has(key):
		var new_bubble := WorldBubble.new()
		new_bubble.name = "Bubble_" + key.validate_node_name()
		_world_layer.add_child(new_bubble)
		_bubbles[key] = new_bubble
	return _bubbles[key]


## Esconde um balão sem perder o estado (a mesa pode voltar a precisar dele).
func hide_bubble(key: String) -> void:
	if _bubbles.has(key):
		(_bubbles[key] as WorldBubble).visible = false


## Apaga os balões cujas chaves começam com prefix e não estão em keep.
func prune_bubbles(prefix: String, keep: Array[String]) -> void:
	for key in _bubbles.keys():
		if String(key).begins_with(prefix) and not keep.has(key):
			(_bubbles[key] as WorldBubble).queue_free()
			_bubbles.erase(key)


## "+$26" com uma moeda subindo de onde o grupo pagou.
func pop_money(point: Vector2, amount: int, tip: int, combo := 0) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.add_child(_make_icon(UiIcons.COIN, 40))
	var label := _make_label(40)
	label.text = "+%d" % amount
	label.add_theme_color_override("font_color", UiIcons.ACCENT)
	row.add_child(label)
	if tip > 0:
		row.add_child(_make_icon(UiIcons.TIP, 32))
		var tip_label := _make_label(30)
		tip_label.text = "+%d" % tip
		tip_label.add_theme_color_override("font_color", Color("ff9aa8"))
		row.add_child(tip_label)
	if combo > 1:
		var combo_label := _make_label(34, UiIcons.ACCENT)
		combo_label.text = "x%d" % combo
		row.add_child(combo_label)
	add_child(row)
	row.reset_size()
	row.position = point - Vector2(row.size.x * 0.5, row.size.y)
	row.pivot_offset = row.size * 0.5
	row.scale = Vector2.ONE * 0.5
	var tween := row.create_tween().set_parallel(true)
	tween.tween_property(row, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(row, "position:y", row.position.y - 90.0, 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(row, "modulate:a", 0.0, 0.4).set_delay(0.7)
	tween.chain().tween_callback(row.queue_free)


## Um ícone que sobe e some de onde algo aconteceu (o rostinho de quem sai).
func pop_icon(point: Vector2, texture: Texture2D) -> void:
	var icon := _make_icon(texture, 56)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)
	icon.position = point - Vector2(28.0, 56.0)
	icon.pivot_offset = Vector2(28.0, 28.0)
	icon.scale = Vector2.ONE * 0.4
	var tween := icon.create_tween().set_parallel(true)
	tween.tween_property(icon, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(icon, "position:y", icon.position.y - 80.0, 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(icon, "modulate:a", 0.0, 0.4).set_delay(1.0)
	tween.chain().tween_callback(icon.queue_free)


# --- Fim do turno -----------------------------------------------------------

## Cartão do fim do turno. stats: cash, tips, served, lost, sent_home,
## cleaned, beers, teas, messes, closing_time e scores (a nota de cada grupo).
func show_summary(stats: Dictionary) -> void:
	if _summary != null:
		return
	_prompt.visible = false
	_world_layer.visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_summary = shade

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(center)
	var card := PanelContainer.new()
	# O resumo é a conta do dia, num pergaminho.
	var sheet := UiTheme.parchment(0.0)
	sheet.content_margin_left = 64
	sheet.content_margin_right = 64
	sheet.content_margin_top = 44
	sheet.content_margin_bottom = 48
	card.add_theme_stylebox_override("panel", sheet)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(column)

	var title := UiTheme.title_label("Fim do turno", 54, UiIcons.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var ornament := UiTheme.divider(380, UiTheme.PAPER_BURN)
	ornament.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(ornament)

	var stars_row := HBoxContainer.new()
	stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stars_row.add_theme_constant_override("separation", 10)
	column.add_child(stars_row)
	var scores: Array[int] = []
	scores.assign(stats.get("scores", []))
	var earned := Reputation.day_stars(scores)
	var stars: Array[TextureRect] = []
	for index in range(Reputation.MAX_STARS):
		var star := _make_icon(UiIcons.STAR, 64)
		star.modulate = Color.WHITE if index < earned else Color(0.3, 0.3, 0.3, 0.35)
		stars_row.add_child(star)
		stars.append(star)

	# Quantos grupos saíram felizes, neutros e bravos.
	var faces := HBoxContainer.new()
	faces.alignment = BoxContainer.ALIGNMENT_CENTER
	faces.add_theme_constant_override("separation", 12)
	column.add_child(faces)
	var face_counts := [0, 0, 0]
	for score in scores:
		face_counts[_face_index(score)] += 1
	for index in range(3):
		faces.add_child(_make_icon([UiIcons.FACE_HAPPY, UiIcons.FACE_NEUTRAL, UiIcons.FACE_ANGRY][index], 40))
		var count := _make_label(30, UiIcons.INK)
		count.text = str(face_counts[index])
		faces.add_child(count)
		if index < 2:
			faces.add_child(_make_spacer(16))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	var rows := [
		[UiIcons.COIN, "$%d" % int(stats["cash"])],
		[UiIcons.TIP, "$%d" % int(stats["tips"])],
		[UiIcons.CHECK, str(stats["served"])],
		[UiIcons.LOST, str(stats["lost"])],
		[UiIcons.DIRTY, str(stats["cleaned"])],
		[UiIcons.BEER, str(stats.get("beers", 0))],
		[UiIcons.MOP, str(stats.get("messes", 0))],
		[UiIcons.CLOCK, "+%ds" % roundi(float(stats["closing_time"]))],
	]
	if int(stats.get("teas", 0)) > 0:
		rows.insert(6, [UiIcons.TEA, str(stats["teas"])])
	if int(stats.get("hot_served", 0)) > 0:
		rows.append([stats["hot_icon"], "%d em alta" % int(stats["hot_served"])])
	if int(stats.get("best_streak", 0)) > 1:
		rows.append([UiIcons.STAR, "combo x%d" % int(stats["best_streak"])])
	if int(stats["sent_home"]) > 0:
		rows.insert(4, [UiIcons.PERSON, "%d para casa" % int(stats["sent_home"])])
	for item in rows:
		var cell := HBoxContainer.new()
		cell.add_theme_constant_override("separation", 12)
		cell.add_child(_make_icon(item[0], 48))
		var value := _make_label(34, UiIcons.INK)
		value.text = item[1]
		cell.add_child(value)
		grid.add_child(cell)

	for line in _account_lines(stats.get("accounts", {})):
		var account := _make_label(26, UiIcons.INK)
		account.text = line
		account.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(account)

	if stats.has("vault"):
		var vault := _make_label(30, UiIcons.INK)
		vault.text = "Cofre: %s     Avaliação: %.1f" % [GameState.coins_text(), GameState.rating()]
		vault.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(vault)

	var again := HBoxContainer.new()
	again.alignment = BoxContainer.ALIGNMENT_CENTER
	again.add_theme_constant_override("separation", 10)
	again.add_child(_make_key("R"))
	var again_label := _make_label(28, UiIcons.INK)
	again_label.text = "próximo dia"
	again.add_child(again_label)
	column.add_child(again)

	# O cartão entra com um pulo e as estrelas ganhas aparecem uma de cada vez.
	card.pivot_offset = card.get_combined_minimum_size() * 0.5
	card.scale = Vector2.ONE * 0.7
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for index in range(earned):
		var star := stars[index]
		star.pivot_offset = Vector2(32, 32)
		star.scale = Vector2.ZERO
		var tween := star.create_tween()
		tween.tween_interval(0.35 + 0.25 * index)
		tween.tween_property(star, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## As contas do dia (GameState.finish_day) em frases: o que as propriedades
## renderam e o que o Barão levou.
static func _account_lines(accounts: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	if int(accounts.get("income", 0)) > 0:
		lines.append("Suas propriedades renderam $%d" % int(accounts["income"]))
	var goods: PackedStringArray = []
	var brought: Dictionary = accounts.get("goods", {})
	for good_id: String in brought:
		goods.append("%d %s" % [int(brought[good_id]), Catalog.item_name(good_id).to_lower()])
	if not goods.is_empty():
		lines.append("Chegou para você: %s" % ", ".join(goods))
	if int(accounts.get("rent", 0)) > 0:
		lines.append("Aluguel do Barão: $%d" % int(accounts["rent"]))
	if int(accounts.get("interest", 0)) > 0:
		lines.append("Juros da dívida: $%d" % int(accounts["interest"]))
	if int(accounts.get("debt", 0)) > 0:
		lines.append("O cofre pagou $%d. Você ainda deve $%d ao Barão." % [int(accounts["paid"]), int(accounts["debt"])])
	return lines


func hide_summary() -> void:
	if _summary != null:
		_summary.queue_free()
		_summary = null
	_world_layer.visible = true


## Estrelas do turno pela parte dos grupos que foi atendida.
## O rostinho de uma nota: feliz, neutro ou bravo.
static func face_for_score(score: int) -> Texture2D:
	return [UiIcons.FACE_HAPPY, UiIcons.FACE_NEUTRAL, UiIcons.FACE_ANGRY][_face_index(score)]


## 0 = feliz, 1 = neutro, 2 = bravo.
static func _face_index(score: int) -> int:
	if score >= Reputation.HAPPY_SCORE:
		return 0
	if score >= Reputation.ANGRY_BELOW:
		return 1
	return 2


# --- Peças --------------------------------------------------------------------

## Um ícone num medalhão redondo de latão, com aro escuro e brilho em cima.
func _make_medallion(texture: Texture2D, icon_size: float) -> Control:
	var holder := Control.new()
	var disc := icon_size + 10.0
	holder.custom_minimum_size = Vector2(disc, disc)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.draw.connect(func() -> void:
		var center := holder.size * 0.5
		var radius := disc * 0.5
		holder.draw_circle(center + Vector2(0, 2), radius, Color(0, 0, 0, 0.35))
		holder.draw_circle(center, radius, UiTheme.BRASS_DARK)
		holder.draw_circle(center, radius - 2.5, UiTheme.BRASS)
		holder.draw_circle(center - Vector2(0, radius * 0.18), radius * 0.72, UiTheme.BRASS.lerp(UiTheme.BRASS_LIGHT, 0.45))
		holder.draw_circle(center, radius - 6.0, UiTheme.WOOD_DARK.lerp(UiTheme.BRASS_DARK, 0.35)))
	var icon := _make_icon(texture, icon_size - 6.0)
	icon.position = Vector2(8, 8)
	holder.add_child(icon)
	return holder


func _make_icon(texture: Texture2D, icon_size: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.size = Vector2(icon_size, icon_size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _make_label(font_size: int, color: Color = UiIcons.CREAM) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if color.get_luminance() > 0.5:
		label.add_theme_color_override("font_outline_color", UiTheme.WOOD_EDGE)
		label.add_theme_constant_override("outline_size", 7)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## Uma tecla do teclado desenhada como um botãozinho.
func _make_key(text: String) -> PanelContainer:
	var key := PanelContainer.new()
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_theme_stylebox_override("panel", UiTheme.key_cap())
	key.custom_minimum_size = Vector2(44, 44)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := _make_label(26, UiIcons.INK)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_child(label)
	return key


func _make_spacer(width: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(width, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


## margins: esquerda, cima, direita, baixo.
func _panel_style(fill: Color, border: Color, border_width: int, radius: int, margins := Vector4.ZERO) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margins.x
	style.content_margin_top = margins.y
	style.content_margin_right = margins.z
	style.content_margin_bottom = margins.w
	return style
