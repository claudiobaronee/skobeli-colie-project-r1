class_name DungeonHud
extends CanvasLayer
## A interface da masmorra, no mesmo estilo da taverna (UiTheme): no alto, a
## vida em corações, a tocha que queima e a mochila; no meio do alto, a dica
## do que dá para fazer ali (voltar pela escada, abrir o baú); um aviso curto
## quando algo cai na mochila; a tela fica vermelha num golpe; e, no fim, o
## cartão com o que volta para a despensa.

const MARGIN := 24.0
const ICON := 40.0
const FONT := 34

## A parte acesa de cada coração (corta da esquerda para a direita).
var _heart_fills: Array[Control] = []
var _life_row: HBoxContainer
var _torch_bar: ProgressBar
var _torch_fill: StyleBoxFlat
var _torch_label: Label
## A dificuldade da descida e o ícone da tocha de reserva, ao lado da tocha.
var _difficulty_label: Label
var _spare_torch_icon: Control
var _bag_row: HBoxContainer
var _bag_text := ""
var _hint_pill: PanelContainer
var _hint_row: HBoxContainer
var _hint_text := ""
var _notice: Label
## O bloco da dica e do aviso, que desce quando aparece a barra do chefe.
var _hint_holder: VBoxContainer
## A vida do chefe (o Rei Esqueleto), embaixo da bússola.
var _boss: VBoxContainer
var _boss_name: Label
var _boss_bar: ProgressBar
var _boss_fill: StyleBoxFlat
const BOSS_WIDTH := 720.0
const HINT_TOP := 186.0
const BOSS_ROOM := 92.0
var _notice_tween: Tween
var _damage: ColorRect
var _card: Control
## A barra de 1 a 9 embaixo, no meio, e o nome do que entrou na mão.
var _hotbar_row: HBoxContainer
var _hotbar_text := ""
var _tool_name: Label
var _tool_tween: Tween
const SLOT := 78.0
## A bússola reta do alto: para onde ele olha e as marcas (veja set_compass).
var compass: Control
var _compass_yaw := 0.0
var _compass_marks: Array = []
const COMPASS_SIZE := Vector2(720.0, 62.0)
## Quanto da volta a faixa mostra, de ponta a ponta (180°).
const COMPASS_SPAN := PI
## Os ingredientes do prato em alta, contando a mochila.
var _day_note: DayNote


func _ready() -> void:
	layer = 5
	_damage = ColorRect.new()
	_damage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage.color = Color(0.6, 0.05, 0.02, 0.0)
	_damage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_damage)
	_build_top()
	_build_hint()
	_build_hotbar()
	_build_compass()
	_day_note = DayNote.new(true)
	_day_note.position = Vector2(MARGIN, 250.0)
	add_child(_day_note)
	_build_boss()


func _build_top() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(MARGIN, MARGIN)
	bar.add_theme_constant_override("separation", 18)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)

	var life := _pill(UiIcons.TIP)
	bar.add_child(life[0])
	_life_row = life[1] as HBoxContainer
	_build_hearts(GameState.BASE_HEARTS)

	var torch := _pill(UiIcons.TORCH)
	bar.add_child(torch[0])
	_torch_bar = ProgressBar.new()
	_torch_bar.custom_minimum_size = Vector2(150, 16)
	_torch_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_torch_bar.max_value = 1.0
	_torch_bar.step = 0.0
	_torch_bar.show_percentage = false
	var background := StyleBoxFlat.new()
	background.bg_color = UiTheme.WOOD_EDGE
	background.border_color = UiTheme.BRASS
	background.set_border_width_all(2)
	background.set_corner_radius_all(3)
	_torch_fill = StyleBoxFlat.new()
	_torch_fill.bg_color = Color("f28c28")
	_torch_fill.set_corner_radius_all(2)
	_torch_fill.set_expand_margin_all(-2.0)
	_torch_bar.add_theme_stylebox_override("background", background)
	_torch_bar.add_theme_stylebox_override("fill", _torch_fill)
	(torch[1] as HBoxContainer).add_child(_torch_bar)
	_torch_label = _label(FONT)
	(torch[1] as HBoxContainer).add_child(_torch_label)
	_spare_torch_icon = _icon(UiIcons.TORCH, 30.0)
	_spare_torch_icon.visible = false
	(torch[1] as HBoxContainer).add_child(_spare_torch_icon)
	_difficulty_label = _label(FONT)
	(torch[1] as HBoxContainer).add_child(_difficulty_label)
	set_difficulty("1,0", false)

	var bag := _pill(UiIcons.BACKPACK, UiTheme.leather())
	bar.add_child(bag[0])
	_bag_row = bag[1]
	set_backpack({}, [])

	var menu := HBoxContainer.new()
	menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	menu.position = Vector2(-MARGIN, MARGIN)
	menu.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	menu.add_theme_constant_override("separation", 10)
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(menu)
	menu.add_child(_key("Esc"))
	var menu_label := _label(30)
	menu_label.text = "Menu"
	menu.add_child(menu_label)


func _build_hint() -> void:
	var holder := VBoxContainer.new()
	holder.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint_holder = holder
	holder.position.y = HINT_TOP
	holder.grow_horizontal = Control.GROW_DIRECTION_BOTH
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	holder.add_theme_constant_override("separation", 10)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_hint_pill = PanelContainer.new()
	_hint_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_notice = _label(34, UiIcons.ACCENT)
	_notice.add_theme_font_override("font", UiTheme.title_font())
	_notice.add_theme_constant_override("outline_size", 10)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_notice.visible = false
	holder.add_child(_notice)


# --- Atualizações -------------------------------------------------------------

const HEART_SIZE := 30.0


## A vida em corações; a armadura pode dar corações a mais (max_hearts) e o
## dano reduzido tira pedaços de um coração.
func set_health(health: float, max_hearts := -1) -> void:
	if max_hearts > 0 and max_hearts != _heart_fills.size():
		_build_hearts(max_hearts)
	for i in range(_heart_fills.size()):
		_heart_fills[i].size.x = HEART_SIZE * clampf(health - float(i), 0.0, 1.0)


func _build_hearts(count: int) -> void:
	for child in _life_row.get_children():
		child.queue_free()
	_heart_fills.clear()
	for i in range(count):
		var heart := Control.new()
		heart.custom_minimum_size = Vector2(HEART_SIZE, HEART_SIZE)
		heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var empty := _icon(UiIcons.TIP, HEART_SIZE)
		empty.modulate = Color(0.25, 0.2, 0.2, 0.55)
		heart.add_child(empty)
		var fill := Control.new()
		fill.clip_contents = true
		fill.size = Vector2(HEART_SIZE, HEART_SIZE)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.add_child(_icon(UiIcons.TIP, HEART_SIZE))
		if i >= GameState.BASE_HEARTS:
			# Os corações que vêm da armadura são azulados, de aço.
			fill.modulate = Color("a9c8ff")
		heart.add_child(fill)
		_heart_fills.append(fill)
		_life_row.add_child(heart)


func set_torch(seconds_left: float, fraction: float, infinite := false) -> void:
	_torch_bar.value = fraction
	_torch_fill.bg_color = Color("c8462e") if fraction < 0.2 else Color("f28c28")
	_torch_label.text = "∞" if infinite else "%d s" % ceili(seconds_left)


## A dificuldade da descida ("Dificuldade 1,5") e, se o explorador está com a
## tocha de reserva, o ícone dela.
func set_difficulty(text: String, has_spare_torch: bool) -> void:
	_difficulty_label.text = "Dificuldade %s" % text
	_spare_torch_icon.visible = has_spare_torch


## O bilhete com o prato em alta, ao chegar (a mochila o atualiza).
func show_hot_dish() -> void:
	_day_note.show_plan(GameState.day_plan)


## A mochila: um ícone e a quantidade de cada ingrediente, e o pergaminho se
## achou uma receita.
func set_backpack(backpack: Dictionary, recipes: Array[String], armor: Array[String] = []) -> void:
	var text := str(backpack) + str(recipes) + str(armor)
	if text == _bag_text:
		return
	_bag_text = text
	if _day_note != null:
		_day_note.show_plan(GameState.day_plan, backpack)
	for child in _bag_row.get_children():
		child.queue_free()
	if backpack.is_empty() and recipes.is_empty() and armor.is_empty():
		var empty := _label(FONT, Color(UiIcons.CREAM, 0.7))
		empty.text = "vazia"
		_bag_row.add_child(empty)
		return
	for ingredient_id in backpack:
		_bag_row.add_child(_icon(UiIcons.ingredient(String(ingredient_id)), 34.0))
		var count := _label(FONT)
		count.text = str(backpack[ingredient_id])
		_bag_row.add_child(count)
	for recipe in recipes:
		_bag_row.add_child(_icon(UiIcons.SCROLL, 34.0))
	for armor_id in armor:
		_bag_row.add_child(_icon(_armor_icon(armor_id), 34.0))


func _armor_icon(armor_id: String) -> Texture2D:
	var piece := Catalog.armor(armor_id)
	return UiIcons.armor_slot(piece.slot if piece != null else 0)


## A dica do alto: [[tecla, o que faz], ...]; vazia some.
func set_hint(parts: Array) -> void:
	var text := str(parts)
	if text == _hint_text:
		return
	_hint_text = text
	for child in _hint_row.get_children():
		child.queue_free()
	_hint_pill.visible = not parts.is_empty()
	for part in parts:
		_hint_row.add_child(_key(String(part[0])))
		var label := _label(30, UiIcons.INK)
		label.text = String(part[1])
		_hint_row.add_child(label)


func flash(text: String) -> void:
	_notice.text = text
	_notice.visible = true
	_notice.modulate = Color.WHITE
	if _notice_tween != null:
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.tween_interval(2.2)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.5)
	_notice_tween.tween_callback(func() -> void: _notice.visible = false)


## O nome do chefe e a barra de vida, com um risco na metade, onde começa a
## segunda fase.
func _build_boss() -> void:
	_boss = VBoxContainer.new()
	_boss.name = "BossBar"
	_boss.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_boss.position.y = 176.0
	_boss.add_theme_constant_override("separation", 2)
	_boss.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_boss)
	_boss_name = _label(34, UiIcons.ACCENT)
	_boss_name.add_theme_font_override("font", UiTheme.title_font())
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss.add_child(_boss_name)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(BOSS_WIDTH, 26)
	_boss_bar.max_value = 1.0
	_boss_bar.step = 0.0
	_boss_bar.show_percentage = false
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = UiTheme.WOOD_EDGE
	background.border_color = UiTheme.BRASS
	background.set_border_width_all(3)
	background.set_corner_radius_all(4)
	_boss_fill = StyleBoxFlat.new()
	_boss_fill.set_corner_radius_all(2)
	_boss_fill.set_expand_margin_all(-3.0)
	_boss_bar.add_theme_stylebox_override("background", background)
	_boss_bar.add_theme_stylebox_override("fill", _boss_fill)
	_boss.add_child(_boss_bar)
	var half := ColorRect.new()
	half.color = UiTheme.BRASS_LIGHT
	half.position = Vector2(BOSS_WIDTH * 0.5 - 1.5, 3)
	half.size = Vector2(3, 20)
	half.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.add_child(half)
	_boss.visible = false


## A vida do chefe (0 a 1); sem nome, a barra some.
func set_boss(boss_name: String, fraction: float) -> void:
	_boss.visible = not boss_name.is_empty()
	_hint_holder.position.y = HINT_TOP + (BOSS_ROOM if _boss.visible else 0.0)
	_boss_name.text = boss_name
	_boss_bar.value = fraction
	_boss_fill.bg_color = Color("c8202e") if fraction > 0.5 else Color("ff6a1f")


## A bússola: uma faixa de madeira no alto, no meio, com N, L, S e O, um
## risquinho a cada 15° e as marcas de para onde cavar.
func _build_compass() -> void:
	compass = Control.new()
	compass.name = "Compass"
	compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass.custom_minimum_size = COMPASS_SIZE
	compass.size = COMPASS_SIZE
	compass.position = Vector2(-COMPASS_SIZE.x * 0.5, 100.0)
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.draw.connect(_draw_compass)
	add_child(compass)


## yaw: para onde o explorador olha (rotation.y). marks: [{"bearing": o
## ângulo no mundo (atan2(x, z)), "kind": "room", "treasure", "chest" ou
## "stairs", "meters": a distância}].
func set_compass(yaw: float, marks: Array) -> void:
	_compass_yaw = yaw
	_compass_marks = marks
	compass.queue_redraw()


## Onde um ângulo do mundo cai na faixa (x), ou NAN se fica fora dela. À
## direita de quem olha é x maior.
func compass_x(bearing: float) -> float:
	var relative := wrapf(bearing - _compass_yaw, -PI, PI)
	if absf(relative) > COMPASS_SPAN * 0.5:
		return NAN
	return COMPASS_SIZE.x * 0.5 - relative / (COMPASS_SPAN * 0.5) * (COMPASS_SIZE.x * 0.5 - 18.0)


func _draw_compass() -> void:
	var box := UiTheme.wood(0.0)
	compass.draw_style_box(box, Rect2(Vector2(0, 8), Vector2(COMPASS_SIZE.x, COMPASS_SIZE.y - 16)))
	var font := UiTheme.title_font()
	var line_y := COMPASS_SIZE.y * 0.5
	# Os risquinhos e os pontos cardeais (N é -z, como a frente do Godot).
	for step in range(24):
		var bearing := step * PI / 12.0
		var x := compass_x(bearing)
		if is_nan(x):
			continue
		var cardinal := step % 6 == 0
		if cardinal:
			var letter: String = {0: "S", 6: "L", 12: "N", 18: "O"}[step]
			compass.draw_string(font, Vector2(x - 12, line_y + 9), letter, HORIZONTAL_ALIGNMENT_CENTER, 24, 24, UiTheme.BRASS_LIGHT if letter == "N" else Color(UiIcons.CREAM, 0.8))
		else:
			var tall := 7.0 if step % 3 == 0 else 4.0
			compass.draw_line(Vector2(x, line_y - tall), Vector2(x, line_y + tall), Color(UiIcons.CREAM, 0.45), 2.0)
	# A seta do meio: para onde ele olha.
	compass.draw_colored_polygon(PackedVector2Array([Vector2(COMPASS_SIZE.x * 0.5 - 8, 2), Vector2(COMPASS_SIZE.x * 0.5 + 8, 2), Vector2(COMPASS_SIZE.x * 0.5, 13)]), UiTheme.BRASS_LIGHT)
	# As marcas, a mais longe primeiro (a mais perto fica por cima).
	var marks := _compass_marks.duplicate()
	marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["meters"]) > float(b["meters"]))
	for mark: Dictionary in marks:
		var x := compass_x(float(mark["bearing"]))
		if is_nan(x):
			continue
		var kind := String(mark["kind"])
		if kind == "stairs":
			compass.draw_texture_rect(UiIcons.STAIRS, Rect2(Vector2(x - 13, line_y - 13), Vector2(26, 26)), false)
			continue
		if kind == "vault":
			_draw_padlock(Vector2(x, line_y))
			continue
		var gold := kind == "treasure" or kind == "chest"
		var color := UiIcons.ACCENT if gold else UiIcons.CREAM
		var radius := 15.0 if gold else 12.0
		compass.draw_circle(Vector2(x, line_y), radius + 2.0, UiTheme.WOOD_EDGE)
		compass.draw_circle(Vector2(x, line_y), radius, UiTheme.BRASS_DARK if gold else Color("4a3322"))
		var glyph := "!" if kind == "chest" else "?"
		compass.draw_string(font, Vector2(x - 12, line_y + 9), glyph, HORIZONTAL_ALIGNMENT_CENTER, 24, 26 if gold else 22, color)
	# A distância embaixo, da mais perto para a mais longe, sem encavalar.
	var labels: Array[float] = []
	marks.reverse()
	for mark: Dictionary in marks:
		var x := compass_x(float(mark["bearing"]))
		if is_nan(x) or String(mark["kind"]) == "stairs":
			continue
		var free := true
		for other in labels:
			free = free and absf(other - x) > 46.0
		if not free:
			continue
		labels.append(x)
		var gold := String(mark["kind"]) != "room"
		compass.draw_string(font, Vector2(x - 30, COMPASS_SIZE.y + 1), "%d m" % roundi(float(mark["meters"])), HORIZONTAL_ALIGNMENT_CENTER, 60, 15, Color(UiIcons.ACCENT if gold else UiIcons.CREAM, 0.85))


## O cadeado da câmara selada: a alça e o corpo com o furo da chave.
func _draw_padlock(center: Vector2) -> void:
	compass.draw_arc(center + Vector2(0, -4), 7.0, PI, TAU, 12, UiTheme.WOOD_EDGE, 7.0)
	compass.draw_arc(center + Vector2(0, -4), 7.0, PI, TAU, 12, UiTheme.BRASS_LIGHT, 3.0)
	compass.draw_rect(Rect2(center + Vector2(-12, -4), Vector2(24, 17)), UiTheme.WOOD_EDGE)
	compass.draw_rect(Rect2(center + Vector2(-10, -2), Vector2(20, 13)), UiTheme.BRASS_LIGHT)
	compass.draw_circle(center + Vector2(0, 4), 3.0, UiTheme.WOOD_EDGE)


## A barra de 1 a 9: nove quadrados de madeira com o número, o ícone e,
## nas tochas, quantas sobram.
func _build_hotbar() -> void:
	var holder := VBoxContainer.new()
	holder.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	holder.grow_horizontal = Control.GROW_DIRECTION_BOTH
	holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	holder.position.y = -MARGIN
	holder.alignment = BoxContainer.ALIGNMENT_END
	holder.add_theme_constant_override("separation", 6)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_tool_name = _label(30)
	_tool_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tool_name.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_tool_name.modulate.a = 0.0
	holder.add_child(_tool_name)
	_hotbar_row = HBoxContainer.new()
	_hotbar_row.add_theme_constant_override("separation", 6)
	_hotbar_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_hotbar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_hotbar_row)


## slots: o id da ferramenta em cada espaço ("" vazio); selected: o da mão.
func set_hotbar(slots: Array, selected: int) -> void:
	var counts: Array = []
	for tool_id in slots:
		counts.append(GameState.tool_count(String(tool_id)))
	var text := str(slots) + str(counts) + str(selected)
	if text == _hotbar_text:
		return
	_hotbar_text = text
	for child in _hotbar_row.get_children():
		child.queue_free()
	for i in range(slots.size()):
		_hotbar_row.add_child(_hotbar_slot(i, Catalog.tool(String(slots[i])), i == selected))


func _hotbar_slot(index: int, item: ToolData, selected: bool) -> Control:
	var slot := Panel.new()
	slot.name = "Slot_%d" % (index + 1)
	slot.custom_minimum_size = Vector2(SLOT, SLOT)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(UiTheme.WOOD_DARK, 0.86)
	box.border_color = UiTheme.BRASS_LIGHT if selected else UiTheme.BRASS_DARK
	box.set_border_width_all(5 if selected else 3)
	box.set_corner_radius_all(6)
	box.shadow_color = Color(0, 0, 0, 0.4)
	box.shadow_size = 4
	slot.add_theme_stylebox_override("panel", box)
	if selected:
		slot.scale = Vector2.ONE * 1.08
		slot.pivot_offset = Vector2(SLOT, SLOT) * 0.5
	var number := _label(18, UiTheme.BRASS_LIGHT if selected else Color(UiIcons.CREAM, 0.7))
	number.text = str(index + 1)
	number.position = Vector2(7, 2)
	slot.add_child(number)
	if item != null:
		var icon := _icon(item.icon, SLOT - 22.0)
		icon.position = Vector2(11, 11)
		slot.add_child(icon)
		if item.stacks():
			var count := _label(22)
			count.text = str(GameState.tool_count(item.id))
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			count.position = Vector2(SLOT - 40.0, SLOT - 32.0)
			count.size = Vector2(32, 28)
			slot.add_child(count)
	return slot


## O nome do que entrou na mão aparece em cima da barra e some.
func show_tool_name(text: String) -> void:
	_tool_name.text = text
	_tool_name.modulate.a = 1.0
	if _tool_tween != null:
		_tool_tween.kill()
	_tool_tween = create_tween()
	_tool_tween.tween_interval(1.3)
	_tool_tween.tween_property(_tool_name, "modulate:a", 0.0, 0.4)


## A tela fica vermelha um instante quando o explorador leva um golpe.
func show_damage() -> void:
	_damage.color.a = 0.38
	var tween := create_tween()
	tween.tween_property(_damage, "color:a", 0.0, 0.45)


## O fim da expedição: o título, uma frase, o que entrou na despensa (e o
## que se perdeu, se ele desmaiou) e a tecla para subir.
func show_result(title: String, line: String, kept: Dictionary, lost: Dictionary, recipes: Array[String], key: String, armor: Array[String] = []) -> void:
	if _card != null:
		_card.queue_free()
	set_hint([])
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.01, 0.02, 0.55)
	add_child(shade)
	_card = shade
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var card := PanelContainer.new()
	var sheet := UiTheme.parchment(0.0)
	sheet.content_margin_left = 64
	sheet.content_margin_right = 64
	sheet.content_margin_top = 44
	sheet.content_margin_bottom = 48
	card.add_theme_stylebox_override("panel", sheet)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(column)
	var heading := UiTheme.title_label(title, 52, UiIcons.INK)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var ornament := UiTheme.divider(380, UiTheme.PAPER_BURN)
	ornament.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(ornament)
	var sentence := _label(30, UiIcons.INK)
	sentence.text = line
	sentence.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sentence.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sentence.custom_minimum_size.x = 560
	column.add_child(sentence)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	if kept.is_empty() and recipes.is_empty() and armor.is_empty():
		var nothing := _label(30, Color(UiIcons.INK, 0.7))
		nothing.text = "Nada na mochila."
		row.add_child(nothing)
	for ingredient_id in kept:
		row.add_child(_icon(UiIcons.ingredient(String(ingredient_id)), 44.0))
		var count := _label(36, UiIcons.INK)
		count.text = "+%d" % int(kept[ingredient_id])
		row.add_child(count)
		row.add_child(_spacer(10))
	for recipe in recipes:
		row.add_child(_icon(UiIcons.SCROLL, 44.0))
	for armor_id in armor:
		row.add_child(_icon(_armor_icon(armor_id), 44.0))
	if not lost.is_empty():
		var lost_row := HBoxContainer.new()
		lost_row.alignment = BoxContainer.ALIGNMENT_CENTER
		lost_row.add_theme_constant_override("separation", 10)
		column.add_child(lost_row)
		var lost_label := _label(28, Color("a3261b"))
		lost_label.text = "Perdido:"
		lost_row.add_child(lost_label)
		for ingredient_id in lost:
			lost_row.add_child(_icon(UiIcons.ingredient(String(ingredient_id)), 34.0))
			var count := _label(28, Color("a3261b"))
			count.text = "-%d" % int(lost[ingredient_id])
			lost_row.add_child(count)
	for recipe_id in recipes:
		var recipe := Catalog.recipe(recipe_id)
		var learned := _label(28, UiIcons.INK)
		learned.text = "Receita nova na lousa: %s" % (recipe.name if recipe != null else recipe_id)
		if recipe != null and recipe.drink:
			learned.text = "Bebida nova no salão: %s" % recipe.name
		learned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(learned)
	for armor_id in armor:
		var piece := Catalog.armor(armor_id)
		var found := _label(28, UiIcons.INK)
		found.text = "Armadura nova no manequim: %s" % (piece.name if piece != null else armor_id)
		found.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(found)
	var go := HBoxContainer.new()
	go.alignment = BoxContainer.ALIGNMENT_CENTER
	go.add_theme_constant_override("separation", 12)
	column.add_child(go)
	go.add_child(_key(key))
	var go_label := _label(30, UiIcons.INK)
	go_label.text = "voltar à taverna"
	go.add_child(go_label)


# --- Peças --------------------------------------------------------------------

## [painel, linha]: uma plaquinha de madeira (ou couro) com o ícone num
## medalhão de latão.
func _pill(icon: Texture2D, style: StyleBox = null) -> Array:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box: StyleBox = style if style != null else UiTheme.wood()
	box.content_margin_left = 10
	box.content_margin_right = 22
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	pill.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)
	row.add_child(_medallion(icon))
	return [pill, row]


func _medallion(texture: Texture2D) -> Control:
	var holder := Control.new()
	var disc := ICON + 10.0
	holder.custom_minimum_size = Vector2(disc, disc)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.draw.connect(func() -> void:
		var center := holder.size * 0.5
		var radius := disc * 0.5
		holder.draw_circle(center + Vector2(0, 2), radius, Color(0, 0, 0, 0.35))
		holder.draw_circle(center, radius, UiTheme.BRASS_DARK)
		holder.draw_circle(center, radius - 2.5, UiTheme.BRASS)
		holder.draw_circle(center, radius - 6.0, UiTheme.WOOD_DARK.lerp(UiTheme.BRASS_DARK, 0.35)))
	var icon := _icon(texture, ICON - 6.0)
	icon.position = Vector2(8, 8)
	holder.add_child(icon)
	return holder


func _icon(texture: Texture2D, icon_size: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.size = Vector2(icon_size, icon_size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _label(font_size: int, color: Color = UiIcons.CREAM) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if color.get_luminance() > 0.5:
		label.add_theme_color_override("font_outline_color", UiTheme.WOOD_EDGE)
		label.add_theme_constant_override("outline_size", 7)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _key(text: String) -> PanelContainer:
	var key := PanelContainer.new()
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_theme_stylebox_override("panel", UiTheme.key_cap())
	key.custom_minimum_size = Vector2(44, 44)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := _label(26, UiIcons.INK)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.add_child(label)
	return key


func _spacer(width: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(width, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer
