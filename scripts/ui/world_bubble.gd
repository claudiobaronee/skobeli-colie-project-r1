class_name WorldBubble
extends Control
## Balão que flutua sobre algo do salão: uma mesa ou um grupo da fila.
## Mostra um ícone grande (ou bonequinhos, um por pessoa do grupo), um
## selo no canto, um anel de progresso e uma barra de paciência. A ponta de
## baixo do balão fica no ponto passado a place_at.

const ICON_SIZE := 60.0
const PERSON_SIZE := 26.0
const BADGE_SIZE := 40.0
const PADDING := 8.0
const BAR_HEIGHT := 10.0
const TAIL := 12.0
const RING_WIDTH := 6.0
const BORDER := 4.0
## Abaixo desta paciência o balão pulsa e a barra fica vermelha.
const LOW_PATIENCE := 0.3
const SWEET_COLOR := Color("3fae5a")
const PATIENCE_FULL_COLOR := Color("7ee08a")
const PATIENCE_MID_COLOR := Color("ffd166")
const PATIENCE_LOW_COLOR := Color("ff6a5c")

var icon: Texture2D
var badge: Texture2D
## Quantos bonequinhos desenhar no lugar do ícone (grupo da fila); 0 usa o ícone.
var people := 0
## Número no canto de cima à esquerda (posição na fila); 0 não mostra.
var number := 0
## Andamento de 0 a 1 desenhado num anel em volta do ícone; negativo não mostra.
var progress := -1.0
## O trecho do anel (começo e fim, de 0 a 1) em que apertar a tecla termina a
## tarefa na hora; zero não mostra.
var sweet := Vector2.ZERO
## Paciência de 0 a 1 na barra de baixo; negativo não mostra.
var patience := -1.0
var highlighted := false
## Balão escuro (fila, do lado de fora) ou claro (mesas).
var dark := false

var _signature := ""
var _pop_tween: Tween
var _style := StyleBoxFlat.new()
var _time := 0.0
var _number_font: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_number_font = ThemeDB.fallback_font


## Troca o que o balão mostra. Quando o ícone ou o selo mudam, o balão dá um
## pulinho para chamar a atenção.
func show_state(p_icon: Texture2D, p_badge: Texture2D = null, p_progress := -1.0, p_patience := -1.0) -> void:
	icon = p_icon
	badge = p_badge
	progress = p_progress
	patience = p_patience
	_refresh()


func show_group(p_people: int, p_number: int, p_patience: float, p_highlighted: bool, p_badge: Texture2D = null) -> void:
	people = p_people
	number = p_number
	patience = p_patience
	highlighted = p_highlighted
	badge = p_badge
	dark = true
	_refresh()


func place_at(point: Vector2) -> void:
	position = (point - Vector2(size.x * 0.5, size.y)).round()


func _refresh() -> void:
	var content := Vector2(ICON_SIZE, ICON_SIZE)
	if people > 0:
		content = Vector2(maxf(people * (PERSON_SIZE - 4.0) + 4.0, ICON_SIZE), PERSON_SIZE)
	if progress >= 0.0:
		content += Vector2.ONE * RING_WIDTH * 2.0
	var height := PADDING * 2.0 + content.y
	if patience >= 0.0:
		height += BAR_HEIGHT + 6.0
	var new_size := Vector2(content.x + PADDING * 2.0, height + TAIL)
	if new_size != size:
		size = new_size
	pivot_offset = Vector2(size.x * 0.5, size.y)
	var signature := "%s|%s|%d" % [icon, badge, people]
	if signature != _signature:
		if not _signature.is_empty():
			_pop()
		_signature = signature
	queue_redraw()


func _pop() -> void:
	if _pop_tween != null:
		_pop_tween.kill()
	scale = Vector2.ONE * 0.6
	_pop_tween = create_tween()
	_pop_tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	# Paciência acabando: o balão pulsa. O pulo de _pop usa a escala só
	# por um instante, e aqui ela volta ao normal.
	if patience >= 0.0 and patience < LOW_PATIENCE:
		var pulse := 1.0 + 0.07 * absf(sin(_time * 7.0))
		scale = Vector2.ONE * pulse
	elif _pop_tween == null or not _pop_tween.is_running():
		scale = Vector2.ONE


func _draw() -> void:
	var body := Rect2(Vector2.ZERO, Vector2(size.x, size.y - TAIL))
	var fill := UiIcons.PANEL if dark else UiIcons.CREAM
	var border := UiIcons.ACCENT if highlighted else (UiIcons.INK if not dark else Color(UiIcons.INK, 0.9))
	var style := _style
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(int(BORDER + (2.0 if highlighted else 0.0)))
	style.set_corner_radius_all(8)
	draw_style_box(style, body)
	var tail_top := body.size.y - 1.0
	var center_x := size.x * 0.5
	draw_colored_polygon(PackedVector2Array([
		Vector2(center_x - TAIL, tail_top), Vector2(center_x + TAIL, tail_top), Vector2(center_x, tail_top + TAIL)
	]), border)

	var cursor_y := PADDING
	if people > 0:
		var row_width := people * (PERSON_SIZE - 4.0) + 4.0
		var x := (size.x - row_width) * 0.5
		for index in range(people):
			draw_texture_rect(UiIcons.PERSON, Rect2(x + index * (PERSON_SIZE - 4.0), cursor_y, PERSON_SIZE, PERSON_SIZE), false)
		cursor_y += PERSON_SIZE
	else:
		var ring := RING_WIDTH * 2.0 if progress >= 0.0 else 0.0
		var icon_rect := Rect2((size.x - ICON_SIZE) * 0.5, cursor_y + ring * 0.5, ICON_SIZE, ICON_SIZE)
		if progress >= 0.0:
			var ring_center := icon_rect.get_center()
			var radius := ICON_SIZE * 0.5 + RING_WIDTH * 0.5
			draw_arc(ring_center, radius, 0.0, TAU, 48, Color("d9c6a0"), RING_WIDTH, true)
			if sweet.y > sweet.x:
				# A hora certa em verde, que clareia e engrossa quando chega.
				var now := progress >= sweet.x and progress <= sweet.y
				var sweet_color := SWEET_COLOR.lightened(0.35) if now else SWEET_COLOR
				draw_arc(ring_center, radius, TAU * sweet.x - PI * 0.5, TAU * sweet.y - PI * 0.5, 24, sweet_color, RING_WIDTH * (2.2 if now else 1.5), true)
			if progress > 0.0:
				draw_arc(ring_center, radius, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 48, UiIcons.PROGRESS, RING_WIDTH, true)
			# O ícone encolhe um pouco para caber dentro do anel.
			icon_rect = icon_rect.grow(-8.0)
		if icon != null:
			draw_texture_rect(icon, icon_rect, false)
		cursor_y += ICON_SIZE + ring

	if patience >= 0.0:
		var bar_width := size.x - PADDING * 2.0
		var bar := Rect2(PADDING, cursor_y + 6.0, bar_width, BAR_HEIGHT)
		draw_rect(bar, UiIcons.INK)
		var fraction := clampf(patience, 0.0, 1.0)
		if fraction > 0.0:
			var inner := Rect2(bar.position + Vector2(2, 2), Vector2((bar_width - 4.0) * fraction, BAR_HEIGHT - 4.0))
			draw_rect(inner, patience_color(fraction))

	if badge != null:
		draw_texture_rect(badge, Rect2(size.x - BADGE_SIZE * 0.7, -BADGE_SIZE * 0.3, BADGE_SIZE, BADGE_SIZE), false)
	if number > 0:
		var circle := Vector2(4.0, 4.0)
		draw_circle(circle, 15.0, UiIcons.ACCENT if highlighted else UiIcons.INK)
		var text := str(number)
		var font_size := 20
		var text_size := _number_font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		var text_color := UiIcons.INK if highlighted else UiIcons.CREAM
		draw_string(_number_font, circle + Vector2(-text_size.x * 0.5, font_size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)


## Verde com paciência sobrando, amarelo pela metade, vermelho no fim.
static func patience_color(fraction: float) -> Color:
	if fraction >= 0.5:
		return PATIENCE_MID_COLOR.lerp(PATIENCE_FULL_COLOR, (fraction - 0.5) / 0.5)
	return PATIENCE_LOW_COLOR.lerp(PATIENCE_MID_COLOR, fraction / 0.5)
