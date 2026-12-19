class_name UpgradePanel
extends TavernPanel
## O baú de melhorias, num canto da taverna. Mesas novas o jogador compra e
## posiciona onde quiser no salão; as da cozinha valem na hora.

## O jogador quer comprar esta mesa: o painel fecha e o garçom a posiciona.
signal place_requested(upgrade: UpgradeData)

var _upgrade_list: GridContainer


func _panel_title() -> String:
	return "Baú de melhorias"


func _build_content() -> void:
	_upgrade_list = _grid()
	_content.add_child(_upgrade_list)
	var note := _label(22, Color(UiIcons.CREAM, 0.75))
	note.text = "A mesa comprada vai para a frente do garçom: ande até o lugar e aperte E para deixá-la. Para mudar de lugar uma mesa que já existe, chegue perto dela e aperte E antes de abrir o salão."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = PANEL_WIDTH - 64.0
	_content.add_child(note)


func _refresh() -> void:
	_clear(_upgrade_list)
	for upgrade in Catalog.upgrades():
		var about := _label(FONT_SIZE)
		about.text = "%s   $%d\n%s" % [upgrade.name, upgrade.cost, upgrade.description]
		about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_upgrade_list.add_child(about)
		var buy := Button.new()
		buy.custom_minimum_size.x = 340.0
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var reason := GameState.why_not_buy(upgrade)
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
					_hint.text = "%s comprado." % upgrade.name
				_refresh_all.call_deferred())
		_upgrade_list.add_child(buy)
