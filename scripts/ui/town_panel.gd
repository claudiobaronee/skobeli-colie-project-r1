class_name TownPanel
extends TavernPanel
## A conversa com o dono de uma propriedade (Town): o que ele diz, o que o lugar
## dá, o preço de hoje e o botão de comprar. Com dívida, o Barão também a recebe.

signal bought(item: PropertyData)

const WIDTH := 860.0

var _place := ""
var _body: VBoxContainer


func _panel_width() -> float:
	return WIDTH


func _build_content() -> void:
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 14)
	_content.add_child(_body)


func talk(place: String) -> void:
	_place = place
	open()


func _refresh() -> void:
	_clear(_body)
	if _place == "":
		return
	var item := Town.property_at(_place)
	var mine := GameState.owns_property(item.id)
	_title.text = item.owner_name
	_status.text = "Cofre: %s     %d estrelas" % [GameState.coins_text(), GameState.reputation]
	_paragraph(item.sold_line if mine else item.pitch, 28, _text_color())

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.parchment(28))
	_body.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	column.add_child(UiTheme.title_label(item.name, 34, UiTheme.INK, null, false))
	var benefit := _label(24, UiTheme.INK)
	benefit.text = item.benefit
	benefit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	benefit.custom_minimum_size.x = WIDTH - 140.0
	column.add_child(benefit)
	if not mine:
		var price := GameState.property_price(item)
		var tags := HBoxContainer.new()
		tags.add_theme_constant_override("separation", 24)
		column.add_child(tags)
		tags.add_child(UpgradePanel.make_tag(UiIcons.COIN, "$%d" % price, GameState.can_afford(price)))
		tags.add_child(UpgradePanel.make_tag(UiIcons.STAR, "%d" % item.min_reputation, GameState.reputation >= item.min_reputation or GameState.debug_mode))
		var reason := GameState.why_not_buy_property(item)
		var buy := Button.new()
		buy.name = "Buy"
		buy.text = "Comprar" if reason == "" else reason
		buy.disabled = reason != ""
		buy.pressed.connect(_buy.bind(item))
		column.add_child(buy)

	if GameState.debt > 0 and _place == "mansao":
		var pay := Button.new()
		pay.name = "PayDebt"
		pay.text = "Pagar da dívida: $%d de $%d" % [mini(GameState.coins, GameState.debt), GameState.debt]
		pay.disabled = GameState.coins <= 0
		pay.pressed.connect(func() -> void:
			GameState.pay_debt()
			_refresh_all.call_deferred())
		_body.add_child(pay)
	_paragraph("Você tem %d de %d propriedades. Cada compra encarece as outras em %d%%." % [
		GameState.properties.size(), Catalog.properties().size(), roundi((GameState.PRICE_GROWTH - 1.0) * 100.0)], 21, Color(_text_color(), 0.75))


func _buy(item: PropertyData) -> void:
	if GameState.buy_property(item):
		bought.emit(item)
		# Uma compra pode trazer uma carta, que abre quando este painel fecha.
		close()


func _paragraph(text: String, font_size: int, color: Color) -> void:
	var label := _label(font_size, color)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = WIDTH - 80.0
	_body.add_child(label)
