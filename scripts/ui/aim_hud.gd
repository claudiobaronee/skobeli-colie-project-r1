class_name AimHud
extends CanvasLayer
## A mira do arco (o anel fecha conforme a corda vem) e dos cajados, a marca de
## que um tiro acertou e, puxando um peixe, as duas barras: o quanto ele já veio
## e o quanto a linha está esticada. A mesma na floresta e na masmorra.

const BAR := Vector2(420.0, 26.0)
const HIT_TIME := 0.22

## Quanto o arco está puxado (negativo: sem arco na mão).
var pull := -1.0
## A magia do cajado na mão, ou "".
var spell := ""
var fishing: Fishing
var _canvas := Control.new()
var _hit_left := 0.0
var _killed := false


func _init() -> void:
	name = "AimHud"
	layer = 0
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_canvas)
	add_child(_canvas)


func _process(delta: float) -> void:
	_hit_left = maxf(_hit_left - delta, 0.0)
	_canvas.queue_redraw()


## Um tiro acertou; `killed` se foi o último.
func mark_hit(killed: bool) -> void:
	_hit_left = HIT_TIME
	_killed = killed


func _draw_canvas() -> void:
	var middle := _canvas.size * 0.5
	if pull >= 0.0 or spell != "":
		var tint := UiIcons.CREAM if spell == "" else Magic.color_of(spell).lightened(0.25)
		_canvas.draw_circle(middle, 4.0, Color(UiIcons.INK, 0.7))
		_canvas.draw_circle(middle, 2.6, tint)
		if spell != "":
			for turn in range(4):
				var out := Vector2.RIGHT.rotated(PI * 0.25 + PI * 0.5 * float(turn))
				_canvas.draw_line(middle + out * 10.0, middle + out * 19.0, Color(UiIcons.INK, 0.6), 5.0, true)
				_canvas.draw_line(middle + out * 10.0, middle + out * 19.0, tint, 2.5, true)
		elif pull > 0.0:
			_canvas.draw_arc(middle, lerpf(34.0, 11.0, pull), 0.0, TAU, 40, Color(UiIcons.INK, 0.5), 5.0, true)
			_canvas.draw_arc(middle, lerpf(34.0, 11.0, pull), 0.0, TAU, 40, UiIcons.ACCENT if pull >= 1.0 else UiIcons.CREAM, 2.5, true)
	if _hit_left > 0.0:
		var strength := _hit_left / HIT_TIME
		for turn in range(4):
			var out := Vector2.RIGHT.rotated(PI * 0.25 + PI * 0.5 * float(turn))
			_canvas.draw_line(middle + out * (24.0 - strength * 8.0), middle + out * (36.0 - strength * 8.0), Color(Color("ff5a3c") if _killed else Color.WHITE, strength), 4.0, true)
	if fishing != null and fishing.state == Fishing.State.REEL:
		var corner := Vector2(middle.x - BAR.x * 0.5, _canvas.size.y * 0.7)
		_bar(corner, "Peixe", fishing.progress, UiIcons.PROGRESS)
		var strain := fishing.tension
		var color := Color("6b9a3a").lerp(Color("c9372c"), smoothstep(0.45, 0.85, strain))
		_bar(corner + Vector2(0.0, 58.0), "Linha", strain, color, 0.8)


func _bar(corner: Vector2, title: String, value: float, color: Color, danger := 1.0) -> void:
	var font := UiTheme.body_font()
	_canvas.draw_rect(Rect2(corner - Vector2(5, 5), BAR + Vector2(10, 10)), UiIcons.PANEL)
	if danger < 1.0:
		_canvas.draw_rect(Rect2(corner + Vector2(BAR.x * danger, 0.0), Vector2(BAR.x * (1.0 - danger), BAR.y)), Color("7a2a22"))
	_canvas.draw_rect(Rect2(corner, Vector2(BAR.x * clampf(value, 0.0, 1.0), BAR.y)), color)
	_canvas.draw_string_outline(font, corner + Vector2(10.0, 20.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, UiIcons.INK)
	_canvas.draw_string(font, corner + Vector2(10.0, 20.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiIcons.CREAM)
