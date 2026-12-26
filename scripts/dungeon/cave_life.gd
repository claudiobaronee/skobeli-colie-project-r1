class_name CaveLife
extends RefCounted
## A luz e a vida das cavernas da masmorra, por cima do que o CaveHalls monta: moitas
## de cristal das quatro cores de AmbienceStyle, fios de luz pendurados do teto,
## partículas e neblina baixa. Só vista, sem colisão e com sorteio próprio, para os
## obstáculos do CaveHalls ficarem onde sempre ficaram.

const LOOK := PaintedMaterials.LOOK

var _floor: DungeonFloor
var _parent: Node3D
var _rng := RandomNumberGenerator.new()


func _init(p_floor: DungeonFloor, p_parent: Node3D) -> void:
	_floor = p_floor
	_parent = p_parent
	_rng.seed = _floor.layout.seed_value * 41 + 7


## `index` é a caverna no andar: cada uma puxa para uma cor, e as vizinhas não repetem.
func fill(cavern: Dictionary, index: int) -> void:
	var colors := LOOK.glow_colors
	if colors.is_empty():
		return
	var main := colors[(index + _floor.layout.seed_value) % colors.size()]
	var second := colors[(index + _floor.layout.seed_value + 1) % colors.size()]
	if String(cavern["kind"]) == "camp":
		main = colors[colors.size() - 1]
	_accents(cavern, main, second)
	_strands(cavern, second)
	_motes(cavern, main)
	_mist(cavern, main)


func _wall_spot(tiles: Array) -> Vector3:
	for attempt in range(24):
		var tile: Vector2i = tiles[_rng.randi_range(0, tiles.size() - 1)]
		for step in DungeonLayout.DIRECTIONS:
			if not _floor.layout.is_floor(tile + step):
				return DungeonLayout.tile_to_world(tile) + Vector3(step.x, 0.0, step.y) * DungeonLayout.TILE * 0.22 + Vector3(step.y, 0.0, step.x) * _rng.randf_range(-0.6, 0.6)
	return DungeonLayout.tile_to_world(tiles[0])


func _accents(cavern: Dictionary, main: Color, second: Color) -> void:
	for index in range(LOOK.accent_crystals):
		var color := main if index % 2 == 0 else second
		var spot := _wall_spot(cavern["tiles"])
		var shards: Array[Dictionary] = []
		for shard in range(_rng.randi_range(5, 8)):
			var height := _rng.randf_range(0.3, 0.95)
			shards.append({
				"spot": Vector3(_rng.randf_range(-0.22, 0.22), height * 0.35, _rng.randf_range(-0.22, 0.22)), "height": height,
				"turn": Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf() * TAU, _rng.randf_range(-0.6, 0.6)),
			})
		cluster(_parent, spot, shards, color)
		if index < 2:
			_floor.add_light(spot + Vector3(0.0, 0.8, 0.0), color, LOOK.accent_energy, LOOK.accent_reach)


## Uma moita de cristais numa malha só. Cada um é {"spot" (o meio), "height", "turn"}.
static func cluster(parent: Node3D, spot: Vector3, shards: Array[Dictionary], color: Color) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(shards.size()):
		var shard := shards[index]
		var height: float = shard["height"]
		var wide := height * 0.13 + 0.03
		var place := Transform3D(Basis.from_euler(shard["turn"]), shard["spot"])
		var own := fmod(index * 0.37 + spot.x, 1.0)
		var rings: Array = [[-0.5, 0.75, 0.0], [0.18, 1.0, 0.65], [0.5, 0.04, 1.0]]
		for ring in range(2):
			for side in range(6):
				var corners: Array[Vector3] = []
				for pick: Array in [[0, 0], [0, 1], [1, 1], [1, 0]]:
					var level: Array = rings[ring + pick[0]]
					var angle: float = TAU * (side + pick[1]) / 6.0
					# Faces desiguais, como pedra lapidada à mão.
					var reach: float = wide * level[1] * (1.0 + 0.22 * sin(posmod(side + pick[1], 6) * 2.4 + index))
					corners.append(place * Vector3(cos(angle) * reach, height * level[0], sin(angle) * reach))
				var low := Color(rings[ring][2], own, 0.0)
				var high := Color(rings[ring + 1][2], own, 0.0)
				_facet(tool, [corners[0], corners[1], corners[2]], [low, low, high], place.origin)
				_facet(tool, [corners[0], corners[2], corners[3]], [low, high, high], place.origin)
	var node := PropMesh.show(parent, tool.commit(), spot, 0.0, false, 34.0)
	node.name = "Crystals"
	node.material_override = PaintedMaterials.crystal(color)


static func _facet(tool: SurfaceTool, points: Array, colors: Array, inside: Vector3) -> void:
	var normal: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
	if normal.length_squared() < 1e-14:
		return
	normal = normal.normalized()
	var order := [0, 2, 1]
	if normal.dot((points[0] + points[1] + points[2]) / 3.0 - inside) < 0.0:
		normal = -normal
		order = [0, 1, 2]
	for index: int in order:
		tool.set_normal(normal)
		tool.set_color(colors[index])
		tool.add_vertex(points[index])


## Fios finos com gotas de luz, pendurados do teto, acima da cabeça.
func _strands(cavern: Dictionary, color: Color) -> void:
	var tiles: Array = cavern["tiles"]
	var shape := PropMesh.new(_rng.randi())
	var hung := 0
	for index in range(LOOK.glow_strands):
		var tile: Vector2i = tiles[_rng.randi_range(0, tiles.size() - 1)]
		var spot := DungeonLayout.tile_to_world(tile) + Vector3(_rng.randf_range(-0.8, 0.8), 0.0, _rng.randf_range(-0.8, 0.8))
		var top := _floor.rock_mass.ceiling_at(spot)
		if top < 2.9:
			continue
		hung += 1
		for thread in range(_rng.randi_range(1, 3)):
			var from := spot + Vector3(_rng.randf_range(-0.3, 0.3), top + 0.1, _rng.randf_range(-0.3, 0.3))
			var length := _rng.randf_range(0.35, minf(top - 2.2, 1.6))
			shape.rod(from, from - Vector3(0.0, length + 0.1, 0.0), 0.006, Color("3f5a52"), PropMesh.MATTE, 3)
			# Folhinhas escuras no fio e, na ponta, uma gota acesa.
			for leaf in range(int(length / 0.14)):
				shape.ball(Vector3(0.035, 0.012, 0.02), from + Vector3(0.025 if leaf % 2 == 0 else -0.025, -0.15 - leaf * 0.14, 0.0), Color("4d8a78"), PropMesh.MATTE, 4)
			shape.ball(Vector3(0.03, 0.045, 0.03), from - Vector3(0.0, length + 0.12, 0.0), color, PropMesh.GLOW, 6)
	if hung > 0:
		PropMesh.show(_parent, shape.commit(), Vector3.ZERO, 0.0, false, 0.0).name = "GlowStrands"


func _motes(cavern: Dictionary, color: Color) -> void:
	if LOOK.cave_motes <= 0:
		return
	var tiles: Array = cavern["tiles"]
	var quad := QuadMesh.new()
	quad.material = PaintedMaterials.motes(color.lerp(Color.WHITE, 0.25))
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = quad
	multi.instance_count = LOOK.cave_motes
	var bounds := AABB(DungeonLayout.tile_to_world(tiles[0]), Vector3.ZERO)
	for index in range(LOOK.cave_motes):
		var tile: Vector2i = tiles[_rng.randi_range(0, tiles.size() - 1)]
		var spot := DungeonLayout.tile_to_world(tile) + Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(0.3, 2.4), _rng.randf_range(-0.9, 0.9))
		bounds = bounds.expand(spot)
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, spot))
		multi.set_instance_custom_data(index, Color(_rng.randf(), _rng.randf(), _rng.randf(), 1.0))
	var node := MultiMeshInstance3D.new()
	node.name = "CaveMotes"
	node.multimesh = multi
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = bounds.grow(1.5)
	_parent.add_child(node)


## Uma neblina rala no chão, da cor da caverna (só no Forward+, que tem névoa volumétrica).
func _mist(cavern: Dictionary, color: Color) -> void:
	if LOOK.cave_mist <= 0.0 or RenderingServer.get_current_rendering_method() != "forward_plus":
		return
	var bounds := AABB(DungeonLayout.tile_to_world(cavern["center"]), Vector3.ZERO)
	for tile: Vector2i in cavern["tiles"]:
		bounds = bounds.expand(DungeonLayout.tile_to_world(tile))
	var material := FogMaterial.new()
	material.density = LOOK.cave_mist
	material.albedo = color.lerp(Color.WHITE, 0.4)
	material.emission = color * 0.02
	material.height_falloff = 1.2
	material.edge_fade = 0.6
	var fog := FogVolume.new()
	fog.name = "CaveMist"
	fog.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	fog.size = Vector3(bounds.size.x + 5.0, 3.2, bounds.size.z + 5.0)
	fog.position = bounds.get_center() + Vector3(0.0, 0.3, 0.0)
	fog.material = material
	_parent.add_child(fog)
