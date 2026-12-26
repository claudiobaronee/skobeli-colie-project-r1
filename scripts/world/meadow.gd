class_name Meadow
extends RefCounted
## O tapete de grama e as florzinhas que cobrem o chão lá fora, e o que flutua no
## ar: vaga-lumes, poeira dourada e folhas caindo. Tudo é MultiMesh em blocos, com
## o movimento feito na placa de vídeo (shaders/stylized/). Os números estão em
## data/world_style.tres (WorldStyle).

const GRASS_SHADER := preload("res://shaders/stylized/grass.gdshader")
const MOTES_SHADER := preload("res://shaders/stylized/floating_motes.gdshader")
const LEAVES_SHADER := preload("res://shaders/stylized/drifting_leaves.gdshader")

## O tamanho dos blocos e o das casas da grade em que se pergunta se nasce grama.
const CHUNK := 12.0
const CELL := 0.5
## Acima disto no ruído dos canteiros nascem flores.
const FLOWER_PATCH := 0.18

static var _meshes := {}
static var _materials := {}


## Cobre `area` (x, z) de grama e flores. `grows` recebe o ponto e devolve a altura
## ali, de 0 (não nasce) a 1. `village_rect` é onde o chão é de campo; fora dele
## é de floresta (o mesmo do terrain.gdshader).
static func carpet(parent: Node3D, area: Rect2, village_rect: Rect2, seed_value: int, grows: Callable) -> void:
	var style := VillageKit.STYLE
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tall := CaveDressing.noise(4177, 0.09)
	var beds := CaveDressing.noise(977, 0.11)
	# Por bloco: os tufos de perto, os de longe e as flores.
	var chunks := {}
	var per_cell := style.grass_density * CELL * CELL
	var flowers_per_cell := style.flower_density * CELL * CELL
	var z := area.position.y
	while z < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var corner := Vector2(x, z)
			var middle := corner + Vector2.ONE * CELL * 0.5
			x += CELL
			var allowed: float = grows.call(middle)
			if allowed <= 0.0:
				continue
			var key := Vector2i((middle / CHUNK).floor())
			if not chunks.has(key):
				chunks[key] = [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
			var layers: Array = chunks[key]
			var lush := allowed * (1.0 + tall.get_noise_2d(middle.x, middle.y) * 0.9)
			for _index in range(_roll(rng, per_cell)):
				_put(layers[rng.randi() % 2], rng, corner, style.grass_height * lush * rng.randf_range(0.75, 1.3), Color.BLACK)
			var bed := beds.get_noise_2d(middle.x, middle.y)
			if bed > FLOWER_PATCH and not style.flower_colors.is_empty():
				# Cada canteiro tem a cor dele, com algumas flores de outra.
				var pick := int(absf(tall.get_noise_2d(middle.x * 0.3 + 50.0, middle.y * 0.3)) * 23.0)
				for _index in range(_roll(rng, flowers_per_cell)):
					var color := style.flower_colors[(pick + (rng.randi() % 5 if rng.randf() < 0.25 else 0)) % style.flower_colors.size()]
					_put(layers[2], rng, corner, rng.randf_range(0.8, 1.25), color)
		z += CELL
	for key: Vector2i in chunks:
		var layers: Array = chunks[key]
		_add_chunk(parent, "GrassNear", key, tuft_mesh(), layers[0], grass_material("near", village_rect), style.grass_near)
		_add_chunk(parent, "GrassFar", key, tuft_mesh(), layers[1], grass_material("far", village_rect), style.grass_far)
		_add_chunk(parent, "Wildflowers", key, flower_mesh(), layers[2], grass_material("flower", village_rect), style.grass_far * 0.75)


## Um número inteiro que na média dá `amount`.
static func _roll(rng: RandomNumberGenerator, amount: float) -> int:
	return int(amount) + (1 if rng.randf() < amount - floorf(amount) else 0)


## Uma planta num canto da casa, no formato do MultiMesh.buffer: três linhas da
## transformação e a cor (INSTANCE_CUSTOM).
static func _put(buffer: PackedFloat32Array, rng: RandomNumberGenerator, corner: Vector2, size: float, color: Color) -> void:
	var turn := rng.randf() * TAU
	var wide := maxf(size, 0.13) if color == Color.BLACK else size
	var c := cos(turn) * wide
	var s := sin(turn) * wide
	color = color.srgb_to_linear()
	buffer.append_array(PackedFloat32Array([
		c, 0.0, s, corner.x + rng.randf() * CELL,
		0.0, size, 0.0, 0.0,
		-s, 0.0, c, corner.y + rng.randf() * CELL,
		color.r, color.g, color.b, 1.0]))


static func _add_chunk(parent: Node3D, label: String, key: Vector2i, mesh: Mesh, buffer: PackedFloat32Array, material: Material, reach: float) -> void:
	if buffer.is_empty():
		return
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = buffer.size() / 16
	multi.buffer = buffer
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(key.x * CHUNK, -0.1, key.y * CHUNK), Vector3(CHUNK, 1.0, CHUNK)).grow(0.4)
	# O shader já encolheu tudo quando o bloco inteiro passa do alcance.
	instance.visibility_range_end = reach + CHUNK * 0.75
	parent.add_child(instance)


static func grass_material(kind: String, village_rect: Rect2) -> ShaderMaterial:
	var key := "%s_%s" % [kind, village_rect]
	if not _materials.has(key):
		var style := VillageKit.STYLE
		var material := style.apply(ShaderMaterial.new())
		material.shader = GRASS_SHADER
		var reach: float = {"near": style.grass_near, "far": style.grass_far, "flower": style.grass_far * 0.75}[kind]
		material.set_shader_parameter("fade_begin", reach * 0.6)
		material.set_shader_parameter("fade_end", reach)
		material.set_shader_parameter("widen", 0.9 if kind == "far" else 0.0)
		material.set_shader_parameter("village_rect", Vector4(village_rect.position.x, village_rect.position.y, village_rect.size.x, village_rect.size.y))
		_materials[key] = material
	return _materials[key]


## Um tufo de folhas largas e curvas, de 1 m de alto (a escala o encolhe).
static func tuft_mesh() -> ArrayMesh:
	if not _meshes.has("tuft"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 31
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for index in range(8):
			var turn := TAU * float(index) / 8.0 + rng.randf_range(-0.3, 0.3)
			var out := Vector3(cos(turn), 0.0, sin(turn))
			var foot := out * rng.randf_range(0.1, 0.75)
			_blade(surface, foot, out * rng.randf_range(0.2, 0.55), out.cross(Vector3.UP).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7)) * rng.randf_range(0.06, 0.095), rng.randf_range(0.7, 1.1), 0.0)
		_meshes["tuft"] = surface.commit()
	return _meshes["tuft"]


## Uma folha: larga embaixo, curvada para `lean` e com a ponta fina.
static func _blade(surface: SurfaceTool, foot: Vector3, lean: Vector3, half: Vector3, height: float, from: float) -> void:
	var knee := foot + lean * 0.35 + Vector3(0.0, height * 0.55, 0.0)
	var tip := foot + lean + Vector3(0.0, height, 0.0)
	var points := [[foot - half, from], [foot + half, from], [knee + half * 0.75, 0.55], [foot - half, from], [knee + half * 0.75, 0.55], [knee - half * 0.75, 0.55], [knee - half * 0.75, 0.55], [knee + half * 0.75, 0.55], [tip, 1.0]]
	for point: Array in points:
		surface.set_normal(Vector3.UP)
		surface.set_uv(Vector2(0.0, point[1]))
		surface.set_uv2(Vector2.ZERO)
		surface.add_vertex(point[0])


## Três florzinhas de cinco pétalas em hastes finas, do tamanho de verdade.
static func flower_mesh() -> ArrayMesh:
	if not _meshes.has("flower"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 8
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for index in range(3):
			var turn := TAU * float(index) / 3.0
			var foot := Vector3(cos(turn), 0.0, sin(turn)) * 0.09
			var height := rng.randf_range(0.2, 0.32)
			var lean := foot * 0.6
			_blade(surface, foot, lean, Vector3(0.006, 0.0, 0.0), height, 0.0)
			var heart := foot + lean + Vector3(0.0, height, 0.0)
			var face := Basis(Vector3(-sin(turn), 0.0, cos(turn)), -0.5)
			for leaf in range(5):
				var a := TAU * float(leaf) / 5.0
				var out := face * Vector3(cos(a), 0.18, sin(a))
				var side := face * Vector3(-sin(a), 0.0, cos(a))
				# Pétala de ponta redonda: um leque de três triângulos a partir do miolo.
				var rim := [heart + out * 0.018 + side * 0.013, heart + out * 0.036 + side * 0.012, heart + out * 0.036 - side * 0.012, heart + out * 0.018 - side * 0.013]
				var corners := [heart, rim[0], rim[1], heart, rim[1], rim[2], heart, rim[2], rim[3]]
				for at in range(9):
					surface.set_normal(Vector3.UP)
					# O miolo é mais escuro que a ponta da pétala.
					surface.set_uv(Vector2(0.0, 0.3 if at % 3 == 0 else 1.0))
					surface.set_uv2(Vector2(1.0, 0.0))
					surface.add_vertex(corners[at])
			# O miolo amarelo (UV2.x acima de 1 no shader).
			for leaf in range(5):
				for at: float in [-1.0, float(leaf), float(leaf + 1)]:
					var a := TAU * at / 5.0
					surface.set_normal(Vector3.UP)
					surface.set_uv(Vector2(0.0, 1.0))
					surface.set_uv2(Vector2(2.0, 0.0))
					surface.add_vertex(heart + face * (Vector3(0.0, 0.012, 0.0) if at < 0.0 else Vector3(cos(a) * 0.012, 0.007, sin(a) * 0.012)))
		_meshes["flower"] = surface.commit()
	return _meshes["flower"]


# --- A vida no ar -----------------------------------------------------------------------

## Vaga-lumes, poeira e folhas caindo em `area`, onde `grows` deixa: nunca dentro
## das casas.
static func air(parent: Node3D, area: Rect2, seed_value: int, grows: Callable) -> void:
	var style := VillageKit.STYLE
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var quad := QuadMesh.new()
	_float(parent, "Fireflies", quad, _motes("fireflies", style.firefly_color, style.firefly_glow, 0.2, 1.2, 0.35, 1.0, 40.0), _spots(rng, area, grows, style.fireflies, 0.35, 1.7), area)
	_float(parent, "DustMotes", quad, _motes("dust", Color("ffd9a0"), 0.7, 0.022, 0.8, 0.22, 0.0, 14.0), _spots(rng, area, grows, style.dust_motes, 0.3, 3.0), area)
	if not _materials.has("leaves"):
		var material := style.apply(ShaderMaterial.new())
		material.shader = LEAVES_SHADER
		_materials["leaves"] = material
	_float(parent, "FallingLeaves", quad, _materials["leaves"], _spots(rng, area, grows, style.falling_leaves, 3.0, 5.5), area)


static func _motes(key: String, color: Color, energy: float, size: float, wander: float, pace: float, blink: float, reach: float) -> ShaderMaterial:
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = MOTES_SHADER
		for entry: Array in [["mote_color", color], ["energy", energy], ["size", size], ["wander", wander], ["pace", pace], ["blink", blink], ["reach", reach]]:
			material.set_shader_parameter(entry[0], entry[1])
		_materials[key] = material
	return _materials[key]


static func _spots(rng: RandomNumberGenerator, area: Rect2, grows: Callable, count: int, low: float, high: float) -> Array[Vector3]:
	var spots: Array[Vector3] = []
	for _index in range(count):
		var spot := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		if float(grows.call(spot)) > 0.0:
			spots.append(Vector3(spot.x, rng.randf_range(low, high), spot.y))
	return spots


static func _float(parent: Node3D, label: String, mesh: Mesh, material: Material, spots: Array[Vector3], area: Rect2) -> void:
	if spots.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(label)
	var style := VillageKit.STYLE
	var tints := [style.tree_light, style.meadow_gold, style.accent_light, style.blossom_light]
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	multi.use_colors = true
	multi.mesh = mesh
	multi.instance_count = spots.size()
	for index in range(spots.size()):
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, spots[index]))
		multi.set_instance_custom_data(index, Color(rng.randf(), rng.randf(), rng.randf(), 1.0))
		multi.set_instance_color(index, (tints[rng.randi() % tints.size()] as Color).srgb_to_linear())
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = AABB(Vector3(area.position.x, 0.0, area.position.y), Vector3(area.size.x, 7.0, area.size.y)).grow(3.0)
	parent.add_child(instance)
