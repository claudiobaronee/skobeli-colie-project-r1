class_name Wilds
extends Node3D
## O lado de fora, a leste do vilarejo: a floresta (lenha, plantas e caça), o
## rio (pesca), que o garçom visita antes de abrir o salão. O mapa e as regras
## estão em WildsMap; aqui ficam as coisas de cada dia e o que E e o clique fazem
## com a ferramenta que o jogador pôs na mão (ToolBelt): cortar pede o machado e
## pescar, a vara. A cena principal (restaurant_demo) chama update a cada
## quadro, action e hints para a tela e interact no E.

## A que distância se corta, colhe e recolhe.
const REACH := 2.3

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
var fishing := Fishing.new()
var belt: ToolBelt
var held: HeldItem
## A ferramenta na mão agora (null: mão livre).
var tool: ToolData:
	get:
		return belt.tool if belt != null else null
## Dá para usar as coisas agora (antes do turno, sem painel aberto).
var enabled := false

var _day_content: Node3D
var _target: Dictionary = {}
var _cooldown := 0.0
var _cast_from := Vector3.ZERO
var _cast_spot := Vector3.ZERO
var _bobber: Node3D
var _line: MeshInstance3D


func _init(p_room_width: float, p_room_size: float) -> void:
	name = "Wilds"
	room_width = p_room_width
	room_size = p_room_size


## Liga ao garçom, pelo que ele leva na mão.
func attach(p_belt: ToolBelt) -> void:
	belt = p_belt
	player = belt.player
	camera = belt.camera
	hud = belt.hud
	waiter_hands = belt.hands
	held = belt.held
	belt.aim.fishing = fishing
	belt.take_click = _take_click
	belt.locked = fishing.is_active
	belt.landed.connect(_on_landed)
	belt.ranged.struck.connect(_on_struck)


func _ready() -> void:
	_build_cover()
	_build_sign()
	_build_line()
	fishing.bit.connect(_on_bite)
	fishing.caught.connect(_on_caught)
	fishing.lost.connect(_on_lost)
	refresh()


func _exit_tree() -> void:
	fishing.cancel()
	if is_instance_valid(belt):
		belt.landed.disconnect(_on_landed)
		belt.ranged.struck.disconnect(_on_struck)


## Põe as coisas de hoje: as árvores e plantas que já voltaram e os bichos que
## não foram caçados.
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
		_target = {}
	else:
		_target = find_target()
		if _aims_at("tree") and _holds(ToolData.Kind.AXE) and Input.is_action_pressed("interact"):
			# Segurando o E, uma machadada sai atrás da outra.
			belt.swing()
	_update_fishing(delta)


func _holds(kind: ToolData.Kind) -> bool:
	return tool != null and tool.kind == kind


## Com o arco ou um cajado na mão.
func _aiming() -> bool:
	return tool != null and tool.is_ranged()


func _aims_at(kind: String) -> bool:
	return String(_target.get("kind", "")) == kind


# --- O que está perto ---------------------------------------------------------------

## O que E faz agora: "kind" (animal, plant, tree ou water) e o alvo.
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
	if belt != null and _aims_at("tree") and (not belt.is_ready() or _aiming()):
		# No meio da machadada o balão sairia na frente do corte; com o arco ou
		# o cajado, na frente da mira.
		return {}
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
			return {"kind": "wilds", "icon": tool.icon} if _holds(ToolData.Kind.AXE) else {"kind": "blocked", "icon": Catalog.tool("machado_de_pedra").icon}
		"water":
			return {"kind": "wilds" if _holds(ToolData.Kind.ROD) and WildsMap.fish_left() > 0 else "blocked", "icon": UiIcons.ROD}
	return {}


## O que falta para usar uma ferramenta deste tipo: fabricar, pôr na barra ou
## pegar na mão. `first` é a mais simples.
func _missing(kind: ToolData.Kind, first: String) -> Array:
	var best := GameState.best_tool(kind)
	if best == null:
		var simple := Catalog.tool(first)
		return ["!", "fabrique %s na bancada (%s)" % [simple.name.to_lower(), simple.recipe_text()]]
	var slot := GameState.hotbar.find(best.id)
	if slot >= 0:
		return [str(slot + 1), "pegar %s" % best.name.to_lower()]
	return [GameSettings.key_text("inventario"), "%s está na mochila: ponha na barra" % best.name.to_lower()]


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
			if WildsMap.fish_left() <= 0:
				return [["!", "os peixes já se espantaram por hoje"]]
			if not _holds(ToolData.Kind.ROD):
				return [_missing(ToolData.Kind.ROD, "vara_de_pesca")]
			return [[key, "pescar. Hoje tem " + fish_text()]]
		"tree" when not _aiming():
			return [[key, "cortar lenha (segure)"] if _holds(ToolData.Kind.AXE) else _missing(ToolData.Kind.AXE, "machado_de_pedra")]
		"plant", "animal":
			return [[key, "recolher"]]
	if belt.ranged.shots < 3 and _holds(ToolData.Kind.BOW) and GameState.arrow() != null:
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
			if _holds(ToolData.Kind.AXE):
				belt.swing()
		"water":
			_cast(_target["thing"])


## O clique que é da pesca: lança, fisga e puxa.
func _take_click() -> bool:
	if not enabled:
		return false
	if fishing.is_active():
		fishing.press()
		return true
	if _holds(ToolData.Kind.ROD) and _aims_at("water"):
		_cast(_target["thing"])
		return true
	return false


## O golpe chegou: o machado na árvore à frente, ou qualquer arma num bicho.
func _on_landed(used: ToolData) -> void:
	if not enabled or used == null:
		return
	_target = find_target()
	if used.kind == ToolData.Kind.AXE and _aims_at("tree"):
		chop(_target["thing"])
		return
	for animal in animals:
		var to := animal.global_position - player.global_position
		to.y = 0.0
		if animal.is_alive() and to.length() < REACH and to.normalized().dot(camera.ground_forward()) > 0.4:
			animal.hit(used.damage, player.global_position)
			held.impact("enemy")
			camera.kick(0.2)
			_on_struck(animal)
			return


## A machadada chegou na árvore. Se ela cai, a lenha vai para o baú de casa.
func chop(tree: WildTree) -> void:
	if not is_instance_valid(tree) or not tree.standing:
		return
	held.impact("rock")
	camera.kick(0.34)
	Sfx.play_any("machado", 2)
	var toward := player.global_position - tree.global_position
	toward.y = 0.0
	toward = toward.normalized()
	SpellFx.splinters(self, tree.global_position + toward * tree.bark(toward) + Vector3(0.0, WildTree.CUT_HEIGHT, 0.0), toward, 16)
	if not tree.chop(tool.chop_power, player.global_position, player):
		return
	Sfx.play("arvore_racha", -2.0)
	# A lenha já é dele; o aviso espera as toras chegarem.
	var wood := {"madeira": _wood_from(tree.key)}
	var learned := GameState.take_wild(tree.key, wood)
	tree.gathered.connect(_announce.bind(wood, learned))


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

	animal.queue_free()


## Guarda o que se tirou e conta na tela, com a receita que isso ensinou.
func _gain(key: String, items: Dictionary) -> void:
	_announce(items, GameState.take_wild(key, items))


func _announce(items: Dictionary, learned: Array[RecipeData]) -> void:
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


func _on_struck(target: Node3D) -> void:
	Sfx.play("acertou")
	var animal := target as WildAnimal
	if hud != null and animal != null and not animal.is_alive():
		hud.flash("%s! Vá até lá recolher." % ("Um veado" if animal.deer else "Um coelho"))


# --- Pesca --------------------------------------------------------------------------------

func _cast(spot: Vector3) -> void:
	if _cooldown > 0.0 or not _holds(ToolData.Kind.ROD) or WildsMap.fish_left() <= 0:
		return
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


# --- O cenário -----------------------------------------------------------------------------------

## Mato, samambaias, flores, cogumelos e pedras pela floresta, fora da trilha e
## da água, e algumas árvores soltas do outro lado do rio.
func _build_cover() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 733
	var area := WildsMap.area(room_width, room_size)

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
			if WildsMap.trail_distance(room_width, spot) < 0.35 or WildsMap.river_distance(room_width, spot) < 0.9:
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
	for _index in range(80):
		var spot := Vector2(rng.randf_range(area.position.x + WildsMap.RIVER_X + 6.0, area.end.x), rng.randf_range(area.position.y, area.end.y))
		if WildsMap.river_distance(room_width, spot) < 2.0 or WildsMap.trail_distance(room_width, spot) < 2.0:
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
	var lines: Array[String] = ["Floresta", "Rio"]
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
