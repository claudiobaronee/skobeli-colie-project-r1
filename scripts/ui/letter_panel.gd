class_name LetterPanel
extends TavernPanel
## Uma carta da história (Story), num pergaminho. Fechar marca a carta como
## lida e mostra a próxima, se houver.

const WIDTH := 860.0

var _text: Label
var _from: Label
var _letter := ""


func _panel_width() -> float:
	return WIDTH


func _panel_title() -> String:
	return "Carta"


func _panel_style() -> StyleBox:
	return UiTheme.parchment(56.0)


func _text_color() -> Color:
	return UiTheme.INK


func _accent_color() -> Color:
	return UiTheme.INK


func _heading_font() -> Font:
	return UiTheme.title_font()


func _build_content() -> void:
	_status.visible = false
	_text = _label(27)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = WIDTH - 112.0
	_content.add_child(_text)
	_from = _label(30)
	_from.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_content.add_child(_from)


## Abre a próxima carta por ler, se houver uma.
func show_pending() -> void:
	_letter = Story.pending()
	if _letter != "":
		open()


func close() -> void:
	if not is_open():
		return
	Story.mark_read(_letter)
	super.close()
	show_pending()


func _refresh() -> void:
	var letter: Dictionary = Story.LETTERS.get(_letter, {})
	_title.text = String(letter.get("title", ""))
	_text.text = String(letter.get("text", ""))
	_from.text = String(letter.get("from", ""))
