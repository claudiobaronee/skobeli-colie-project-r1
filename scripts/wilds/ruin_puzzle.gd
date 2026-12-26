class_name RuinPuzzle
extends RefCounted
## O enigma das ruínas, um por dia, sem nada de cena (Ruins o desenha). São
## três, que se alternam:
##
## - ORDER: quatro pedras com símbolos, e uma charada que diz em que ordem
##   tocá-las. Errou, começa de novo.
## - STATUES: quatro guardiões que se giram, e a inscrição diz para que símbolo
##   cada um deve olhar.
## - LIGHTS: nove braseiros; mexer num deles troca os vizinhos também. É para
##   acender todos.
##
## Resolvido, o baú abre (reward).

enum Kind { ORDER, STATUES, LIGHTS }

## Os símbolos, na ordem de UiIcons.RUNES.
const SYMBOLS: Array[String] = ["o sol", "a lua", "a estrela", "a onda"]
## As charadas de cada símbolo, na mesma ordem.
const RIDDLES := [
	["quem acorda o galo", "quem faz as sombras"],
	["quem muda de rosto todo mês", "quem empresta a luz dos outros"],
	["quem guia o marinheiro perdido", "quem pisca e nunca dorme"],
	["quem beija a areia e foge", "quem corre sem ter pernas"],
]
const ORDER_WORDS: Array[String] = ["Primeiro,", "Depois,", "Então,", "Por fim,"]
const GUARDIANS: Array[String] = ["vermelho", "azul", "verde", "dourado"]
const SIDE := 3

var kind := Kind.ORDER
## ORDER: a ordem certa (índices de SYMBOLS). STATUES: para que símbolo cada
## guardião deve olhar.
var answer: Array[int] = []
## ORDER: os que já foram tocados. STATUES: para onde cada um olha. LIGHTS: 1
## aceso, 0 apagado.
var state: Array[int] = []
var clue := ""


## O enigma do dia: o tipo anda um por dia e o resto é sorteado.
static func make(world_seed: int, day: int) -> RuinPuzzle:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, day, "ruínas"])
	var puzzle := RuinPuzzle.new()
	puzzle.kind = posmod(day - 1, Kind.size()) as Kind
	match puzzle.kind:
		Kind.ORDER:
			puzzle._make_order(rng)
		Kind.STATUES:
			puzzle._make_statues(rng)
		Kind.LIGHTS:
			puzzle._make_lights(rng)
	return puzzle


func _make_order(rng: RandomNumberGenerator) -> void:
	answer = [0, 1, 2, 3]
	_shuffle(rng, answer)
	var lines: PackedStringArray = ["Toque as pedras na ordem:"]
	for step in range(answer.size()):
		var riddles: Array = RIDDLES[answer[step]]
		lines.append("%s %s." % [ORDER_WORDS[step], riddles[rng.randi_range(0, riddles.size() - 1)]])
	clue = "\n".join(lines)


func _make_statues(rng: RandomNumberGenerator) -> void:
	var lines: PackedStringArray = ["Gire os guardiões:"]
	while is_solved():
		answer.clear()
		state.clear()
		for index in range(GUARDIANS.size()):
			answer.append(rng.randi_range(0, SYMBOLS.size() - 1))
			state.append(rng.randi_range(0, SYMBOLS.size() - 1))
	for index in range(GUARDIANS.size()):
		lines.append("O %s olha para %s." % [GUARDIANS[index], SYMBOLS[answer[index]]])
	clue = "\n".join(lines)


func _make_lights(rng: RandomNumberGenerator) -> void:
	state.resize(SIDE * SIDE)
	state.fill(1)
	# Embaralha a partir de tudo aceso, então sempre tem solução.
	var cells: Array[int] = []
	for index in range(state.size()):
		cells.append(index)
	_shuffle(rng, cells)
	for index in range(rng.randi_range(3, 4)):
		_flip(cells[index])
	clue = "Acenda os nove braseiros.\nQuem mexe em um\nmexe nos vizinhos."


static func _shuffle(rng: RandomNumberGenerator, list: Array[int]) -> void:
	for index in range(list.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var kept := list[index]
		list[index] = list[other]
		list[other] = kept


## Quantas peças o enigma tem para mexer.
func size() -> int:
	return SIDE * SIDE if kind == Kind.LIGHTS else SYMBOLS.size()


## Mexe na peça `index`. Devolve "certo", "errado" (a ordem recomeça),
## "mexeu" ou "" (não muda nada).
func touch(index: int) -> String:
	if is_solved() or index < 0 or index >= size():
		return ""
	match kind:
		Kind.ORDER:
			if state.has(index):
				return ""
			if answer[state.size()] != index:
				state.clear()
				return "errado"
			state.append(index)
			return "certo"
		Kind.STATUES:
			state[index] = (state[index] + 1) % SYMBOLS.size()
			return "certo" if state[index] == answer[index] else "mexeu"
	_flip(index)
	return "mexeu"


## A peça está acesa (tocada, virada para o lado certo não conta: isso se
## descobre pela inscrição).
func is_lit(index: int) -> bool:
	match kind:
		Kind.ORDER:
			return state.has(index)
		Kind.STATUES:
			return is_solved()
	return state[index] == 1


func is_solved() -> bool:
	if kind == Kind.LIGHTS:
		return not state.has(0)
	return state == answer


func _flip(index: int) -> void:
	var column := index % SIDE
	var row := index / SIDE
	for step: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var x := column + step.x
		var y := row + step.y
		if x >= 0 and x < SIDE and y >= 0 and y < SIDE:
			state[y * SIDE + x] = 1 - state[y * SIDE + x]


## O que sai do baú hoje: "coins", "items" (id -> unidades), "recipe" (uma que
## ainda não se conhece, ou "") e "armor" (uma peça que falta, em alguns dias).
static func reward(world_seed: int, day: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, day, "baú das ruínas"])
	var prize := {"coins": rng.randi_range(12, 25), "items": {}, "recipe": "", "armor": ""}
	for recipe in Catalog.recipes():
		if recipe.from_ruins and not GameState.known_recipes.has(recipe.id):
			prize["recipe"] = recipe.id
			break
	var extras: Array[String] = ["especiarias", "ervas_do_mato", "cobre", "carvao", "mel"]
	for _roll in range(2):
		var id := extras[rng.randi_range(0, extras.size() - 1)]
		prize["items"][id] = int(prize["items"].get(id, 0)) + rng.randi_range(2, 3)
	if prize["recipe"] == "":
		var missing := GameState.missing_armor()
		if not missing.is_empty() and rng.randf() < 0.35:
			prize["armor"] = missing[rng.randi_range(0, missing.size() - 1)].id
		else:
			prize["coins"] += 15
	return prize
