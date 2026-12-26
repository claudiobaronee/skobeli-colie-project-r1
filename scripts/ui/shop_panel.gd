class_name ShopPanel
extends TavernPanel
## A banca de um morador do vilarejo (ShopData): o que ele diz, o que vende hoje e
## quanto ainda tem. O estoque volta no dia seguinte.

signal bought(good: Dictionary)

const COLUMNS := 3
const CARD_WIDTH := 300.0

var shop: ShopData
var _greeting: Label
var _cards: GridContainer


func _panel_width() -> float:
	return CARD_WIDTH * COLUMNS + 130.0


func _build_content() -> void:
	_greeting = _label(26)
	_greeting.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_greeting.custom_minimum_size.x = _panel_width() - 80.0
	_content.add_child(_greeting)
	_cards = GridContainer.new()
	_cards.columns = COLUMNS
	_cards.add_theme_constant_override("h_separation", 16)
	_cards.add_theme_constant_override("v_separation", 16)
	_content.add_child(_cards)


func talk(place: String) -> void:
	shop = Catalog.shop_at(place)
	if shop != null:
		open()


func _refresh() -> void:
	if shop == null:
		return
	_title.text = shop.owner_name
	_status.text = "%s     Cofre: %s" % [shop.name, GameState.coins_text()]
	_greeting.text = shop.greeting
	_clear(_cards)
	for good: Dictionary in shop.goods:
		_cards.add_child(_make_card(good))


## O que se tem da coisa em casa.
static func _stock(item_id: String) -> int:
	if Catalog.tool(item_id) != null:
		return GameState.tool_count(item_id)
	if Catalog.mineral(item_id) != null:
		return int(GameState.minerals.get(item_id, 0))
	return int(GameState.pantry.get(item_id, 0))


func _make_card(good: Dictionary) -> Control:
	var item_id := String(good["item"])
	var recipe := Catalog.recipe(item_id)
	var reason := GameState.why_not_shop(shop, good)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = CARD_WIDTH
	card.add_theme_stylebox_override("panel", UiTheme.parchment(20))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	column.add_child(heading)
	var picture := TextureRect.new()
	var item := Catalog.tool(item_id)
	picture.texture = recipe.icon if recipe != null else (item.icon if item != null else UiIcons.ingredient(item_id))
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(52, 52)
	heading.add_child(picture)
	var amount := int(good["amount"])
	var title := _label(24, UiTheme.INK)
	title.text = ("Receita: " if recipe != null else ("%d × " % amount if amount > 1 else "")) + Catalog.item_name(item_id)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(title)
	var details := _label(19, Color(UiTheme.INK, 0.85))
	if recipe != null:
		var parts: PackedStringArray = []
		for ingredient_id: String in recipe.ingredients:
			parts.append("%d %s" % [int(recipe.ingredients[ingredient_id]), Catalog.item_name(ingredient_id).to_lower()])
		details.text = "Leva %s. Vende por $%d." % [", ".join(parts), recipe.price]
	else:
		details.text = "Você tem %d. Hoje ainda há %d." % [_stock(item_id), GameState.shop_left(shop, good)]
	var ingredient := Catalog.ingredient(item_id)
	if ingredient != null and ingredient.keeps > 0:
		details.text += " Dura %d dias." % ingredient.keeps
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.custom_minimum_size = Vector2(CARD_WIDTH - 44.0, 50.0)
	column.add_child(details)
	var buy := Button.new()
	buy.name = "Buy"
	buy.add_theme_font_size_override("font_size", 23)
	buy.text = "Comprar por $%d" % int(good["price"]) if reason == "" else reason
	buy.disabled = reason != ""
	buy.pressed.connect(_buy.bind(good))
	column.add_child(buy)
	return card


func _buy(good: Dictionary) -> void:
	var learned: Array[RecipeData] = []
	if not GameState.buy_good(shop, good, learned):
		return
	Sfx.play("moeda")
	_refresh_all.call_deferred()
	if not learned.is_empty():
		_hint.text = "Receita nova: %s!" % learned[0].name
	bought.emit(good)
