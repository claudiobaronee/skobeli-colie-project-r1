class_name Wilds
extends Node3D
## O lado de fora, a leste do vilarejo: a floresta (lenha, plantas e caça), o
## rio (pesca) e as ruínas (enigma e baú), que o garçom visita antes de abrir o
## salão. O mapa e as regras estão em WildsMap; aqui ficam as coisas de cada
## dia, a ferramenta que aparece na mão conforme o que está perto (machado,
## arco ou vara) e o que E e o clique fazem. A cena principal (restaurant_demo)
## chama update a cada quadro, action e hints para a tela e interact no E.

## A que distância se corta, colhe e recolhe.
const REACH := 2.3
const CHOP_DELAY := 0.2
const CHOP_COOLDOWN := 0.62
## Quanto tempo o arco leva para puxar todo, e a velocidade da flecha.
const DRAW_TIME := 0.75
const ARROW_SPEED_MIN := 13.0
const ARROW_SPEED_MAX := 36.0
const ARROW_COOLDOWN := 0.45
## Quanto a ferramenta espera para trocar, para não piscar entre duas.
const SWITCH_TIME := 0.22
const LOST_TEXTS := {
	"cedo": "Recolheu a linha antes de o peixe morder.",
	"tarde": "O peixe levou a isca. Aperte assim que a boia afundar!",
	"arrebentou": "A linha arrebentou! Solte quando a barra ficar vermelha.",
	"fugiu": "O peixe escapou.",
}

var room_width: float
var room_size: float
var player: CharacterBody3D
var camera: FollowCamera
var hud: Hud
var waiter_hands: WaiterHands

var trees: Array[WildTree] = []
var plants: Array[WildPlant] = []
var animals: Array[WildAnimal] = []
var ruins: Ruins
var fishing := Fishing.new()
var held: HeldItem
## A ferramenta na mão agora (null: mão livre).
var tool: ToolData
## Dá para usar as coisas agora (antes do turno, sem painel aberto).
var enabled := false

var _day_content: Node3D
var _screen: WildsHud
var _target: Dictionary = {}
var _switch_left := 0.0
var _chop_left := -1.0
var _chop_target: WildTree
var _cooldown := 0.0
var _drawing := false
var _draw_time := 0.0
## Quantas flechas já soltou: depois das primeiras, a dica do arco some.
var _shots := 0
var _cast_from := Vector3.ZERO
var _cast_spot := Vector3.ZERO
var _bobber: Node3D
var _line: MeshInstance3D


func _init(p_room_width: float, p_room_size: float) -> void:
	name = "Wilds"
	room_width = p_room_width
	room_size = p_room_size


## Liga ao garçom, à câmera e à tela.
func attach(p_player: CharacterBody3D, p_camera: FollowCamera, p_hud: Hud, p_hands: WaiterHands) -> void:
	player = p_player
	camera = p_camera
	hud = p_hud
	waiter_hands = p_hands
	held = HeldItem.new()
	held.camera = camera
	camera.hand_anchor(0).add_child(held)
	_screen = WildsHud.new()
	_screen.fishing = fishing
	add_child(_screen)


func _ready() -> void:
	_build_cover()
	_build_sign()
	_build_line()
	fishing.bit.connect(_on_bite)
	fishing.caught.connect(_on_caught)
	fishing.lost.connect(_on_lost)
	refresh()


func _exit_tree() -> void:
	if is_instance_valid(held):
		held.queue_free()
	if is_instance_valid(waiter_hands):
		waiter_hands.show_hand(0, true)


## Põe as coisas de hoje: as árvores e plantas que já voltaram, os bichos que
## não foram caçados e o enigma do dia.
func refresh() -> void:
	fishing.cancel()
	_target = {}
	if _day_content != null:
		_day_content.queue_free()
	_day_content = Node3D.new()
	_day_content.name = "Today"
	add_child(_day_content)
	trees.clear()
	plants.clear()
	animals.clear()
	for spec in WildsMap.trees(GameState.world_seed, room_width):
		var tree := WildTree.new(spec, GameState.wild_ready(spec["key"], WildsMap.TREE_REST))
		_day_content.add_child(tree)
		trees.append(tree)
	for spec in WildsMap.plants(GameState.world_seed, room_width):
		var plant := WildPlant.new(spec, GameState.wild_ready(spec["key"], WildsMap.PLANT_REST))
		_day_content.add_child(plant)
		plants.append(plant)
	for spec in WildsMap.animals(GameState.world_seed, GameState.day, room_width):
		if GameState.wild_ready(spec["key"], WildsMap.DAILY):
			var animal := WildAnimal.new(spec, room_width)
			animal.trees = trees
			_day_content.add_child(animal)
			animals.append(animal)
	ruins = Ruins.new(RuinPuzzle.make(GameState.world_seed, GameState.day), not GameState.wild_ready("ruinas", WildsMap.DAILY))
	ruins.position = WildsMap.ruins_center(room_width)
	_day_content.add_child(ruins)


## O garçom está do lado de fora do vilarejo.
func is_outside() -> bool:
	return player != null and player.global_position.x > WildsMap.west_edge(room_width) - 1.0


## Ocupado demais para andar: puxando um peixe ou lançando a linha.
func is_busy() -> bool:
	return fishing.state == Fishing.State.REEL or fishing.state == Fishing.State.CAST


func update(delta: float, p_enabled: bool) -> void:
	enabled = p_enabled and is_outside()
	if player == null:
		return
	if player.global_position.x > WildsMap.west_edge(room_width) - 25.0:
		var loud := Input.is_action_pressed("run") and Vector2(player.velocity.x, player.velocity.z).length() > 1.0
		for animal in animals:
			animal.live(delta, player.global_position, loud)
	_cooldown = maxf(_cooldown - delta, 0.0)
	if not enabled:
		fishing.cancel()
		_drawing = false
		_target = {}
	else:
		_target = find_target()
	_update_fishing(delta)
	_update_chop(delta)
	_update_bow(delta)
	_update_tool(delta)


# --- O que está perto ---------------------------------------------------------------

## O que E faz agora: "kind" (animal, plant, ruin, tree ou water) e o alvo.
func find_target() -> Dictionary:
	var here := player.global_position
	var ahead := camera.ground_forward()
	var best := {}
	var best_distance := REACH
	var consider := func(kind: String, thing: Variant, spot: Vector3, distance_bonus: float, facing: float) -> void:
		var to := spot - here
		to.y = 0.0
		var distance := to.length() - distance_bonus
		if distance < best_distance and (to.length() < 0.5 or to.normalized().dot(ahead) > facing):
			best_distance = distance
			best.clear()
			best.merge({"kind": kind, "thing": thing})
	for animal in animals:
		if not animal.is_alive():
			consider.call("animal", animal, animal.global_position, 0.6, 0.0)
	for plant in plants:
		if plant.ripe:
			consider.call("plant", plant, plant.global_position, 0.4, 0.2)
	var piece := ruins.nearest(here)
	if piece >= 0:
		best = {"kind": "ruin", "thing": piece}
		return best
	for tree in trees:
		if tree.standing:
			consider.call("tree", tree, tree.global_position, 0.3, 0.55)
	if best.is_empty():
		var spot := water_spot()
		if spot != Vector3.INF:
			best = {"kind": "water", "thing": spot}
	return best


## Onde a boia cairia, olhando para o rio de perto dele, ou Vector3.INF.
func water_spot() -> Vector3:
	var here := player.global_position
	if WildsMap.river_distance(room_width, Vector2(here.x, here.z)) > 2.2:
		return Vector3.INF
	var ahead := camera.ground_forward()
	for reach: float in [5.0, 4.2, 3.4, 2.6]:
		var spot := here + ahead * reach
		var flat := Vector2(spot.x, spot.z)
		if WildsMap.river_distance(room_width, flat) < -0.7 and not WildsMap.is_dry(room_width, flat):
			return Vector3(spot.x, WildRiver.WATER_LEVEL, spot.z)
	return Vector3.INF


## O ícone da ação para o balão de E, ou vazio. "blocked" se falta a ferramenta.
func action() -> Dictionary:
	if not enabled:
		return {}
	if fishing.is_active():
		return {"kind": "wilds", "icon": UiIcons.ROD} if fishing.state in [Fishing.State.BITE, Fishing.State.REEL] else {}
	match String(_target.get("kind", "")):
		"animal":
			return {"kind": "wilds", "icon": UiIcons.GAME_MEAT if (_target["thing"] as WildAnimal).deer else UiIcons.RABBIT}
		"plant":
			return {"kind": "wilds", "icon": UiIcons.ingredient((_target["thing"] as WildPlant).id)}
		"tree":
			return {"kind": "wilds", "icon": GameState.best_tool(ToolData.Kind.AXE).icon}
		"ruin":
			return {"kind": "wilds", "icon": UiIcons.STAR if int(_target["thing"]) == Ruins.CHEST_PIECE else UiIcons.HAND}
		"water":
			var ready := GameState.best_tool(ToolData.Kind.ROD) != null and WildsMap.fish_left() > 0
			return {"kind": "wilds" if ready else "blocked", "icon": UiIcons.ROD}
	return {}


## As dicas do alto da tela, no formato de Hud.set_hint.
func hints() -> Array:
	if not enabled:
		return []
	var key := GameSettings.key_text("interact")
	match fishing.state:
		Fishing.State.CAST, Fishing.State.WAIT:
			return [["...", "espere a boia afundar"]]
		Fishing.State.BITE:
			return [[key, "fisgar agora!"]]
		Fishing.State.REEL:
			return [[key, "segure para puxar, solte antes de a linha arrebentar"]]
	match String(_target.get("kind", "")):
		"water":
			if GameState.best_tool(ToolData.Kind.ROD) == null:
				return [["!", "fabrique a vara de pesca na bancada (%s)" % Catalog.tool("vara_de_pesca").recipe_text()]]
			if WildsMap.fish_left() <= 0:
				return [["!", "os peixes já se espantaram por hoje"]]
			return [[key, "pescar. Hoje tem " + fish_text()]]
		"tree":
			return [[key, "cortar lenha"]]
		"ruin":
			return [[key, "abrir o baú" if int(_target["thing"]) == Ruins.CHEST_PIECE else "mexer"]]
		"plant", "animal":
			return [[key, "recolher"]]
	if _shots < 3 and tool != null and tool.kind == ToolData.Kind.BOW and ruins.global_position.distance_to(player.global_position) > WildsMap.RUINS_RADIUS + 2.0:
		return [["Clique", "segure para puxar o arco e solte"]]
	return []


## Os peixes de hoje: "lambari, truta e bagre".
static func fish_text() -> String:
	var names: PackedStringArray = []
	for id in WildsMap.fish_today(GameState.world_seed, GameState.day):
		names.append(Catalog.item_name(id).to_lower())
	var last := names[names.size() - 1]
	names.remove_at(names.size() - 1)
	return ", ".join(names) + " e " + last


# --- O que se faz ----------------------------------------------------------------------

## E (ou o clique com o machado e a vara).
func interact() -> void:
	if not enabled:
		return
	if fishing.is_active():
		fishing.press()
		return
	match String(_target.get("kind", "")):
		"animal":
			_collect_animal(_target["thing"])
		"plant":
			_pick(_target["thing"])
		"tree":
			_swing_at(_target["thing"])
		"ruin":
			_touch_ruin(int(_target["thing"]))
		"water":
			_cast(_target["thing"])


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or not event.is_action("attack"):
		return
	if event.is_action_pressed("attack"):
		# O clique que prende o mouse na janela não conta.
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if tool != null and tool.kind == ToolData.Kind.BOW and not fishing.is_active():
			if _cooldown <= 0.0:
				_drawing = true
				_draw_time = 0.0
				Sfx.play("arco", -6.0)
		elif fishing.is_active() or String(_target.get("kind", "")) in ["tree", "water"]:
			interact()
	elif _drawing:
		shoot(clampf(_draw_time / DRAW_TIME, 0.0, 1.0))


func _swing_at(tree: WildTree) -> void:
	if _cooldown > 0.0 or _chop_left >= 0.0:
		return
	_equip(GameState.best_tool(ToolData.Kind.AXE))
	_cooldown = CHOP_COOLDOWN
	_chop_left = CHOP_DELAY
	_chop_target = tree
	held.swing()
	Sfx.play("golpe", -8.0, 0.8)


func _update_chop(delta: float) -> void:
	if _chop_left >= 0.0:
		_chop_left -= delta
		if _chop_left < 0.0:
			chop(_chop_target)
	elif enabled and _cooldown <= 0.0 and String(_target.get("kind", "")) == "tree" and tool != null and tool.kind == ToolData.Kind.AXE \
			and (Input.is_action_pressed("interact") or (Input.is_action_pressed("attack") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)):
		# Segurando, uma machadada sai atrás da outra.
		_swing_at(_target["thing"])


## A machadada chegou na árvore. Se ela cai, a lenha vai para o baú de casa.
func chop(tree: WildTree) -> void:
	if not is_instance_valid(tree) or not tree.standing:
		held.impact("")
		return
	held.impact("rock")
	camera.kick(0.22)
	Sfx.play_any("machado", 2)
	_chips(tree)
	if not tree.chop(GameState.best_tool(ToolData.Kind.AXE).chop_power, player.global_position):
		return
	Sfx.play("arvore_racha", -2.0)
	_gain(tree.key, {"madeira": _wood_from(tree.key)})


## Quanta lenha a árvore dá (sempre a mesma no mesmo dia).
static func _wood_from(key: String) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([GameState.world_seed, GameState.day, key])
	return Catalog.mineral("madeira").roll_yield(rng)


func _pick(plant: WildPlant) -> void:
	if not plant.ripe:
		return
	plant.pick()
	waiter_hands.reach(1)
	_gain(plant.key, {plant.id: plant.amount})


func _collect_animal(animal: WildAnimal) -> void:
	animals.erase(animal)
	waiter_hands.reach(1)
	_gain(animal.key, (animal.stats()["items"] as Dictionary).duplicate())
	DustCloud.spawn(_day_content, animal.global_position + Vector3(0.0, 0.2, 0.0))
	animal.queue_free()


## Guarda o que se tirou e conta na tela, com a receita que isso ensinou.
func _gain(key: String, items: Dictionary) -> void:
	var learned := GameState.take_wild(key, items)
	Sfx.play("item")
	var parts: PackedStringArray = []
	for item_id in items:
		parts.append("+%d %s" % [int(items[item_id]), Catalog.item_name(String(item_id)).to_lower()])
	var text := ", ".join(parts)
	for recipe in learned:
		text += ". Receita nova: %s!" % recipe.name
		Sfx.play("achado")
	if hud != null:
		hud.pop_icon(get_viewport().get_visible_rect().size * Vector2(0.5, 0.55), UiIcons.ingredient(String(items.keys()[0])))
		hud.flash(text)


# --- Arco ---------------------------------------------------------------------------------

func _update_bow(delta: float) -> void:
	var bow := held.model as WildBow if held.model is WildBow else null
	if _drawing:
		_draw_time += delta
		# Soltou fora da janela, ou a ferramenta mudou: a corda volta devagar.
		if bow == null or not Input.is_action_pressed("attack"):
			_drawing = false
	if bow != null:
		var goal := clampf(_draw_time / DRAW_TIME, 0.0, 1.0) if _drawing else 0.0
		bow.pull = goal if _drawing else lerpf(bow.pull, 0.0, 1.0 - exp(-30.0 * delta))
		bow.loaded = _cooldown <= 0.0
	_screen.pull = (bow.pull if _drawing else 0.0) if bow != null and enabled else -1.0


## Solta a flecha com a corda puxada em `pull` (0 a 1), para onde a câmera olha.
func shoot(pull: float) -> WildArrow:
	_drawing = false
	_shots += 1
	_cooldown = ARROW_COOLDOWN
	var ahead := camera.look_direction()
	var arrow := WildArrow.new(ahead * lerpf(ARROW_SPEED_MIN, ARROW_SPEED_MAX, pull), 2 if pull >= 1.0 else 1)
	arrow.animals = animals
	arrow.trees = trees
	arrow.position = to_local(camera.eye_position() + ahead * 0.4 + Vector3(0.0, -0.05, 0.0))
	arrow.struck.connect(_on_struck)
	add_child(arrow)
	camera.kick(0.12)
	Sfx.play("flecha", -3.0)
	return arrow


func _on_struck(animal: WildAnimal) -> void:
	Sfx.play("acertou")
	if hud != null and not animal.is_alive():
		hud.flash("%s! Vá até lá recolher." % ("Um veado" if animal.deer else "Um coelho"))


# --- Pesca --------------------------------------------------------------------------------

func _cast(spot: Vector3) -> void:
	if _cooldown > 0.0 or GameState.best_tool(ToolData.Kind.ROD) == null or WildsMap.fish_left() <= 0:
		return
	_equip(GameState.best_tool(ToolData.Kind.ROD))
	_cast_from = player.global_position
	_cast_spot = spot
	fishing.cast(WildsMap.fish_today(GameState.world_seed, GameState.day))
	held.swing()
	Sfx.play("golpe", -8.0, 1.3)


func _update_fishing(delta: float) -> void:
	if fishing.state in [Fishing.State.WAIT, Fishing.State.BITE] and player.global_position.distance_to(_cast_from) > 0.8:
		fishing.cancel()
	var before := fishing.state
	if fishing.is_active():
		fishing.step(delta, Input.is_action_pressed("interact") or Input.is_action_pressed("attack"))
	if before == Fishing.State.CAST and fishing.state == Fishing.State.WAIT:
		Sfx.play_at("agua", _cast_spot, -4.0, 1.3)
	var shown := fishing.is_active() and held.model != null
	_bobber.visible = shown
	_line.visible = shown
	if not shown:
		return
	var tip := held.model.to_global(WildModels.ROD_TIP)
	var spot := _cast_spot
	var time := Time.get_ticks_msec() / 1000.0
	match fishing.state:
		Fishing.State.CAST:
			var t := 1.0 - clampf(fishing.time_left / Fishing.CAST_TIME, 0.0, 1.0)
			spot = tip.lerp(_cast_spot, t) + Vector3(0.0, sin(t * PI) * 1.6, 0.0)
		Fishing.State.WAIT:
			spot.y += 0.03 + sin(time * 2.2) * 0.025
		Fishing.State.BITE:
			spot.y -= 0.14 + sin(time * 22.0) * 0.05
		Fishing.State.REEL:
			# O peixe vem para perto conforme a linha recolhe, em zigue-zague.
			var near := player.global_position + (_cast_spot - player.global_position).limit_length(2.0)
			spot = _cast_spot.lerp(Vector3(near.x, _cast_spot.y, near.z), fishing.progress * 0.8)
			var across := camera.ground_right()
			spot += across * sin(time * (7.0 if fishing.surging else 2.6)) * (0.7 if fishing.surging else 0.3) + Vector3(0.0, -0.1, 0.0)
	_bobber.global_position = spot
	_draw_line(tip, spot, 0.05 if fishing.state == Fishing.State.REEL else 0.55)


func _on_bite() -> void:
	Sfx.play("fisgou")
	Sfx.play_at("agua", _cast_spot)
	camera.kick(0.15)


func _on_caught(fish_id: String) -> void:
	Sfx.play_at("agua", _bobber.global_position)
	_cooldown = 0.6
	# O peixe salta da água para a mão.
	var fish := WildModels.fish(fish_id)
	add_child(fish)
	var from := _bobber.global_position
	var to := camera.eye_position() + camera.ground_forward() * 0.7 + Vector3(0.0, -0.45, 0.0)
	var tween := fish.create_tween()
	tween.tween_method(func(t: float) -> void:
		fish.global_position = from.lerp(to, t) + Vector3(0.0, sin(t * PI) * 1.1, 0.0)
		fish.rotation = Vector3(-t * 2.0, camera.rotation.y + PI * 0.5, sin(t * 26.0) * 0.4), 0.0, 1.0, 0.6)
	tween.tween_callback(fish.queue_free)
	_gain(WildsMap.next_fish_key(), {fish_id: 1})


func _on_lost(reason: String) -> void:
	_cooldown = 0.4
	if reason == "arrebentou":
		Sfx.play("bloqueio", -4.0, 1.4)
	if hud != null:
		hud.flash(LOST_TEXTS[reason])


func _build_line() -> void:
	_bobber = LowPoly.model("Bobber", "boia", func(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
		LowPoly.tube(matte, rng, [Vector3(0, -0.07, 0), Vector3(0, 0, 0)], [0.03, 0.065], Color("efe6d6"))
		LowPoly.tube(matte, rng, [Vector3(0, 0, 0), Vector3(0, 0.05, 0), Vector3(0, 0.07, 0), Vector3(0, 0.15, 0)], [0.065, 0.045, 0.012, 0.01], Color("d9382c")))
	_bobber.visible = false
	add_child(_bobber)
	_line = MeshInstance3D.new()
	_line.name = "Line"
	_line.mesh = ImmediateMesh.new()
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("d8d2c4")
	_line.material_override = material
	add_child(_line)


func _draw_line(from: Vector3, to: Vector3, sag: float) -> void:
	var mesh := _line.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for index in range(13):
		var t := float(index) / 12.0
		mesh.surface_add_vertex(to_local(from.lerp(to, t) - Vector3(0.0, sin(t * PI) * sag, 0.0)))
	mesh.surface_end()


# --- Ruínas --------------------------------------------------------------------------------

func _touch_ruin(piece: int) -> void:
	waiter_hands.reach(1)
	if piece == Ruins.CHEST_PIECE:
		_open_ruin_chest()
		return
	var result := ruins.touch(piece)
	if hud == null:
		return
	if ruins.puzzle.is_solved():
		hud.flash("Alguma coisa destrancou... O baú!")
	elif result == "errado":
		hud.flash("As runas se apagam. Leia a inscrição na laje.")


func _open_ruin_chest() -> void:
	if ruins.opened:
		return
	ruins.open_chest()
	var prize := RuinPuzzle.reward(GameState.world_seed, GameState.day)
	var parts: PackedStringArray = ["$%d" % int(prize["coins"])]
	for item_id in prize["items"]:
		parts.append("%d %s" % [int(prize["items"][item_id]), Catalog.item_name(item_id).to_lower()])
	var text := "No baú: " + ", ".join(parts) + "."
	var recipe := Catalog.recipe(String(prize["recipe"]))
	if recipe != null:
		text += " Receita nova: %s!" % recipe.name
	var piece := Catalog.armor(String(prize["armor"]))
	if piece != null:
		text += " Armadura: %s!" % piece.name
	GameState.take_ruin_prize(prize)
	Sfx.play("achado")
	if hud != null:
		hud.pop_icon(get_viewport().get_visible_rect().size * Vector2(0.5, 0.55), UiIcons.SCROLL if recipe != null else UiIcons.COIN)
		hud.flash(text)


# --- A ferramenta na mão ------------------------------------------------------------------------

## O machado perto de uma árvore, a vara de frente para o rio e, no resto, o
## arco (ou o machado, para quem ainda não tem arco).
func wanted_tool() -> ToolData:
	if not enabled:
		return null
	if fishing.is_active():
		return GameState.best_tool(ToolData.Kind.ROD)
	if _chop_left >= 0.0 or held.is_busy() and tool != null and tool.kind == ToolData.Kind.AXE:
		return tool
	if _drawing:
		return tool
	var axe := GameState.best_tool(ToolData.Kind.AXE)
	match String(_target.get("kind", "")):
		"tree":
			return axe
		"water":
			var rod := GameState.best_tool(ToolData.Kind.ROD)
			if rod != null:
				return rod
	var bow := GameState.best_tool(ToolData.Kind.BOW)
	return bow if bow != null else axe


func _update_tool(delta: float) -> void:
	var wanted := wanted_tool()
	if wanted == tool:
		_switch_left = SWITCH_TIME
		return
	_switch_left -= delta
	if _switch_left <= 0.0 or wanted == null or tool == null:
		_equip(wanted)


func _equip(item: ToolData) -> void:
	_switch_left = SWITCH_TIME
	if item == tool:
		return
	tool = item
	held.set_tool(item)
	if waiter_hands != null:
		waiter_hands.show_hand(0, item == null)


# --- O cenário -----------------------------------------------------------------------------------

## Mato, samambaias, flores, cogumelos e pedras pela floresta e em volta das
## ruínas, fora da trilha e da água, e algumas árvores soltas do outro lado.
func _build_cover() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 733
	var area := WildsMap.area(room_width, room_size)
	var center := WildsMap.ruins_center(room_width)
	# [modelo, tamanho mínimo e máximo, peso]
	var kinds := [
		["Grass_Common_Short", 0.26, 0.4, 30.0], ["Grass_Wispy_Tall", 0.24, 0.36, 20.0], ["Grass_Common_Tall", 0.24, 0.34, 14.0], ["Fern_1", 0.2, 0.36, 15.0],
		["Clover_1", 0.35, 0.55, 5.0], ["Mushroom_Common", 0.5, 0.9, 4.0], ["Bush_Common", 0.45, 0.85, 4.0], ["Flower_3_Group", 0.22, 0.3, 4.0], ["Pebble_Round_1", 0.9, 1.7, 5.0],
	]
	var total := 0.0
	for kind: Array in kinds:
		total += float(kind[3])
	var placed := {}
	var z := area.position.y
	while z < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var spot := Vector2(x + rng.randf_range(-0.6, 0.6), z + rng.randf_range(-0.6, 0.6))
			x += 1.05
			if WildsMap.trail_distance(room_width, spot) < 0.35 or WildsMap.river_distance(room_width, spot) < 0.9 or spot.distance_to(Vector2(center.x, center.z)) < WildsMap.RUINS_RADIUS - 1.5:
				continue
			var pick := rng.randf() * total
			for kind: Array in kinds:
				pick -= float(kind[3])
				if pick <= 0.0:
					if not placed.has(kind[0]):
						placed[kind[0]] = [] as Array[Transform3D]
					(placed[kind[0]] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(kind[1], kind[2])), Vector3(spot.x, 0.0, spot.y)))
					break
		z += 1.05
	var stone := VillageKit.rock_material(0.0, Color("b0a69a"))
	for piece: String in placed:
		VillageKit.scatter(self, piece, placed[piece], piece.begins_with("Bush"), 36.0, stone if piece.begins_with("Pebble") else null)
	var woods := {}
	for _index in range(60):
		var spot := Vector2(rng.randf_range(area.position.x + WildsMap.RIVER_X + 6.0, area.end.x), rng.randf_range(area.position.y, area.end.y))
		if WildsMap.river_distance(room_width, spot) < 2.0 or spot.distance_to(Vector2(center.x, center.z)) < WildsMap.RUINS_RADIUS + 3.5 or WildsMap.trail_distance(room_width, spot) < 2.0:
			continue
		var piece := ["TwistedTree_1", "Pine_2", "Pine_4", "CommonTree_3"][rng.randi_range(0, 3)] as String
		if not woods.has(piece):
			woods[piece] = [] as Array[Transform3D]
		(woods[piece] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.0)), Vector3(spot.x, 0.0, spot.y)))
		_trunk(Vector3(spot.x, 0.0, spot.y))
	for piece: String in woods:
		VillageKit.scatter(self, piece, woods[piece], true)


func _trunk(spot: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.collision_mask = 0
	body.position = spot + Vector3(0.0, 1.5, 0.0)
	add_child(body)
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.35
	cylinder.height = 3.0
	var shape := CollisionShape3D.new()
	shape.shape = cylinder
	body.add_child(shape)


## A placa no começo da trilha.
func _build_sign() -> void:
	var sign_post := Node3D.new()
	sign_post.name = "Signpost"
	sign_post.position = Vector3(WildsMap.west_edge(room_width) + 0.5, 0.0, WildsMap.BRIDGE_Z - 1.9)
	sign_post.rotation.y = -PI * 0.5 + 0.25
	add_child(sign_post)
	var wood := VillageKit.surface_material("wood", Color("9a7a5a"))
	var parts := [[Vector3(0.12, 2.0, 0.12), Vector3(0.0, 1.0, -0.08)]]
	var lines: Array[String] = ["Floresta", "Rio", "Ruínas"]
	for index in range(lines.size()):
		var height := 1.8 - float(index) * 0.36
		parts.append([Vector3(1.15, 0.3, 0.06), Vector3(0.0, height, 0.0)])
		var label := Label3D.new()
		label.text = lines[index]
		label.font = UiTheme.title_font()
		label.font_size = 64
		label.pixel_size = 0.0034
		label.outline_size = 8
		label.modulate = Color("f6e6c4")
		label.outline_modulate = Color("3b2516")
		label.position = Vector3(0.0, height, 0.036)
		sign_post.add_child(label)
	for part: Array in parts:
		var box := BoxMesh.new()
		box.size = part[0]
		var piece := MeshInstance3D.new()
		piece.mesh = box
		piece.position = part[1]
		piece.material_override = wood
		sign_post.add_child(piece)


## Lascas de madeira que voam da machadada.
func _chips(tree: WildTree) -> void:
	var away := (player.global_position - tree.global_position).normalized()
	for index in range(6):
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.05, 0.02, 0.1)
		var chip := MeshInstance3D.new()
		chip.mesh = mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("d9b27a") if index % 2 == 0 else Color("8a5a32")
		chip.material_override = material
		add_child(chip)
		var from := tree.global_position + away * 0.35 + Vector3(0.0, 0.95, 0.0)
		var out := away.rotated(Vector3.UP, randf_range(-1.1, 1.1)) * randf_range(0.5, 1.3)
		var lift := randf_range(0.3, 0.8)
		var tween := chip.create_tween()
		tween.tween_method(func(t: float) -> void:
			chip.global_position = from + out * t + Vector3(0.0, lift * 4.0 * t * (1.0 - t) - 0.9 * t * t, 0.0)
			chip.rotation = Vector3(t * 9.0, t * 7.0, 0.0), 0.0, 1.0, randf_range(0.45, 0.65))
		tween.tween_callback(chip.queue_free)
