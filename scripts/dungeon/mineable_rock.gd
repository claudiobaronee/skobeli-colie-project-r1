class_name MineableRock
extends StaticBody3D
## Um bloco de rocha que tapa uma passagem da masmorra (um ladrilho de
## DungeonLayout.rock). O explorador o quebra a golpes de espada: cada golpe
## lasca a rocha (treme, solta poeira e pedrinhas); no último ela desmorona,
## a passagem abre e cai o que ela tinha (`yields`): pedra e, quando houver
## minérios, o do veio do bloco.
##
## A rocha é mais clara, quente e calombuda que as paredes, para o jogador
## ver que dá para quebrar. Ela colide como parede (tapa a passagem e a visão dos
## esqueletos).

signal broken(rock: MineableRock)

const GROUP := "mineable_rock"
## O mineral que sai de todo bloco.
const STONE := "pedra"
const SIZE := DungeonLayout.TILE
const HEIGHT := DungeonFloor.WALL_HEIGHT
const COLOR := Color("a39380")
const DARK := Color("4d4239")

## O ladrilho que o bloco tapa.
var tile := Vector2i.ZERO
## O veio do bloco: id de um MineralData, ou "" (só pedra).
var vein := ""
## Golpes que ainda faltam.
var hits_left := 1
var hardness := 1

var _visual: Node3D
var _shake: Tween


static func make(p_tile: Vector2i, p_vein := "") -> MineableRock:
	var rock := MineableRock.new()
	rock.tile = p_tile
	rock.vein = p_vein
	rock.hardness = rock._hardness()
	rock.hits_left = rock.hardness
	rock.position = DungeonLayout.tile_to_world(p_tile)
	return rock


## Golpes para quebrar: os do mineral do veio, ou os da pedra.
func _hardness() -> int:
	var mineral := Catalog.mineral(vein if not vein.is_empty() else STONE)
	return maxi(mineral.hardness if mineral != null else 4, 1)


func _ready() -> void:
	name = "MineableRock_%d_%d" % [tile.x, tile.y]
	add_to_group(GROUP)
	collision_layer = DungeonTavern.WALL_LAYER | 1
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(SIZE, HEIGHT, SIZE)
	shape.shape = box
	shape.position.y = HEIGHT * 0.5
	add_child(shape)
	_visual = Node3D.new()
	_visual.name = "Look"
	add_child(_visual)
	_build_look()


## Um monte de rocha calombuda (três pedras grandes encaixadas) com
## pedrinhas no pé, mais clara e quente que as paredes. Tudo depende do
## ladrilho, então o mesmo andar sai igual.
func _build_look() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tile)
	# Rocha com textura (a mesma do morro da caverna), um pouco mais quente.
	var material := VillageKit.rock_material(0.0, Color("d8c8b4"))
	var pieces := [
		[Vector3(0.0, 1.0, 0.0), Vector3(1.02, 1.15, 1.02)],
		[Vector3(rng.randf_range(-0.25, 0.25), 0.5, rng.randf_range(-0.25, 0.25)), Vector3(1.0, 0.7, 1.0)],
		[Vector3(rng.randf_range(-0.2, 0.2), 1.95, rng.randf_range(-0.2, 0.2)), Vector3(0.95, 0.65, 0.95)],
	]
	for i in range(pieces.size()):
		var blob := CaveDressing._piece(_visual, CaveDressing.rock_blob(absi(hash(tile)) % 5 + i * 5, DARK, COLOR, 0.2), material, pieces[i][0], Vector3(0.0, rng.randf() * TAU, 0.0), false)
		blob.scale = pieces[i][1]
	var vein_mineral := Catalog.mineral(vein) if not vein.is_empty() else null
	var pebble_material := material
	for face in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var side := Vector3(face.z, 0.0, -face.x)
		# As pintas do veio (minérios futuros).
		if vein_mineral != null and vein_mineral.vein_color.a > 0.0:
			var fleck := CaveDressing.plain(vein_mineral.vein_color, 0.4, 0.6)
			fleck.emission_enabled = true
			fleck.emission = vein_mineral.vein_color
			fleck.emission_energy_multiplier = 0.4
			for i in range(4):
				var dot := SphereMesh.new()
				dot.radius = rng.randf_range(0.06, 0.11)
				dot.height = dot.radius * 2.0
				var at: Vector3 = face * (SIZE * 0.55) + side * rng.randf_range(-0.6, 0.6) + Vector3(0.0, rng.randf_range(0.4, HEIGHT - 0.4), 0.0)
				CaveDressing._piece(_visual, dot, fleck, at, Vector3.ZERO, false)
		# Pedrinhas soltas no pé.
		for i in range(3):
			var pebble := SphereMesh.new()
			pebble.radius = rng.randf_range(0.06, 0.13)
			pebble.height = pebble.radius * 1.4
			pebble.radial_segments = 6
			pebble.rings = 3
			CaveDressing._piece(_visual, pebble, pebble_material, face * (SIZE * 0.6 + rng.randf_range(0.0, 0.25)) + side * rng.randf_range(-0.8, 0.8) + Vector3(0.0, 0.04, 0.0), Vector3.ZERO, false)


func is_intact() -> bool:
	return hits_left > 0


## Um golpe de picareta (ou de espada). Devolve true se acertou; no último
## golpe a rocha desmorona e emite `broken`.
func take_hit(power := 1) -> bool:
	if hits_left <= 0:
		return false
	hits_left = maxi(hits_left - power, 0)
	_chips(10 if hits_left > 0 else 28)
	if hits_left <= 0:
		_crumble()
		return true
	# Treme e encolhe um pouco a cada golpe, para mostrar o dano.
	if _shake != null:
		_shake.kill()
	var worn := lerpf(1.0, 0.9, 1.0 - float(hits_left) / float(hardness))
	_shake = create_tween()
	_shake.tween_property(_visual, "position", Vector3(0.06, 0.0, -0.05), 0.04)
	_shake.tween_property(_visual, "position", Vector3(-0.05, 0.0, 0.04), 0.05)
	_shake.tween_property(_visual, "position", Vector3.ZERO, 0.05)
	_shake.parallel().tween_property(_visual, "scale", Vector3(worn, 1.0, worn), 0.1)
	return true


## O que o bloco dá ao quebrar: id do mineral -> unidades.
func yields(rng: RandomNumberGenerator) -> Dictionary:
	var result := {}
	var stone := Catalog.mineral(STONE)
	result[STONE] = stone.roll_yield(rng) if stone != null else 1
	if not vein.is_empty():
		var ore := Catalog.mineral(vein)
		if ore != null:
			result[vein] = int(result.get(vein, 0)) + ore.roll_yield(rng)
	return result


## Desmorona: some a colisão e o bloco, ficam um montinho de cascalho e a
## poeira.
func _crumble() -> void:
	remove_from_group(GROUP)
	for child in get_children():
		if child is CollisionShape3D:
			child.queue_free()
	collision_layer = 0
	var tween := create_tween()
	tween.tween_property(_visual, "scale", Vector3(1.05, 0.05, 1.05), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_visual.queue_free)
	var rubble := DungeonTavern._load("rubble_half")
	rubble.name = "Rubble"
	rubble.scale = Vector3(0.28, 0.12, 0.28)
	rubble.rotation.y = float(hash(tile) % 628) * 0.01
	add_child(rubble)
	broken.emit(self)


## Lascas e poeira saindo da rocha.
func _chips(amount: int) -> void:
	var particles := CPUParticles3D.new()
	particles.name = "Chips"
	particles.position = Vector3(0.0, 1.0, 0.0)
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.amount = amount
	particles.lifetime = 0.8
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(SIZE * 0.5, 0.8, SIZE * 0.5)
	particles.direction = Vector3.UP
	particles.spread = 80.0
	particles.initial_velocity_min = 1.0
	particles.initial_velocity_max = 2.6
	particles.gravity = Vector3(0.0, -9.0, 0.0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.2
	var chip := BoxMesh.new()
	chip.size = Vector3.ONE * 0.07
	var material := CaveDressing.plain(COLOR.lightened(0.1), 1.0)
	chip.material = material
	particles.mesh = chip
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(particles.lifetime + 0.3).timeout.connect(particles.queue_free)
