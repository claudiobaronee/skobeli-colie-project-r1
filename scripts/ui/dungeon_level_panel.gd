class_name DungeonLevelPanel
extends TavernPanel
## A escolha do nível da masmorra, na boca da caverna: um cartão por nível
## com o nome, a dificuldade e o botão de descer. Os níveis ainda fechados
## dizem qual pergaminho os libera.

signal level_chosen(level_id: int)

var _levels: VBoxContainer


func _panel_width() -> float:
	return 820.0


func _panel_title() -> String:
	return "Descer à masmorra"


func _build_content() -> void:
	_levels = VBoxContainer.new()
	_levels.add_theme_constant_override("separation", 12)
	_content.add_child(_levels)


func _refresh() -> void:
	_clear(_levels)
	for level in DungeonLevels.LEVELS:
		var level_id := int(level["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		_levels.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var title := _label(32, _accent_color())
		title.text = "%d. %s" % [level_id, String(level["name"])]
		info.add_child(title)
		var detail := _label(FONT_SIZE)
		var unlocked := DungeonLevels.is_unlocked(level_id)
		if unlocked:
			detail.text = "Dificuldade %s" % DungeonLevels.difficulty_text(float(level["difficulty"]))
		else:
			var recipe := Catalog.recipe(String(level["unlock_recipe"]))
			detail.text = "Fechado: ache o pergaminho do %s" % (recipe.name.to_lower() if recipe != null else String(level["unlock_recipe"]))
			detail.modulate = Color(1, 1, 1, 0.6)
		info.add_child(detail)
		var wanted := GameState.day_plan.missing_from_level(level_id) if unlocked else PackedStringArray()
		if not wanted.is_empty():
			var demand := _label(FONT_SIZE, _accent_color())
			demand.text = "Para a demanda de hoje: %s" % " e ".join(wanted)
			info.add_child(demand)
		var button := Button.new()
		button.name = "Descer_%d" % level_id
		button.text = "Descer"
		button.disabled = not unlocked
		button.pressed.connect(func() -> void: choose(level_id))
		row.add_child(button)


## Escolhe o nível e fecha o painel; a taverna troca de cena.
func choose(level_id: int) -> void:
	if not DungeonLevels.is_unlocked(level_id):
		return
	close()
	level_chosen.emit(level_id)
