class_name ArmorPanel
extends TavernPanel
## O manequim de armadura, encostado na parede da frente da taverna. À
## esquerda o garçom girando devagar com o que está vestindo, os quatro
## espaços (elmo, peitoral, escudo e botas) e a soma do que a armadura dá; à
## direita a coleção, set por set. As peças só se acham na masmorra; as que
## ainda faltam aparecem apagadas.

## A armadura vestida mudou (o garçom troca de roupa no salão).
signal changed

const PREVIEW_SIZE := Vector2i(300, 330)
const LEFT_WIDTH := 430.0
const PIECE_WIDTH := 150.0
const COLLECTION_HEIGHT := 740.0
const SPIN_SPEED := 0.45

var _preview_model: Node3D
var _preview_pivot: Node3D
var _slots: VBoxContainer
var _summary: Label
var _set_line: Label
var _collection: VBoxContainer


func _panel_title() -> String:
	return "Manequim de armadura"


func _build_content() -> void:
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 28)
	_content.add_child(columns)

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = LEFT_WIDTH
	left.add_theme_constant_override("separation", 8)
	columns.add_child(left)
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", UiTheme.parchment(10))
	stage.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.add_child(_build_preview())
	left.add_child(stage)
	_slots = VBoxContainer.new()
	_slots.add_theme_constant_override("separation", 4)
	left.add_child(_slots)
	_summary = _label(20)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size.x = LEFT_WIDTH
	left.add_child(_summary)
	_set_line = _label(22, _accent_color())
	_set_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_line.custom_minimum_size.x = LEFT_WIDTH
	left.add_child(_set_line)

	_collection = VBoxContainer.new()
	_collection.add_theme_constant_override("separation", 10)
	_collection.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Com os quatro sets achados, a coleção é mais alta que a tela: ela rola.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = COLLECTION_HEIGHT
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_collection)
	columns.add_child(scroll)


func _process(delta: float) -> void:
	super(delta)
	if _preview_pivot != null and is_open():
		_preview_pivot.rotation.y += SPIN_SPEED * delta


func _refresh() -> void:
	ArmorLook.apply(_preview_model, GameState.equipped_armor(), false)
	_clear(_slots)
	for slot_key in ArmorData.SLOT_KEYS:
		_slots.add_child(_slot_row(slot_key))
	var stats := GameState.armor_stats()
	var lines: Array[String] = ["%d corações" % int(stats["hearts"])]
	if float(stats["reduction"]) > 0.0:
		lines.append("%d%% menos dano" % roundi(float(stats["reduction"]) * 100.0))
	if float(stats["block"]) > 0.0:
		lines.append("escudo segura %d%% de frente" % roundi(float(stats["block"]) * 100.0))
	if float(stats["dash_cooldown"]) > 0.0:
		lines.append("dash recarrega %s s antes" % ("%.2f" % float(stats["dash_cooldown"])).replace(".", ","))
	_summary.text = "Na masmorra: " + ", ".join(lines) + "."
	if String(stats["set"]) != "":
		_set_line.text = "Set completo, %s: %s." % [Catalog.armor_set_name(stats["set"]), Catalog.ARMOR_SETS[stats["set"]]["bonus"]]
	else:
		_set_line.text = "Vista as quatro peças do mesmo set para ganhar o bônus dele."
	_clear(_collection)
	for set_id in Catalog.ARMOR_SETS:
		_collection.add_child(_set_card(set_id))


## Um espaço vestido: ícone, nome da peça (ou vazio) e o botão de tirar.
func _slot_row(slot_key: String) -> Control:
	var piece := GameState.equipped_piece(slot_key)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon := _icon(UiIcons.armor_slot(ArmorData.slot_from_key(slot_key)), 34.0)
	if piece == null:
		icon.modulate = Color(1, 1, 1, 0.35)
	row.add_child(icon)
	var name_label := _label(22 if piece != null else 20, _text_color() if piece != null else Color(_text_color(), 0.55))
	name_label.text = piece.name if piece != null else "%s: nada" % ArmorData.SLOT_NAMES[ArmorData.slot_from_key(slot_key)]
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	if piece != null:
		var take_off := Button.new()
		take_off.text = "Tirar"
		take_off.add_theme_font_size_override("font_size", 18)
		take_off.pressed.connect(func() -> void:
			GameState.unequip_armor(slot_key)
			_hint.text = "%s: guardado no manequim." % piece.name
			changed.emit()
			_refresh_all.call_deferred())
		row.add_child(take_off)
	return row


## Um set: o nome, o bônus de vestir tudo e as quatro peças em cartas.
func _set_card(set_id: String) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiTheme.parchment(14))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 14)
	column.add_child(heading)
	heading.add_child(UiTheme.title_label(Catalog.armor_set_name(set_id), 28, UiTheme.INK, null, false))
	var bonus := _label(19, Color(UiTheme.INK, 0.8))
	bonus.text = "Set completo: " + String(Catalog.ARMOR_SETS[set_id]["bonus"])
	bonus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bonus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	heading.add_child(bonus)
	var pieces := HBoxContainer.new()
	pieces.add_theme_constant_override("separation", 10)
	column.add_child(pieces)
	for piece in Catalog.armor_set_pieces(set_id):
		pieces.add_child(_piece_card(piece))
	return card


func _piece_card(piece: ArmorData) -> Control:
	var owned := GameState.owns_armor(piece.id)
	var worn := GameState.is_equipped(piece.id)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = PIECE_WIDTH
	column.add_theme_constant_override("separation", 2)
	var icon := _icon(UiIcons.armor_slot(piece.slot), 40.0)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)
	var title := _label(19, UiTheme.INK)
	title.text = piece.name if owned else "???"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = PIECE_WIDTH
	column.add_child(title)
	var about := _label(15, Color(UiTheme.INK, 0.75))
	about.text = piece.describe() if owned else ("Na masmorra ou na bancada" if piece.is_craftable() and piece.set_id == "ferro_da_guarda" else ("Faça na bancada" if piece.is_craftable() else "Ainda na masmorra"))
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = PIECE_WIDTH
	column.add_child(about)
	if not owned:
		icon.modulate = Color(0.2, 0.15, 0.1, 0.35)
		return column
	var wear := Button.new()
	wear.add_theme_font_size_override("font_size", 18)
	wear.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if worn:
		wear.text = "Vestido"
		wear.disabled = true
	else:
		wear.text = "Vestir"
		wear.pressed.connect(func() -> void:
			if GameState.equip_armor(piece.id):
				_hint.text = "%s: vestido." % piece.name
				changed.emit()
			_refresh_all.call_deferred())
	column.add_child(wear)
	return column


func _icon(texture: Texture2D, icon_size: float) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(icon_size, icon_size)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


## Um palquinho 3D num mundo só dele, com o garçom vestido girando devagar.
func _build_preview() -> Control:
	var stage := make_stage(PREVIEW_SIZE)
	_preview_pivot = stage["pivot"]
	_preview_model = stage["model"]
	return stage["control"]


## O palquinho 3D (também usado pela tela de inventário): devolve
## {control, pivot, model}; quem usa gira o pivot e veste o model.
static func make_stage(preview_size: Vector2i) -> Dictionary:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.custom_minimum_size = Vector2(preview_size)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.size = preview_size
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(viewport)

	var pivot := Node3D.new()
	pivot.rotation.y = deg_to_rad(-25.0)
	viewport.add_child(pivot)
	var scene := load(Explorer.CHARACTER) as PackedScene
	var model := scene.instantiate() as Node3D if scene != null else Node3D.new()
	pivot.add_child(model)
	var animation := RigAnimations.attach(model, {"idle": "Idle_A"}, ["idle"])
	if animation != null:
		animation.play("idle")

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("8a93b8")
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var camera := Camera3D.new()
	camera.environment = environment
	camera.fov = 30.0
	camera.transform = Transform3D(Basis.looking_at(Vector3(0.0, -0.75, -6.0)), Vector3(0.0, 1.9, 6.0))
	viewport.add_child(camera)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffd9a8")
	key.light_energy = 1.3
	key.rotation_degrees = Vector3(-35.0, 30.0, 0.0)
	viewport.add_child(key)
	var rim := OmniLight3D.new()
	rim.light_color = DungeonTavern.CANDLE_COLOR
	rim.light_energy = 1.5
	rim.omni_range = 8.0
	rim.position = Vector3(-2.0, 3.0, -2.0)
	viewport.add_child(rim)
	return {"control": container, "pivot": pivot, "model": model}
