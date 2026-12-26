class_name UiTheme
extends RefCounted
## O visual da interface, com cara de taverna: pergaminho, madeira com cravos
## de latão, couro costurado e a lousa de giz. As texturas são desenhadas aqui
## mesmo, pixel a pixel, na primeira vez que alguém pede (e ficam guardadas),
## então não há arquivo de imagem para manter.
##
## install() põe as fontes e os botões no tema padrão do Godot: vale para toda
## a interface, sem tema em cada painel. Os painéis pedem as caixas daqui
## (parchment(), wood(), leather(), chalkboard(), key_cap()).
##
## As fontes vêm com o jogo, em assets/fonts (licença OFL): IM Fell English SC
## nos títulos, EB Garamond no texto e Caveat no giz da lousa.

# --- Cores --------------------------------------------------------------------

const PAPER := Color("ecd9ae")
const PAPER_DARK := Color("c9a46c")
const PAPER_BURN := Color("8b5a2b")
const PAPER_EDGE := Color("4a2c16")
const WOOD_DARK := Color("2e1c11")
const WOOD_LIGHT := Color("6a4226")
const WOOD_EDGE := Color("170d07")
const LEATHER_DARK := Color("4a2716")
const LEATHER_LIGHT := Color("7d4a2a")
const THREAD := Color("e0c08e")
const BRASS := Color("c99a3e")
const BRASS_LIGHT := Color("f6dc8e")
const BRASS_DARK := Color("5e4318")
const SLATE := Color("1b2420")
const SLATE_LIGHT := Color("34433b")
const CHALK := Color("f1efe6")
## Texto escuro sobre pergaminho e claro sobre madeira.
const INK := Color("3b2516")
const CREAM := Color("fbeccb")
const GOLD := Color("f4c95d")

## Fontes OFL em assets/fonts (créditos em ASSET_CREDITS.md).
const TITLE_FONT_PATH := "res://assets/fonts/IMFellEnglishSC-Regular.ttf"
const BODY_FONT_PATH := "res://assets/fonts/EBGaramond-wght.ttf"
const CHALK_FONT_PATH := "res://assets/fonts/Caveat-wght.ttf"

static var _cache: Dictionary = {}


# --- Fontes -------------------------------------------------------------------

## Para títulos: IM Fell English SC, uma fonte de livro antigo já em versaletes,
## um pouco engrossada para ler bem por cima da madeira.
static func title_font() -> Font:
	if not _cache.has("title_font"):
		var variation := FontVariation.new()
		variation.base_font = load(TITLE_FONT_PATH)
		variation.variation_embolden = 0.35
		variation.spacing_glyph = 1
		_cache["title_font"] = variation
	return _cache["title_font"]


## Texto corrido: EB Garamond, no peso semibold.
static func body_font() -> Font:
	if not _cache.has("body_font"):
		_cache["body_font"] = _weighted(BODY_FONT_PATH, 600)
	return _cache["body_font"]


## Letra de mão para a lousa: Caveat.
static func chalk_font() -> Font:
	if not _cache.has("chalk_font"):
		_cache["chalk_font"] = _weighted(CHALK_FONT_PATH, 600)
	return _cache["chalk_font"]


## Uma fonte variável num peso só (o eixo "wght").
static func _weighted(path: String, weight: int) -> Font:
	var variation := FontVariation.new()
	variation.base_font = load(path)
	variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return variation


# --- Tema ---------------------------------------------------------------------

## Põe as fontes e os controles da taverna no tema padrão do Godot. Chamar uma
## vez, antes de montar a interface.
static func install() -> void:
	if _cache.has("installed"):
		return
	_cache["installed"] = true
	ThemeDB.fallback_font = body_font()
	var theme := ThemeDB.get_default_theme()
	theme.default_font = body_font()
	theme.merge_with(make_theme())


## Botões de madeira, abas, réguas e caixas de marcar no estilo da taverna.
static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = body_font()
	theme.default_font_size = 28
	for type in ["Label", "Button", "OptionButton", "CheckButton", "CheckBox"]:
		theme.set_color("font_color", type, CREAM)
	for type in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		theme.set_color("font_hover_color", type, GOLD)
		theme.set_color("font_focus_color", type, CREAM)
		theme.set_color("font_pressed_color", type, BRASS_LIGHT)
		theme.set_color("font_hover_pressed_color", type, GOLD)
		theme.set_color("font_disabled_color", type, Color(CREAM, 0.72))
		theme.set_color("font_outline_color", type, WOOD_EDGE)
		theme.set_constant("outline_size", type, 4)
	for type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, button("normal"))
		theme.set_stylebox("hover", type, button("hover"))
		theme.set_stylebox("pressed", type, button("pressed"))
		theme.set_stylebox("hover_pressed", type, button("pressed"))
		theme.set_stylebox("focus", type, button("focus"))
		theme.set_stylebox("disabled", type, button("disabled"))
	# As caixas de marcar ficam sem moldura: só o texto e a caixinha.
	for type in ["CheckBox", "CheckButton"]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			theme.set_stylebox(state, type, _empty(6))
		theme.set_stylebox("focus", type, _empty(6))
	var track := _flat(Color(WOOD_EDGE, 0.85), BRASS_DARK, 2, 3)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var filled := _flat(BRASS, BRASS_LIGHT, 1, 3)
	filled.content_margin_top = 5
	filled.content_margin_bottom = 5
	theme.set_stylebox("slider", "HSlider", track)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)
	theme.set_icon("grabber", "HSlider", _stud_texture(24))
	theme.set_icon("grabber_highlight", "HSlider", _stud_texture(28))
	theme.set_stylebox("panel", "TabContainer", parchment(26))
	theme.set_stylebox("tab_selected", "TabContainer", button("normal"))
	theme.set_stylebox("tab_hovered", "TabContainer", button("hover"))
	theme.set_stylebox("tab_unselected", "TabContainer", button("disabled"))
	theme.set_font("font", "TabContainer", title_font())
	theme.set_color("font_selected_color", "TabContainer", GOLD)
	theme.set_color("font_hovered_color", "TabContainer", CREAM)
	theme.set_color("font_unselected_color", "TabContainer", Color(CREAM, 0.7))
	theme.set_stylebox("panel", "PopupMenu", wood(16))
	theme.set_color("font_color", "PopupMenu", CREAM)
	theme.set_color("font_hover_color", "PopupMenu", GOLD)
	theme.set_stylebox("hover", "PopupMenu", _flat(Color(BRASS, 0.3), Color(0, 0, 0, 0), 0, 4))
	return theme


## Rótulo com a fonte de título.
static func title_label(text: String, font_size: int, color: Color = GOLD, font: Font = null, outline := true) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font if font != null else title_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if outline and color.get_luminance() > 0.5:
		label.add_theme_color_override("font_outline_color", WOOD_EDGE)
		label.add_theme_constant_override("outline_size", 8)
	return label


## Um enfeite de separação: duas linhas de latão com um losango no meio.
static func divider(width: float, color: Color = BRASS) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(width, 14)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.draw.connect(func() -> void:
		var mid := holder.size * 0.5
		var half := minf(width, holder.size.x) * 0.5
		holder.draw_line(Vector2(mid.x - half, mid.y), Vector2(mid.x - 12, mid.y), color, 2.0, true)
		holder.draw_line(Vector2(mid.x + 12, mid.y), Vector2(mid.x + half, mid.y), color, 2.0, true)
		holder.draw_colored_polygon(PackedVector2Array([
			mid + Vector2(0, -6), mid + Vector2(7, 0), mid + Vector2(0, 6), mid + Vector2(-7, 0)
		]), color)
		holder.draw_circle(Vector2(mid.x - half, mid.y), 2.5, color)
		holder.draw_circle(Vector2(mid.x + half, mid.y), 2.5, color))
	return holder


# --- Caixas -------------------------------------------------------------------

## Pergaminho com as bordas queimadas e uma sombra embaixo.
static func parchment(content_margin := 22.0) -> StyleBoxTexture:
	return _box("parchment", Callable(UiTheme, "_parchment_image"), 34, content_margin)


## A altura mínima de quem usa parchment_strip: menor que isso, as bordas de
## cima e de baixo se espremem.
const STRIP_HEIGHT := 84.0


## Uma tira de pergaminho para uma linha só (a dica do alto da tela), desenhada
## já comprida; o papel quadrado, esticado nela, virava uma faixa clara.
static func parchment_strip() -> StyleBoxTexture:
	var style := _box("parchment_strip", func() -> Image: return _parchment_image(560, 96), 32, 0.0)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 18
	style.content_margin_bottom = 20
	# Um pouco mais escuro que o papel dos painéis, para não ofuscar.
	style.modulate_color = Color(0.9, 0.88, 0.85)
	return style


## Placa de madeira escura com cravos de latão nos cantos.
static func wood(content_margin := 14.0) -> StyleBoxTexture:
	return _box("wood", func() -> Image: return _plank_image(WOOD_DARK, WOOD_LIGHT, false), 18, content_margin)


## Painel grande de tábuas pregadas (menus e baú), para a madeira não esticar.
static func wood_panel(content_margin := 40.0) -> StyleBoxTexture:
	return _box("wood_panel", func() -> Image: return _plank_image(WOOD_DARK, WOOD_LIGHT, false, 384, 320, 5), 20, content_margin)


## Couro costurado (o saquinho das moedas).
static func leather(content_margin := 14.0) -> StyleBoxTexture:
	return _box("leather", func() -> Image: return _plank_image(LEATHER_DARK, LEATHER_LIGHT, true), 18, content_margin)


## Quadro-negro com moldura de madeira, para a lousa do cardápio.
static func chalkboard(content_margin := 40.0) -> StyleBoxTexture:
	return _box("chalkboard", Callable(UiTheme, "_chalkboard_image"), 40, content_margin)


## Uma tecla desenhada: plaquinha de osso com a borda de baixo mais grossa.
static func key_cap() -> StyleBoxFlat:
	var style := _flat(Color("efe2c2"), INK, 2, 6)
	style.border_width_bottom = 6
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0, 2)
	return style


## Botão de madeira: normal, hover (mais claro), pressed (mais escuro e
## afundado), focus (contorno de latão) e disabled (apagado).
static func button(state: String) -> StyleBox:
	if state == "focus":
		var focus := _flat(Color(0, 0, 0, 0), GOLD, 3, 6)
		focus.expand_margin_left = 2
		focus.expand_margin_right = 2
		focus.expand_margin_top = 2
		focus.expand_margin_bottom = 2
		return focus
	var style := wood(0.0)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	match state:
		"hover":
			style.modulate_color = Color(1.35, 1.25, 1.1)
		"pressed":
			style.modulate_color = Color(0.75, 0.7, 0.65)
			style.content_margin_top = 13
			style.content_margin_bottom = 9
		"disabled":
			style.modulate_color = Color(0.72, 0.68, 0.64, 0.92)
	return style


static func _box(key: String, painter: Callable, texture_margin: float, content_margin: float) -> StyleBoxTexture:
	var texture: Texture2D = _cache.get(key)
	if texture == null:
		texture = ImageTexture.create_from_image(painter.call())
		_cache[key] = texture
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.set_texture_margin_all(texture_margin)
	style.set_content_margin_all(content_margin)
	return style


static func _flat(fill: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	return style


static func _empty(margin: float) -> StyleBoxEmpty:
	var style := StyleBoxEmpty.new()
	style.set_content_margin_all(margin)
	return style


# --- Desenho das texturas -----------------------------------------------------

static func _noise(seed_value: int, frequency: float, octaves := 3) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	return noise


## 0..1
static func _n(noise: FastNoiseLite, x: float, y: float) -> float:
	return noise.get_noise_2d(x, y) * 0.5 + 0.5


static func _parchment_image(width := 256, height := 256) -> Image:
	var pad := 10.0
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var mottle := _noise(11, 0.012, 4)
	var fiber := _noise(12, 0.22, 2)
	var rim := _noise(13, 0.05, 2)
	var far_x := float(width - 1) - pad
	var far_y := float(height - 1) - pad
	for y in range(height):
		for x in range(width):
			var wobble := (_n(rim, x, y) - 0.5) * 7.0
			var inside := minf(minf(x - pad, far_x - x), minf(y - pad, far_y - y)) + wobble
			if inside >= 0.0:
				var spots := clampf((_n(mottle, x, y) - 0.35) * 1.6, 0.0, 1.0)
				var color := PAPER.lerp(PAPER_DARK, spots * 0.75 + (_n(fiber, x, y) - 0.5) * 0.3)
				var burn := clampf(1.0 - inside / 16.0, 0.0, 1.0)
				color = color.lerp(PAPER_BURN, burn * burn * 0.9)
				if inside < 1.6:
					color = color.lerp(PAPER_EDGE, 0.85)
				color.a = clampf(inside + 0.6, 0.0, 1.0)
				image.set_pixel(x, y, color)
			else:
				# Sombra suave um pouco para baixo e para a direita.
				var shadow := minf(minf(x - pad - 2.0, far_x + 3.0 - x), minf(y - pad - 5.0, far_y + 6.0 - y)) + wobble
				var alpha := clampf(1.0 + shadow / 7.0, 0.0, 1.0) * 0.5
				image.set_pixel(x, y, Color(0.05, 0.02, 0.0, alpha))
	return image


## Placa com veios na horizontal, borda escura chanfrada, luz em cima e
## cravos de latão nos cantos; `stitched` troca os cravos por uma costura.
static func _plank_image(dark: Color, light: Color, stitched: bool, width := 128, height := 72, boards := 1) -> Image:
	var board := float(height) / float(boards)
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	var grain := _noise(21 if not stitched else 31, 0.045, 3)
	var knots := _noise(22, 0.09, 1)
	var cut := 6.0
	for y in range(height):
		for x in range(width):
			var fx := float(x)
			var fy := float(y)
			var edge := minf(minf(fx, width - 1.0 - fx), minf(fy, height - 1.0 - fy))
			# Cantos chanfrados.
			var corner := minf(minf(fx + fy, (width - 1.0 - fx) + fy), minf(fx + (height - 1.0 - fy), (width - 1.0 - fx) + (height - 1.0 - fy))) - cut
			var d := minf(edge, corner * 0.7071)
			if d < 0.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var n := _n(grain, fx * 0.35, fy * 2.2)
			var lines := 0.5 + 0.5 * sin(fy * 0.9 + n * 9.0)
			var color := dark.lerp(light, lines * 0.55 + (_n(knots, fx, fy) - 0.5) * 0.35)
			if stitched:
				color = dark.lerp(light, 0.35 + (n - 0.5) * 0.5 + (_n(knots, fx * 2.0, fy * 2.0) - 0.5) * 0.2)
			# Junta entre as tábuas: um risco escuro com luz logo abaixo.
			var seam := fmod(fy, board)
			if boards > 1 and fy > board * 0.5 and seam < 2.0:
				color = color.darkened(0.55 if seam < 1.0 else 0.25)
			elif boards > 1 and fy > board * 0.5 and seam < 4.0:
				color = color.lightened(0.08)
			if d < 2.5:
				color = WOOD_EDGE.lerp(color, d / 2.5 * 0.4)
			elif fy < 6.0:
				color = color.lightened(0.18 * (1.0 - (fy - 2.5) / 3.5))
			elif fy > height - 7.0:
				color = color.darkened(0.3)
			if stitched and absf(d - 6.0) < 0.9 and int(fx + fy) % 7 < 4:
				color = THREAD
			color.a = clampf(d + 0.6, 0.0, 1.0)
			image.set_pixel(x, y, color)
	if not stitched:
		for spot in [Vector2(9, 9), Vector2(width - 10, 9), Vector2(9, height - 10), Vector2(width - 10, height - 10)]:
			_paint_stud(image, spot, 3.4)
	return image


## Um cravo de latão redondo, com brilho em cima à esquerda.
static func _paint_stud(image: Image, center: Vector2, radius: float) -> void:
	for y in range(int(center.y - radius - 2), int(center.y + radius + 3)):
		for x in range(int(center.x - radius - 2), int(center.x + radius + 3)):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			var offset := Vector2(x, y) - center
			var d := offset.length()
			if d > radius + 0.8:
				continue
			var light := clampf(1.0 - (offset + Vector2(1.2, 1.2)).length() / radius, 0.0, 1.0)
			var color := BRASS_DARK.lerp(BRASS, 0.6).lerp(BRASS_LIGHT, light)
			if d > radius - 0.8:
				color = BRASS_DARK
			var under := image.get_pixel(x, y)
			image.set_pixel(x, y, under.lerp(Color(color, under.a), clampf(radius + 0.8 - d, 0.0, 1.0)))


static func _stud_texture(size: int) -> Texture2D:
	var key := "stud_%d" % size
	if not _cache.has(key):
		var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
		_paint_stud(image, Vector2(size, size) * 0.5 - Vector2(0.5, 0.5), size * 0.5 - 1.5)
		_cache[key] = ImageTexture.create_from_image(image)
	return _cache[key]


## Ardósia escura com manchas de giz apagado, numa moldura de madeira.
static func _chalkboard_image() -> Image:
	var size := 256
	var frame := 22.0
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var smudge := _noise(41, 0.015, 4)
	var dust := _noise(42, 0.3, 1)
	var grain := _noise(43, 0.05, 3)
	for y in range(size):
		for x in range(size):
			var fx := float(x)
			var fy := float(y)
			var edge := minf(minf(fx, size - 1.0 - fx), minf(fy, size - 1.0 - fy))
			var color: Color
			if edge < frame:
				# Moldura: veios correm ao longo de cada lado.
				var along := fx if minf(fy, size - 1.0 - fy) < minf(fx, size - 1.0 - fx) else fy
				var across := edge
				var lines := 0.5 + 0.5 * sin(across * 1.1 + _n(grain, along * 0.3, across * 2.0) * 8.0)
				color = WOOD_DARK.lerp(WOOD_LIGHT, lines * 0.6)
				if edge < 2.0:
					color = WOOD_EDGE
				elif edge > frame - 3.0:
					color = color.darkened(0.45)
				elif edge < 5.0:
					color = color.lightened(0.15)
			else:
				var smear := clampf((_n(smudge, fx, fy) - 0.4) * 1.5, 0.0, 1.0)
				color = SLATE.lerp(SLATE_LIGHT, smear * 0.7)
				if _n(dust, fx, fy) > 0.82:
					color = color.lerp(CHALK, 0.08)
				# Sombra da moldura sobre a ardósia.
				var inner := edge - frame
				if inner < 6.0:
					color = color.darkened(0.35 * (1.0 - inner / 6.0))
			image.set_pixel(x, y, color)
	return image
