class_name WildPlant
extends Node3D
## Algo que se colhe na floresta: a amoreira, as ervas do mato e a colmeia numa
## árvore seca. Colhida, perde as frutas (ou some, a erva) até voltar, em
## WildsMap.PLANT_REST dias.

var key := ""
var id := ""
var amount := 1
var ripe := true

## O que some ao colher.
var _fruit := Node3D.new()


## `spec` é uma entrada de WildsMap.plants.
func _init(spec: Dictionary, p_ripe: bool) -> void:
	key = spec["key"]
	id = spec["id"]
	amount = spec["amount"]
	ripe = p_ripe
	name = "Plant_" + key
	position = spec["spot"]
	add_child(_fruit)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	match id:
		"amora":
			VillageKit.place(self, VillageKit.nature("Bush_Common"), Vector3.ZERO, rng.randf() * TAU, 0.95)
			_fruit.add_child(LowPoly.model("Berries", "amoras", _build_berries))
		"mel":
			VillageKit.place(self, VillageKit.nature("DeadTree_1"), Vector3.ZERO, rng.randf() * TAU, 0.55)
			var hive := WildModels.hive()
			hive.position = Vector3(0.0, 1.75, 0.34)
			_fruit.add_child(hive)
		_:
			for index in range(3):
				var turn := TAU * float(index) / 3.0
				VillageKit.place(_fruit, VillageKit.nature("Plant_1"), Vector3(cos(turn), 0.0, sin(turn)) * 0.22, rng.randf() * TAU, 0.5)
			_fruit.add_child(LowPoly.model("Blossoms", "flores_do_mato", _build_blossoms))
	_fruit.visible = ripe


func pick() -> void:
	ripe = false
	var tween := create_tween()
	tween.tween_property(_fruit, "scale", Vector3.ONE * 0.05, 0.18)
	tween.tween_callback(func() -> void: _fruit.visible = false)


## Para onde o balão da ação aponta.
func height() -> float:
	return 1.5 if id == "mel" else 0.6


static func _build_berries(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	for index in range(26):
		var turn := rng.randf() * TAU
		var lift := rng.randf_range(0.1, 1.2)
		var out := Vector3(cos(turn) * cos(lift), sin(lift), sin(turn) * cos(lift))
		LowPoly.knob(matte, rng, out * Vector3(0.62, 0.72, 0.62) + Vector3(0.0, 0.15, 0.0), rng.randf_range(0.045, 0.065), Color("6a2a86") if index % 3 != 0 else Color("a83a68"))


static func _build_blossoms(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	for _index in range(9):
		var foot := Vector3(rng.randf_range(-0.3, 0.3), 0.0, rng.randf_range(-0.3, 0.3))
		var top := foot * 1.2 + Vector3(0.0, rng.randf_range(0.4, 0.62), 0.0)
		LowPoly.tube(matte, rng, [foot, top], [0.008, 0.006], Color("6b9a3a"))
		LowPoly.knob(matte, rng, top, 0.045, Color("f2e6b0"))
