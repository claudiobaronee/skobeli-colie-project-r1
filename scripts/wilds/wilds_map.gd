class_name WildsMap
extends RefCounted
## O mapa e as regras do lado de fora, a leste do vilarejo, sem nada de cena: a
## floresta, o rio com a ponte e o trapiche, e as ruínas do outro lado. Diz
## onde fica cada árvore, planta e toca (sempre as mesmas num jogo, pela
## semente do mundo), em quantos dias cada coisa volta, os peixes do dia e onde
## se pode pisar. A cena é montada por Wilds; o que já foi tirado fica em
## GameState.wilds_taken.
##
## As medidas em x contam a partir da borda leste do vilarejo (Village.bounds),
## que anda junto quando o salão é ampliado.

## Até onde o mapa vai a leste do vilarejo.
const WIDTH := 68.0
## A floresta vai da borda do vilarejo até perto do rio.
const FOREST_WIDTH := 32.0
const RIVER_X := 38.0
## Metade da largura da água.
const RIVER_HALF := 3.6
## Quanto além da água o garçom já não pisa (a beira do barranco).
const BANK := 0.6
const BRIDGE_Z := 8.0
const BRIDGE_HALF := 1.3
const DOCK_Z := -7.0
const DOCK_HALF := 0.95
const DOCK_LENGTH := 3.6
const RUINS_X := 56.0
const RUINS_RADIUS := 8.5

## Quanto uma árvore aguenta: cada machadada tira ToolData.chop_power.
const TREE_LIFE := 6
const TREE_COUNT := 26
const PLANT_COUNTS := {"amora": 7, "ervas_do_mato": 7, "mel": 2}
const DEER_COUNT := 2
const RABBIT_COUNT := 3
## Quantos peixes o rio dá por dia.
const FISH_PER_DAY := 8

## Em quantos dias cada coisa volta.
const TREE_REST := 4
const PLANT_REST := 2
const DAILY := 1

## Os peixes: weight é quanto ele aparece, fight é a força com que puxa a
## linha (0 a 1) e always se ele está no rio todo dia. Dos outros, dois por
## dia; o dourado, só em alguns dias.
const FISH := {
	"lambari": {"weight": 4.0, "fight": 0.15, "always": true},
	"truta": {"weight": 3.0, "fight": 0.4},
	"bagre": {"weight": 3.0, "fight": 0.5},
	"tucunare": {"weight": 3.0, "fight": 0.65},
	"dourado": {"weight": 1.2, "fight": 0.9, "chance": 0.3},
}


# --- O mapa ---------------------------------------------------------------------

static func west_edge(room_width: float) -> float:
	return room_width + Village.EAST_MARGIN


## A área da floresta, do rio e das ruínas (x, z).
static func area(room_width: float, room_size: float) -> Rect2:
	var village := Village.bounds(room_width, room_size)
	return Rect2(Vector2(village.end.x, village.position.y), Vector2(WIDTH, village.size.y))


## Tudo por onde se anda lá fora: o vilarejo e o lado de fora.
static func whole(room_width: float, room_size: float) -> Rect2:
	return Village.bounds(room_width, room_size).merge(area(room_width, room_size))


## O meio do rio na altura `z`: ele faz curvas suaves.
static func river_x(room_width: float, z: float) -> float:
	return west_edge(room_width) + RIVER_X + sin(z * 0.11) * 1.9 + sin(z * 0.043 + 1.0) * 1.3


## A trilha da estrada do vilarejo até a ponte e as ruínas, com um ramo para o
## trapiche: trechos [de, até, largura].
static func trail(room_width: float) -> Array:
	var west := west_edge(room_width)
	var points: Array[Vector2] = [Vector2(room_width + 7.0, BRIDGE_Z), Vector2(west + 3.0, BRIDGE_Z), Vector2(west + 11.0, BRIDGE_Z + 1.4),
		Vector2(west + 20.0, BRIDGE_Z - 1.4), Vector2(west + 28.0, BRIDGE_Z), Vector2(west + RUINS_X, BRIDGE_Z)]
	var segments := []
	for index in range(points.size() - 1):
		segments.append([points[index], points[index + 1], 1.8])
	var fork := Vector2(west + 25.0, -3.0)
	segments.append([points[3], fork, 1.2])
	segments.append([fork, Vector2(river_x(room_width, DOCK_Z) - RIVER_HALF - BANK, DOCK_Z), 1.2])
	return segments


## A que distância o ponto está da trilha.
static func trail_distance(room_width: float, point: Vector2) -> float:
	var best := INF
	for segment: Array in trail(room_width):
		best = minf(best, Geometry2D.get_closest_point_to_segment(point, segment[0], segment[1]).distance_to(point) - float(segment[2]) * 0.5)
	return best


## A distância do ponto (x, z) à água; negativa dentro dela.
static func river_distance(room_width: float, point: Vector2) -> float:
	return absf(point.x - river_x(room_width, point.y)) - RIVER_HALF


static func ruins_center(room_width: float) -> Vector3:
	return Vector3(west_edge(room_width) + RUINS_X, 0.0, BRIDGE_Z)


## A ponta do trapiche, em cima da água.
static func dock_end(room_width: float) -> Vector3:
	return Vector3(river_x(room_width, DOCK_Z) - RIVER_HALF - BANK + DOCK_LENGTH, 0.0, DOCK_Z)


## Se dá para pisar ali: fora da água, na ponte ou no trapiche.
static func is_dry(room_width: float, point: Vector2) -> bool:
	if river_distance(room_width, point) >= BANK or absf(point.y - BRIDGE_Z) <= BRIDGE_HALF:
		return true
	return absf(point.y - DOCK_Z) <= DOCK_HALF and point.x < dock_end(room_width).x


## Onde ele fica ao tentar ir de `from` a `to`: na beira da água, desliza
## por ela em vez de entrar.
static func keep_dry(room_width: float, from: Vector3, to: Vector3) -> Vector3:
	if is_dry(room_width, Vector2(to.x, to.z)):
		return to
	var side := -1.0 if from.x < river_x(room_width, from.z) else 1.0
	var slide := Vector3(river_x(room_width, to.z) + side * (RIVER_HALF + BANK), to.y, to.z)
	var options: Array[Vector3] = [Vector3(to.x, to.y, from.z), Vector3(from.x, to.y, to.z)]
	# Na ponte e no trapiche o lado é reto; no barranco, acompanha a curva.
	if absf(slide.x - from.x) < 0.5:
		options.append(slide)
	for option in options:
		if is_dry(room_width, Vector2(option.x, option.z)):
			return option
	return Vector3(from.x, to.y, from.z)


# --- O que nasce onde -------------------------------------------------------------

## As árvores que se cortam: "key", "spot" (Vector3), "pine", "size" e "yaw".
static func trees(world_seed: int, room_width: float) -> Array[Dictionary]:
	var rng := _rng(world_seed, "árvores")
	var list: Array[Dictionary] = []
	for spot in _scatter(rng, room_width, TREE_COUNT, 3.6, []):
		list.append({
			"key": "arvore_%d" % list.size(), "spot": spot, "pine": rng.randf() < 0.5,
			"shape": rng.randi_range(1, 5), "size": rng.randf_range(0.75, 1.0), "yaw": rng.randf() * TAU,
		})
	return list


## As plantas que se colhem (e as colmeias): "key", "id" do ingrediente, "spot"
## e "amount".
static func plants(world_seed: int, room_width: float) -> Array[Dictionary]:
	var rng := _rng(world_seed, "plantas")
	var taken: Array[Vector3] = []
	for tree in trees(world_seed, room_width):
		taken.append(tree["spot"])
	var list: Array[Dictionary] = []
	for id: String in PLANT_COUNTS:
		for spot in _scatter(rng, room_width, PLANT_COUNTS[id], 2.0, taken):
			taken.append(spot)
			list.append({"key": "planta_%d" % list.size(), "id": id, "spot": spot, "amount": 1 if id == "mel" else 2})
	return list


## Os bichos de hoje: "key", "deer" (ou coelho) e "spot".
static func animals(world_seed: int, day: int, room_width: float) -> Array[Dictionary]:
	var rng := _rng(world_seed, "bichos", day)
	var list: Array[Dictionary] = []
	for spot in _scatter(rng, room_width, DEER_COUNT + RABBIT_COUNT, 6.0, [], 10.0):
		list.append({"key": "bicho_%d" % list.size(), "deer": list.size() < DEER_COUNT, "spot": spot})
	return list


## Lugares na floresta longe uns dos outros, da trilha e da água.
static func _scatter(rng: RandomNumberGenerator, room_width: float, count: int, gap: float, avoid: Array[Vector3], from_x := 2.5) -> Array[Vector3]:
	var west := west_edge(room_width)
	var spots: Array[Vector3] = []
	var guard := 0
	while spots.size() < count and guard < 3000:
		guard += 1
		var spot := Vector3(west + rng.randf_range(from_x, FOREST_WIDTH), 0.0, rng.randf_range(-18.0, 34.0))
		var flat := Vector2(spot.x, spot.z)
		if trail_distance(room_width, flat) < 0.9 or river_distance(room_width, flat) < 2.0:
			continue
		var free := true
		for other in spots + avoid:
			if other.distance_to(spot) < gap:
				free = false
				break
		if free:
			spots.append(spot)
	return spots


static func _rng(world_seed: int, what: String, day := 0) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, day, what])
	return rng


# --- Os peixes --------------------------------------------------------------------

## Os peixes que estão no rio neste dia.
static func fish_today(world_seed: int, day: int) -> Array[String]:
	var rng := _rng(world_seed, "peixes", day)
	var list: Array[String] = []
	var others: Array[String] = []
	for id: String in FISH:
		if FISH[id].get("always", false):
			list.append(id)
		elif not FISH[id].has("chance"):
			others.append(id)
	others.remove_at(rng.randi_range(0, others.size() - 1))
	list.append_array(others)
	for id: String in FISH:
		if FISH[id].has("chance") and rng.randf() < float(FISH[id]["chance"]):
			list.append(id)
	return list


## Que peixe morde agora.
static func roll_fish(rng: RandomNumberGenerator, fish: Array[String]) -> String:
	var total := 0.0
	for id in fish:
		total += float(FISH[id]["weight"])
	var pick := rng.randf() * total
	for id in fish:
		pick -= float(FISH[id]["weight"])
		if pick <= 0.0:
			return id
	return fish[0]


## Se todo peixe da receita está no rio neste dia.
static func fish_available(recipe: RecipeData, world_seed: int, day: int) -> bool:
	for ingredient_id in recipe.ingredients:
		if FISH.has(ingredient_id) and not fish_today(world_seed, day).has(ingredient_id):
			return false
	return true


## Quantos peixes ainda dá para pegar hoje.
static func fish_left() -> int:
	return range(FISH_PER_DAY).filter(func(index: int) -> bool: return GameState.wild_ready("peixe_%d" % index, DAILY)).size()


## A chave do próximo peixe de hoje, ou "".
static func next_fish_key() -> String:
	for index in range(FISH_PER_DAY):
		if GameState.wild_ready("peixe_%d" % index, DAILY):
			return "peixe_%d" % index
	return ""
