class_name Ruins
extends Node3D
## As ruínas do outro lado do rio: um círculo de pedra com colunas e muros
## quebrados, a laje com a inscrição, as peças do enigma do dia (RuinPuzzle) e o
## baú no fundo, que abre quando ele é resolvido. O que sai do baú quem guarda
## é Wilds.

const REACH := 2.2
const GEMS: Array[Color] = [Color("d9382c"), Color("3a6ae0"), Color("4aa84a"), Color("f0b429")]
const RUNE_DIM := Color(0.55, 0.6, 0.72)
const RUNE_LIT := Color(1.7, 1.35, 0.7)
const CHEST := Vector3(6.2, 0.0, 0.0)

var puzzle: RuinPuzzle
## O baú já foi aberto hoje.
var opened := false

## As peças que se tocam: "node", "sprite" (a runa) ou "flame" e "light".
var _pieces: Array[Dictionary] = []
## Onde ficam os símbolos para que os guardiões olham.
var _signs: Array[Vector3] = []
var _lid: Node3D
var _chest_light: OmniLight3D
var _clue: Label3D


func _init(p_puzzle: RuinPuzzle, p_opened: bool) -> void:
	name = "Ruins"
	puzzle = p_puzzle
	opened = p_opened


func _ready() -> void:
	_build_walls()
	_build_tablet()
	_build_chest()
	match puzzle.kind:
		RuinPuzzle.Kind.ORDER:
			for index in range(4):
				var angle := lerpf(-1.15, 1.15, float(index) / 3.0)
				_pieces.append(_rune_stone(Vector3(cos(angle), 0.0, sin(angle)) * 3.6, index))
		RuinPuzzle.Kind.STATUES:
			for index in range(4):
				var angle := PI * 0.5 * float(index)
				var spot := Vector3(cos(angle), 0.0, sin(angle)) * 6.0
				_signs.append(spot)
				if index == 0:
					# O lado do baú: o símbolo fica um pouco para a frente.
					_signs[0] = Vector3(4.4, 0.0, 0.0)
				_rune_stone(_signs[index], index)
			for index in range(4):
				var angle := PI * 0.5 * float(index) + PI * 0.25
				_pieces.append(_guardian(Vector3(cos(angle), 0.0, sin(angle)) * 2.4, index))
		RuinPuzzle.Kind.LIGHTS:
			for index in range(9):
				_pieces.append(_brazier(Vector3(float(index / 3 - 1) * 1.9, 0.0, float(index % 3 - 1) * 1.9)))
	if opened:
		_lid.rotation.x = deg_to_rad(-75.0)
	_show(true)


## A peça ao alcance de `from`: seu número, -1 nenhuma, ou CHEST_PIECE o baú.
const CHEST_PIECE := 100

func nearest(from: Vector3) -> int:
	var best := -1
	var best_distance := REACH
	if puzzle.is_solved() and not opened:
		var distance := _flat_distance(from, to_global(CHEST))
		if distance < best_distance:
			best = CHEST_PIECE
			best_distance = distance
	if opened or puzzle.is_solved():
		return best
	for index in range(_pieces.size()):
		var distance := _flat_distance(from, (_pieces[index]["node"] as Node3D).global_position)
		if distance < best_distance:
			best = index
			best_distance = distance
	return best


## Mexe na peça e mostra o resultado; devolve o mesmo que RuinPuzzle.touch.
func touch(index: int) -> String:
	var result := puzzle.touch(index)
	if result.is_empty():
		return result
	_show()
	if puzzle.is_solved():
		Sfx.play("achado")
	elif result == "errado":
		Sfx.play("bloqueio", -3.0, 0.7)
	else:
		Sfx.play("runa", -2.0, 1.0 + 0.12 * float(puzzle.state.size() if puzzle.kind == RuinPuzzle.Kind.ORDER else 0))
	return result


func open_chest() -> void:
	opened = true
	Sfx.play("bau")
	var tween := create_tween()
	tween.tween_property(_lid, "rotation:x", deg_to_rad(-75.0), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_show()


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


## Põe as peças como o enigma está: runas e braseiros acesos, guardiões virados.
func _show(at_once := false) -> void:
	var done := opened or puzzle.is_solved()
	for index in range(_pieces.size()):
		var piece := _pieces[index]
		var lit := done or puzzle.is_lit(index)
		if piece.has("sprite"):
			(piece["sprite"] as Sprite3D).modulate = RUNE_LIT if lit else RUNE_DIM
		if piece.has("flames"):
			for flame: Node3D in piece["flames"]:
				flame.visible = lit
			(piece["light"] as OmniLight3D).visible = lit
		if piece.has("guardian"):
			var node: Node3D = piece["node"]
			var to: Vector3 = _signs[puzzle.answer[index] if opened else puzzle.state[index]] - node.position
			var yaw := atan2(to.x, to.z)
			if at_once:
				node.rotation.y = yaw
			else:
				create_tween().tween_property(node, "rotation:y", node.rotation.y + wrapf(yaw - node.rotation.y, -PI, PI), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_chest_light.visible = done and not opened
	_clue.text = "As ruínas descansam.\nO enigma muda\namanhã." if opened else puzzle.clue


# --- As peças do cenário -------------------------------------------------------

func _build_walls() -> void:
	# [modelo, ângulo, raio, giro a mais, altura]. O lado do rio (oeste) fica aberto.
	for spec: Array in [
		["wall_broken", 0.75, 8.2, 0.0, 0.6], ["wall_cracked", 0.38, 8.4, 0.05, 0.75], ["wall_arched", 0.0, 8.5, 0.0, 0.85], ["wall_cracked", -0.38, 8.4, 0.0, 0.7], ["wall_broken", -0.75, 8.2, -0.06, 0.55],
		["wall_broken", 1.75, 8.0, 0.1, 0.5], ["wall_broken", -1.7, 8.0, -0.1, 0.5],
	]:
		var angle: float = spec[1]
		var model := DungeonTavern._load(spec[0])
		model.position = Vector3(cos(angle), 0.0, sin(angle)) * float(spec[2])
		model.rotation.y = -angle - PI * 0.5 + float(spec[3])
		model.scale = Vector3(0.7, float(spec[4]), 0.7)
		add_child(model)
		DungeonTavern.rock_collider(self, model)
	for spec: Array in [[1.2, 7.4, 0.95], [-1.2, 7.4, 0.5], [2.25, 7.4, 0.75], [-2.25, 7.4, 1.0], [2.75, 7.2, 0.35], [-2.6, 9.2, 0.6]]:
		var angle: float = spec[0]
		var pillar := DungeonTavern._load("pillar")
		pillar.position = Vector3(cos(angle), 0.0, sin(angle)) * float(spec[1])
		pillar.rotation.y = angle
		pillar.scale = Vector3(0.5, float(spec[2]), 0.5)
		add_child(pillar)
		DungeonTavern.rock_collider(self, pillar)
	for spec: Array in [["rubble_half", Vector3(5.2, 0.0, 5.4), 0.6], ["rubble_large", Vector3(4.6, 0.0, -6.2), -0.4]]:
		var rubble := DungeonTavern._load(spec[0])
		rubble.position = spec[1]
		rubble.rotation.y = spec[2]
		rubble.scale = Vector3.ONE * 0.45
		add_child(rubble)
	# Mato que tomou conta.
	var rng := RandomNumberGenerator.new()
	rng.seed = 58
	var ferns: Array[Transform3D] = []
	var bushes: Array[Transform3D] = []
	for index in range(26):
		var angle := rng.randf_range(-2.6, 2.6)
		var spot := Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(7.4, 9.6)
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		if index % 3 == 0:
			bushes.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.5, 0.9)), spot * 1.1))
		else:
			ferns.append(Transform3D(turn.scaled(Vector3.ONE * rng.randf_range(0.22, 0.34)), spot))
	VillageKit.scatter(self, "Fern_1", ferns, false)
	VillageKit.scatter(self, "Bush_Common", bushes, true)


## A laje com a inscrição, à esquerda de quem chega pela ponte.
func _build_tablet() -> void:
	var slab := LowPoly.model("Tablet", "laje_das_ruinas", _build_slab)
	slab.position = Vector3(-6.0, 0.0, -2.7)
	slab.rotation.y = -PI * 0.5 + 0.35
	add_child(slab)
	_collider(slab.position, slab.rotation.y, Vector3(2.7, 2.2, 0.5))
	_clue = Label3D.new()
	_clue.name = "Clue"
	_clue.font = UiTheme.title_font()
	_clue.font_size = 60
	_clue.pixel_size = 0.0024
	_clue.outline_size = 10
	_clue.modulate = Color(1.0, 0.9, 0.66)
	_clue.outline_modulate = Color(0.1, 0.07, 0.05, 0.9)
	_clue.width = 980.0
	_clue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clue.position = Vector3(0.0, 1.22, 0.2)
	slab.add_child(_clue)
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 1.9, 1.2)
	light.light_color = Village.LAMP_COLOR
	light.light_energy = 0.9
	light.omni_range = 3.5
	slab.add_child(light)


static func _build_slab(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var sections: Array[Dictionary] = []
	for stop: Array in [[-0.1, 1.45, 0.24], [0.2, 1.4, 0.2], [1.9, 1.32, 0.17], [2.15, 1.1, 0.15], [2.26, 0.7, 0.1]]:
		var wide: float = stop[1]
		var deep: float = stop[2]
		sections.append(LowPoly.section(Vector3(0.0, stop[0], 0.0), Vector3.RIGHT, Vector3.BACK, PackedVector2Array([Vector2(wide, deep), Vector2(-wide, deep), Vector2(-wide, -deep), Vector2(wide, -deep)])))
	LowPoly.loft(matte, rng, sections, [Color("6e6a66")], 0.08, Color("5a6a44"))


func _build_chest() -> void:
	var chest := DungeonTavern._load("chest")
	chest.name = "RuinChest"
	chest.position = CHEST
	chest.rotation.y = -PI * 0.5
	chest.scale = Vector3.ONE * 0.6
	add_child(chest)
	_collider(CHEST, 0.0, Vector3(0.8, 1.0, 1.1))
	for node in chest.find_children("*", "Node3D", true, false):
		if String(node.name) == "chest_lid":
			_lid = node
	_chest_light = OmniLight3D.new()
	_chest_light.position = CHEST + Vector3(-0.6, 1.5, 0.0)
	_chest_light.light_color = Color("ffd27a")
	_chest_light.light_energy = 2.2
	_chest_light.omni_range = 5.0
	add_child(_chest_light)


## Uma pedra em pé com um símbolo virado para o meio do círculo.
func _rune_stone(spot: Vector3, symbol: int) -> Dictionary:
	var stone := LowPoly.model("RuneStone", "pedra_da_runa%d" % symbol, _build_rune_stone)
	stone.position = spot
	stone.rotation.y = atan2(-spot.x, -spot.z)
	add_child(stone)
	_collider(spot, stone.rotation.y, Vector3(0.9, 1.6, 0.5))
	var sprite := Sprite3D.new()
	sprite.texture = UiIcons.RUNES[symbol]
	sprite.pixel_size = 0.0048
	sprite.position = Vector3(0.0, 1.05, 0.235)
	sprite.modulate = RUNE_DIM.lightened(0.3)
	stone.add_child(sprite)
	return {"node": stone, "sprite": sprite}


static func _build_rune_stone(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var sections: Array[Dictionary] = []
	for stop: Array in [[-0.1, 0.5, 0.26], [0.3, 0.46, 0.22], [1.3, 0.42, 0.2], [1.6, 0.32, 0.17], [1.72, 0.14, 0.1]]:
		var ring := PackedVector2Array()
		for corner: Vector2 in [Vector2(1, 0.8), Vector2(0.8, 1), Vector2(-0.8, 1), Vector2(-1, 0.8), Vector2(-1, -0.8), Vector2(-0.7, -1), Vector2(0.7, -1), Vector2(1, -0.8)]:
			ring.append(Vector2(corner.x * float(stop[1]) * rng.randf_range(0.95, 1.05), corner.y * float(stop[2])))
		sections.append(LowPoly.section(Vector3(0.0, stop[0], 0.0), Vector3.RIGHT, Vector3.BACK, ring))
	LowPoly.loft(matte, rng, sections, [Color("77726c")], 0.1, Color("5a6a44"))


## Um guardião de pedra, com a faixa e a joia da cor dele, olhando para +z.
func _guardian(spot: Vector3, index: int) -> Dictionary:
	var guardian := LowPoly.model("Guardian", "guardiao%d" % index, _build_guardian.bind(GEMS[index]))
	guardian.position = spot
	add_child(guardian)
	_collider(spot, 0.0, Vector3(0.8, 1.7, 0.8))
	return {"node": guardian, "guardian": true}


static func _build_guardian(metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator, gem: Color) -> void:
	var stone := Color("8a857d")
	LowPoly.tube(matte, rng, [Vector3(0, -0.05, 0), Vector3(0, 0.25, 0)], [0.46, 0.42], stone.darkened(0.25), 0.1)
	LowPoly.tube(matte, rng, [Vector3(0, 0.24, 0), Vector3(0, 0.7, 0), Vector3(0, 1.15, 0), Vector3(0, 1.32, 0)], [0.36, 0.28, 0.31, 0.14], stone, 0.1)
	LowPoly.tube(metal, rng, [Vector3(0, 0.74, 0), Vector3(0, 0.84, 0)], [0.3, 0.305], gem, 0.06)
	LowPoly.tube(matte, rng, [Vector3(0, 1.28, 0), Vector3(0, 1.42, 0.02), Vector3(0, 1.6, 0), Vector3(0, 1.72, -0.04)], [0.13, 0.2, 0.18, 0.05], stone, 0.1)
	# O rosto: o nariz comprido e os olhos dizem para onde ele olha.
	LowPoly.tube(matte, rng, [Vector3(0, 1.54, 0.16), Vector3(0, 1.42, 0.3), Vector3(0, 1.38, 0.2)], [0.03, 0.045, 0.02], stone.lightened(0.15), 0.06)
	for side: float in [-1.0, 1.0]:
		LowPoly.knob(metal, rng, Vector3(side * 0.08, 1.52, 0.175), 0.032, gem)
		LowPoly.tube(matte, rng, [Vector3(side * 0.3, 1.12, 0.02), Vector3(side * 0.33, 0.9, 0.14), Vector3(side * 0.06, 0.95, 0.36)], [0.1, 0.085, 0.07], stone, 0.1)
	LowPoly.knob(metal, rng, Vector3(0, 0.97, 0.4), 0.11, gem)


func _brazier(spot: Vector3) -> Dictionary:
	var brazier := KingDressing.brazier(self, spot)
	_collider(spot, 0.0, Vector3(0.6, 1.0, 0.6))
	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 1.5, 0.0)
	light.light_color = Color("ff9a45")
	light.light_energy = 0.8
	light.omni_range = 3.2
	brazier.add_child(light)
	# As duas chamas são as últimas peças do braseiro, antes da luz.
	return {"node": brazier, "flames": brazier.get_children().slice(-3, -1), "light": light}


func _collider(spot: Vector3, yaw: float, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.collision_mask = 0
	body.position = spot + Vector3(0.0, size.y * 0.5, 0.0)
	body.rotation.y = yaw
	add_child(body)
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
