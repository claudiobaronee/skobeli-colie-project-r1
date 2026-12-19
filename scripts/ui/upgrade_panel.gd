class_name UpgradePanel
extends TavernPanel
## O baú de melhorias, num canto da taverna. Cada melhoria é um cartão com a
## imagem do que se compra (UpgradePreview), o preço e o que ela pede. Mesas
## novas o jogador compra e posiciona onde quiser no salão; as da cozinha e as
## ampliações do salão valem na hora.

## O jogador quer comprar esta mesa: o painel fecha e o garçom a posiciona.
signal place_requested(upgrade: UpgradeData)
## Uma melhoria que vale na hora (cozinha, ampliação) acabou de ser comprada.
signal bought(upgrade: UpgradeData)

const COLUMNS := 3
const CARD_WIDTH := 356.0
const PREVIEW_SIZE := Vector2i(332, 132)

var _cards: GridContainer


func _panel_title() -> String:
	return "Baú de melhorias"


func _build_content() -> void:
	_cards = GridContainer.new()
	_cards.columns = COLUMNS
	_cards.add_theme_constant_override("h_separation", 18)
	_cards.add_theme_constant_override("v_separation", 18)
	_content.add_child(_cards)
	var note := _label(20, Color(UiIcons.CREAM, 0.7))
	note.text = "Mesa comprada: ande até o lugar e aperte E para deixá-la. Para mover uma mesa, aperte E perto dela."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = PANEL_WIDTH - 64.0
	_content.add_child(note)


func _refresh() -> void:
	_clear(_cards)
	for upgrade in Catalog.upgrades():
		_cards.add_child(_make_card(upgrade))


func _make_card(upgrade: UpgradeData) -> Control:
	var reason := GameState.why_not_buy(upgrade)
	var owned := upgrade.kind != UpgradeData.Kind.TABLE and GameState.owns(upgrade.id)

	var card := PanelContainer.new()
	card.custom_minimum_size.x = CARD_WIDTH
	var border := UiIcons.ACCENT if reason == "" else Color(UiIcons.CREAM, 0.25)
	card.add_theme_stylebox_override("panel", PauseMenu.box_style(Color(0.08, 0.1, 0.12, 0.9), border, 2, 14, 12))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)

	var preview := UpgradePreview.make(upgrade, PREVIEW_SIZE)
	if reason != "" and not owned:
		preview.modulate = Color(1, 1, 1, 0.55)
	column.add_child(preview)

	var title := _label(26, UiIcons.ACCENT)
	title.text = upgrade.name
	column.add_child(title)

	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 14)
	column.add_child(tags)
	tags.add_child(_tag(UiIcons.COIN, "$%d" % upgrade.cost, GameState.can_afford(upgrade.cost)))
	if upgrade.min_reputation > 0:
		tags.add_child(_tag(UiIcons.STAR, "%d" % upgrade.min_reputation, GameState.reputation >= upgrade.min_reputation or GameState.debug_mode))
	match upgrade.kind:
		UpgradeData.Kind.TABLE:
			tags.add_child(_tag(UiIcons.PERSON, "%d lugares" % upgrade.table_capacity, true))
		UpgradeData.Kind.EXPANSION:
			tags.add_child(_tag(UiIcons.HAMMER, "+%d m" % int(upgrade.room_extra), true))

	var about := _label(18, Color(UiIcons.CREAM, 0.8))
	about.text = upgrade.description
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(CARD_WIDTH - 24.0, 0.0)
	column.add_child(about)

	var buy := Button.new()
	buy.add_theme_font_size_override("font_size", 22)
	if reason != "":
		buy.text = reason
		buy.disabled = true
	elif upgrade.kind == UpgradeData.Kind.TABLE:
		buy.text = "Comprar e posicionar"
		buy.pressed.connect(func() -> void:
			close()
			place_requested.emit(upgrade))
	else:
		buy.text = "Comprar"
		buy.pressed.connect(func() -> void:
			if GameState.buy_upgrade(upgrade):
				_hint.text = "%s: comprado." % upgrade.name
				bought.emit(upgrade)
			_refresh_all.call_deferred())
	column.add_child(buy)
	return card


## Um ícone com um número ao lado; fica vermelho quando falta.
func _tag(icon: Texture2D, text: String, ok: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var image := TextureRect.new()
	image.texture = icon
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(26, 26)
	row.add_child(image)
	var label := _label(22, UiIcons.CREAM if ok else Color("ff7b6b"))
	label.text = text
	row.add_child(label)
	return row
