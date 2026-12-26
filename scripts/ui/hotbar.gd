class_name Hotbar
extends VBoxContainer
## A barra de 1 a 9, a mesma na taverna, na floresta e na masmorra: nove
## quadrados de madeira com o número, o ícone e quantos sobram; em cima, o nome
## do que entrou na mão e, com um cajado, a mana ou, com um arco, a flecha da vez.

const SLOT := 78.0
const MARGIN := 24.0
const MANA_SIZE := Vector2(430.0, 20.0)

var _row: HBoxContainer
var _shown := ""
var _name: Label
var _name_tween: Tween
var _mana: ProgressBar
var _arrow_row: HBoxContainer
var _arrow_text := ""


func _init() -> void:
	name = "Hotbar"
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	position.y = -MARGIN
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name = label(30)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_name.modulate.a = 0.0
	add_child(_name)
	_arrow_row = HBoxContainer.new()
	_arrow_row.add_theme_constant_override("separation", 8)
	_arrow_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_arrow_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow_row.visible = false
	add_child(_arrow_row)
	_mana = ProgressBar.new()
	_mana.name = "Mana"
	_mana.custom_minimum_size = MANA_SIZE
	_mana.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_mana.show_percentage = false
	_mana.max_value = 1.0
	_mana.step = 0.0
	_mana.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(UiTheme.WOOD_DARK, 0.86)
	back.border_color = UiTheme.BRASS_DARK
	back.set_border_width_all(3)
	back.set_corner_radius_all(8)
	_mana.add_theme_stylebox_override("background", back)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("4a8ae8")
	fill.border_color = Color("8fc0ff")
	fill.border_width_top = 3
	fill.set_corner_radius_all(6)
	fill.set_expand_margin_all(-3.0)
	_mana.add_theme_stylebox_override("fill", fill)
	_mana.visible = false
	add_child(_mana)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)


## Mostra a barra como está no GameState, com `selected` na mão (-1: nenhum).
func refresh(selected: int) -> void:
	var counts: Array = []
	for tool_id in GameState.hotbar:
		counts.append(GameState.tool_count(tool_id))
	var text := "%s%s%d" % [GameState.hotbar, counts, selected]
	if text != _shown:
		_shown = text
		for child in _row.get_children():
			_row.remove_child(child)
			child.queue_free()
		for index in range(GameState.hotbar.size()):
			_row.add_child(_slot(index, Catalog.tool(GameState.hotbar[index]), index == selected))
	_refresh_arrow(GameState.hotbar_tool(selected) if selected >= 0 else null)


## Com o arco na mão: a flecha da vez, quantas há e a tecla que troca.
func _refresh_arrow(tool: ToolData) -> void:
	var has_bow := tool != null and tool.kind == ToolData.Kind.BOW
	_arrow_row.visible = has_bow
	if not has_bow:
		return
	var arrow := GameState.arrow()
	var kinds := GameState.arrows().size()
	var text := "%s %d %d" % [arrow.id if arrow != null else "", GameState.tool_count(arrow.id) if arrow != null else 0, kinds]
	if text == _arrow_text:
		return
	_arrow_text = text
	for child in _arrow_row.get_children():
		_arrow_row.remove_child(child)
		child.queue_free()
	var line := label(24)
	if arrow == null:
		line.text = "Sem flechas: faça na bancada"
		_arrow_row.add_child(line)
		return
	_arrow_row.add_child(icon(arrow.icon, 38.0))
	line.text = "%s × %d" % [arrow.name, GameState.tool_count(arrow.id)] + ("   (%s troca)" % GameSettings.key_text("next_arrow") if kinds > 1 else "")
	_arrow_row.add_child(line)


## A mana do cajado, de 0 a 1; negativa, a barra some.
func set_mana(fraction: float) -> void:
	_mana.visible = fraction >= 0.0
	_mana.value = clampf(fraction, 0.0, 1.0)


func _slot(index: int, item: ToolData, selected: bool) -> Control:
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
	var number := label(18, UiTheme.BRASS_LIGHT if selected else Color(UiIcons.CREAM, 0.7))
	number.text = str(index + 1)
	number.position = Vector2(7, 2)
	slot.add_child(number)
	if item != null:
		var image := icon(item.icon, SLOT - 22.0)
		image.position = Vector2(11, 11)
		slot.add_child(image)
		if item.stacks():
			var count := label(22)
			count.text = str(GameState.tool_count(item.id))
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			count.position = Vector2(SLOT - 40.0, SLOT - 32.0)
			count.size = Vector2(32, 28)
			slot.add_child(count)
	return slot


## O nome do que entrou na mão aparece em cima da barra e some.
func show_name(text: String) -> void:
	_name.text = text
	_name.modulate.a = 1.0
	if _name_tween != null:
		_name_tween.kill()
	if not is_inside_tree():
		return
	_name_tween = create_tween()
	_name_tween.tween_interval(1.3)
	_name_tween.tween_property(_name, "modulate:a", 0.0, 0.4)


static func icon(texture: Texture2D, icon_size: float) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(icon_size, icon_size)
	image.size = image.custom_minimum_size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


static func label(font_size: int, color: Color = UiIcons.CREAM) -> Label:
	var text := Label.new()
	text.add_theme_font_override("font", UiTheme.body_font())
	text.add_theme_font_size_override("font_size", font_size)
	text.add_theme_color_override("font_color", color)
	text.add_theme_color_override("font_outline_color", UiIcons.INK)
	text.add_theme_constant_override("outline_size", 7)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return text
