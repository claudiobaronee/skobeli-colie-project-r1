class_name SpellFx
extends RefCounted
## Os efeitos das armas, feitos em código: partículas macias, clarões, anéis de
## choque, a explosão, o gelo que estilhaça, o raio e as folhas que caem. Tudo
## se apaga sozinho. Nada disto muda as regras: quem tira vida é Shot e Ranged.

enum Look { SOFT, SPARK, RING, SHARD, LEAF }

static var _materials: Dictionary = {}
static var _textures: Dictionary = {}


# --- Peças ------------------------------------------------------------------------

## Um nó solto em `spot` que some depois de `seconds`.
static func holder(parent: Node, spot: Vector3, seconds: float) -> Node3D:
	var node := Node3D.new()
	node.name = "Fx"
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(node)
	node.global_position = spot
	var tween := node.create_tween()
	tween.tween_interval(seconds)
	tween.tween_callback(node.queue_free)
	return node


## Partículas: `spec` muda o que não for o padrão. "colors" é a cor do começo
## ao fim da vida, "size" o tamanho, "speed" [mínima, máxima] e "once" se sai
## tudo de uma vez.
static func particles(parent: Node3D, spec: Dictionary) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	var look: Look = spec.get("look", Look.SOFT)
	node.amount = int(spec.get("amount", 16))
	node.lifetime = float(spec.get("life", 0.6))
	node.lifetime_randomness = 0.4
	node.one_shot = bool(spec.get("once", false))
	node.explosiveness = float(spec.get("explosive", 0.95 if node.one_shot else 0.0))
	node.local_coords = bool(spec.get("local", false))
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	node.emission_sphere_radius = float(spec.get("radius", 0.05))
	node.direction = spec.get("direction", Vector3.UP)
	node.spread = float(spec.get("spread", 180.0))
	var speed: Array = spec.get("speed", [0.2, 0.8])
	node.initial_velocity_min = speed[0]
	node.initial_velocity_max = speed[1]
	node.gravity = spec.get("gravity", Vector3.ZERO)
	node.damping_min = float(spec.get("damping", 0.0))
	node.damping_max = node.damping_min * 1.4
	node.scale_amount_min = 0.55
	node.scale_amount_max = 1.2
	if look != Look.SPARK:
		node.angle_min = -180.0
		node.angle_max = 180.0
	if spec.has("spin"):
		node.angular_velocity_min = -float(spec["spin"])
		node.angular_velocity_max = float(spec["spin"])
	var shape: Array = spec.get("grow", [1.0, 0.2])
	var curve := Curve.new()
	curve.max_value = maxf(maxf(shape[0], shape[1]), 1.0)
	curve.add_point(Vector2(0.0, shape[0]))
	curve.add_point(Vector2(1.0, shape[1]))
	node.scale_amount_curve = curve
	var ramp := Gradient.new()
	var colors: Array = spec.get("colors", [Color.WHITE, Color(1, 1, 1, 0)])
	ramp.offsets = PackedFloat32Array(range(colors.size()).map(func(index: int) -> float: return float(index) / float(colors.size() - 1)))
	ramp.colors = PackedColorArray(colors)
	node.color_ramp = ramp
	node.mesh = _particle_mesh(look, float(spec.get("size", 0.2)), bool(spec.get("add", look != Look.LEAF)))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = spec.get("at", Vector3.ZERO)
	node.emitting = true
	return node


static func _particle_mesh(look: Look, size: float, add: bool) -> Mesh:
	if look == Look.SHARD:
		var shard := PrismMesh.new()
		shard.size = Vector3(size * 0.45, size, size * 0.3)
		shard.material = glow_material(Color.WHITE, true)
		return shard
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = sprite_material(look, add)
	return quad


## O material das partículas e dos clarões: a cor vem do vértice.
static func sprite_material(look: Look, add: bool) -> StandardMaterial3D:
	var key := "sprite_%d_%s" % [look, add]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if look != Look.LEAF else BaseMaterial3D.SHADING_MODE_PER_VERTEX
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true
		material.vertex_color_use_as_albedo = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.albedo_texture = _texture(look)
		_materials[key] = material
	return _materials[key]


## Uma cor que brilha, para raios e lascas.
static func glow_material(color: Color, by_vertex := false) -> StandardMaterial3D:
	var key := "glow_%s_%s" % [color, by_vertex]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.vertex_color_use_as_albedo = by_vertex
		material.albedo_color = color
		_materials[key] = material
	return _materials[key]


static func _texture(look: Look) -> Texture2D:
	if _textures.has(look):
		return _textures[look]
	var size := 64
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var point := Vector2(x + 0.5, y + 0.5) / float(size) * 2.0 - Vector2.ONE
			var away := point.length()
			var alpha := 0.0
			match look:
				Look.SPARK:
					# Um ponto forte com quatro raios finos.
					alpha = clampf(0.06 / maxf(away, 0.01) - 0.06, 0.0, 1.0) + clampf(0.012 / maxf(absf(point.x * point.y), 0.0015) * (1.0 - away) * 0.12, 0.0, 1.0)
				Look.RING:
					alpha = smoothstep(0.55, 0.86, away) * (1.0 - smoothstep(0.86, 0.98, away))
				Look.LEAF:
					alpha = 1.0 if absf(point.x) < 0.5 * (1.0 - point.y * point.y) else 0.0
				_:
					alpha = pow(clampf(1.0 - away, 0.0, 1.0), 1.6)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))
	image.generate_mipmaps()
	_textures[look] = ImageTexture.create_from_image(image)
	return _textures[look]


## Uma bola que ferve (magic_orb.gdshader).
static func orb(radius: float, core: Color, rim: Color, power := 2.2, boil := 0.18) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 24
	mesh.rings = 14
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/weapons/magic_orb.gdshader")
	material.set_shader_parameter("core", core)
	material.set_shader_parameter("rim", rim)
	material.set_shader_parameter("power", power)
	material.set_shader_parameter("boil", boil)
	var ball := MeshInstance3D.new()
	ball.name = "Orb"
	ball.mesh = mesh
	ball.material_override = material
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ball


## Uma luz que acende e se apaga.
static func light(parent: Node3D, color: Color, energy: float, reach: float, seconds: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	parent.add_child(lamp)
	if seconds > 0.0:
		lamp.create_tween().tween_property(lamp, "light_energy", 0.0, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	return lamp


## Um clarão de frente para a câmera (ou deitado no chão, `flat`), que cresce
## até `size` e some.
static func flash(parent: Node3D, look: Look, color: Color, size: float, seconds: float, flat := false) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var material := sprite_material(look, true).duplicate() as StandardMaterial3D
	material.vertex_color_use_as_albedo = false
	material.albedo_color = color
	material.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED if flat else BaseMaterial3D.BILLBOARD_ENABLED
	var sprite := MeshInstance3D.new()
	sprite.mesh = quad
	sprite.material_override = material
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.scale = Vector3.ONE * size * 0.25
	if flat:
		sprite.rotation.x = -PI * 0.5
	parent.add_child(sprite)
	var tween := sprite.create_tween().set_parallel(true)
	tween.tween_property(sprite, "scale", Vector3.ONE * size, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, "albedo_color:a", 0.0, seconds).set_ease(Tween.EASE_IN)


# --- Fogo -------------------------------------------------------------------------

const FIRE := [Color(1.0, 0.36, 0.06, 0.7), Color(0.95, 0.17, 0.015, 0.55), Color(0.45, 0.03, 0.0, 0.3), Color(0.1, 0.0, 0.0, 0.0)]


## As chamas de algo que queima; ficam até o nó sair.
static func flames(parent: Node3D, spot: Vector3, radius: float, size: float, amount: int) -> CPUParticles3D:
	return particles(parent, {"at": spot, "amount": amount, "life": 0.55, "size": size, "radius": radius, "direction": Vector3.UP, "spread": 18.0,
		"speed": [0.4, 1.1], "gravity": Vector3(0.0, 1.6, 0.0), "colors": FIRE, "grow": [0.9, 0.25]})


static func explosion(parent: Node, spot: Vector3, radius: float) -> void:
	var root := holder(parent, spot, 1.8)
	light(root, Color("ff7a1e"), 2.2, radius * 3.0, 0.6)
	flash(root, Look.SOFT, Color(0.8, 0.12, 0.0, 0.4), radius * 2.2, 0.2)
	flash(root, Look.RING, Color(1.0, 0.22, 0.02, 0.7), radius * 2.4, 0.4)
	# O anel no chão, se a bola estourou perto dele.
	if spot.y < 1.6:
		var ground := Node3D.new()
		root.add_child(ground)
		ground.position.y = 0.06 - spot.y
		flash(ground, Look.RING, Color(1.2, 0.28, 0.03, 0.8), radius * 2.9, 0.5, true)
	var ball := orb(radius * 0.26, Color(1.0, 0.7, 0.16), Color(1.0, 0.3, 0.03), 1.1, 0.2)
	root.add_child(ball)
	var tween := ball.create_tween()
	tween.tween_property(ball, "scale", Vector3.ONE * 1.7, 0.13).from(Vector3.ONE * 0.3).set_ease(Tween.EASE_OUT)
	# Cresce mais um pouco enquanto se desmancha.
	tween.tween_property(ball, "scale", Vector3.ONE * 2.3, 0.38).set_ease(Tween.EASE_OUT)
	var fire := ball.material_override as ShaderMaterial
	tween.parallel().tween_method(func(gone: float) -> void: fire.set_shader_parameter("gone", gone), 0.0, 1.0, 0.38)
	tween.tween_callback(ball.hide)
	particles(root, {"once": true, "amount": 38, "life": 0.8, "size": 0.62, "radius": radius * 0.3, "speed": [1.8, 5.2], "damping": 5.0,
		"gravity": Vector3(0.0, 2.0, 0.0), "colors": FIRE, "grow": [0.6, 1.3]})
	particles(root, {"once": true, "look": Look.SPARK, "amount": 42, "life": 0.95, "size": 0.16, "radius": 0.15, "speed": [3.0, 8.0], "damping": 2.0,
		"gravity": Vector3(0.0, -7.0, 0.0), "colors": [Color(1.8, 0.9, 0.2), Color(1.6, 0.35, 0.04), Color(0.8, 0.08, 0.0, 0.0)]})
	# Um resto de fuligem escura que sobe.
	particles(root, {"once": true, "amount": 10, "life": 1.3, "size": 0.9, "add": false, "radius": radius * 0.3, "speed": [0.3, 1.0], "explosive": 0.7,
		"gravity": Vector3(0.0, 0.8, 0.0), "colors": [Color(0.12, 0.08, 0.06, 0.0), Color(0.12, 0.08, 0.06, 0.32), Color(0.1, 0.08, 0.07, 0.0)], "grow": [0.6, 1.5]})


# --- Gelo -------------------------------------------------------------------------

const ICE := [Color(0.6, 0.95, 1.2, 0.85), Color(0.2, 0.6, 1.1, 0.55), Color(0.08, 0.3, 0.8, 0.0)]


static func ice_burst(parent: Node, spot: Vector3, strength := 1.0) -> void:
	var root := holder(parent, spot, 1.4)
	light(root, Color("6fc8ff"), 1.5 * strength, 4.0, 0.4)
	flash(root, Look.SOFT, Color(0.25, 0.65, 1.0, 0.7), 1.2 * strength, 0.2)
	flash(root, Look.RING, Color(0.2, 0.65, 1.1, 0.7), 1.6 * strength, 0.32)
	particles(root, {"once": true, "look": Look.SHARD, "amount": int(16 * strength), "life": 0.7, "size": 0.15, "radius": 0.1, "speed": [1.8, 4.6],
		"gravity": Vector3(0.0, -9.0, 0.0), "colors": ICE, "spin": 500.0, "grow": [1.0, 0.5]})
	particles(root, {"once": true, "amount": int(12 * strength), "life": 0.9, "size": 0.5, "radius": 0.2, "speed": [0.3, 1.1], "damping": 1.5,
		"colors": [Color(0.5, 0.9, 1.2, 0.35), Color(0.35, 0.7, 1.0, 0.0)], "grow": [0.6, 1.4]})


## Cristais que prendem os pés de quem está gelado, em volta de `parent`.
static func crystals(parent: Node3D, radius: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Crystals"
	parent.add_child(root)
	var model := LowPoly.model("Ice", "cristais_de_gelo", _build_crystals)
	model.scale = Vector3(radius, 0.7 + radius * 0.6, radius) * 2.2
	for piece in model.find_children("*", "MeshInstance3D", true, false):
		var ice := StandardMaterial3D.new()
		ice.albedo_color = Color(0.62, 0.88, 1.0, 0.78)
		ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ice.roughness = 0.08
		ice.emission_enabled = true
		ice.emission = Color("3f9fe0")
		ice.emission_energy_multiplier = 0.7
		(piece as MeshInstance3D).material_override = ice
	root.add_child(model)
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.16).from(Vector3(0.6, 0.05, 0.6)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	particles(root, {"amount": 10, "life": 1.1, "size": 0.09, "look": Look.SPARK, "radius": radius, "speed": [0.05, 0.3], "at": Vector3(0.0, 0.5, 0.0), "colors": ICE})
	return root


static func _build_crystals(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	for index in range(9):
		var turn := TAU * float(index) / 9.0 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var tall := rng.randf_range(0.16, 0.42)
		var foot := out * rng.randf_range(0.3, 0.42)
		LowPoly.tube(matte, rng, [foot, foot + out * tall * 0.35 + Vector3.UP * tall * 0.7, foot + out * tall * 0.5 + Vector3.UP * tall], [0.07, 0.055, 0.004], Color("bfe9ff"), 0.12)


# --- Trovão -----------------------------------------------------------------------

## Um raio torto de `from` a `to`, com galhos, que pisca e some.
static func bolt(parent: Node, from: Vector3, to: Vector3, width := 0.05) -> void:
	var root := holder(parent, Vector3.ZERO, 0.4)
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var camera := parent.get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else from + Vector3.UP * 9.0
	for strike in range(3):
		var line := MeshInstance3D.new()
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mesh := ImmediateMesh.new()
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var points := _jagged(from, to, clampf(length * 0.035, 0.05, 0.16))
		_ribbon(mesh, points, width * 7.0, Color(0.2, 0.28, 1.1, 0.6), eye)
		_ribbon(mesh, points, width * 1.6, Color(1.5, 1.45, 1.2, 1.0), eye)
		for _branch in range(3):
			var at := points[randi_range(1, maxi(points.size() - 2, 1))]
			var tip := at + (to - from).normalized() * randf_range(0.2, 0.8) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.6
			var twig := _jagged(at, tip, 0.07)
			_ribbon(mesh, twig, width * 3.0, Color(0.2, 0.28, 1.1, 0.5), eye)
			_ribbon(mesh, twig, width * 0.8, Color(0.9, 1.0, 1.5, 0.9), eye)
		mesh.surface_end()
		line.mesh = mesh
		line.material_override = ribbon_material()
		root.add_child(line)
		# Três desenhos, um depois do outro: o raio treme.
		line.visible = strike == 0
		var tween := line.create_tween()
		tween.tween_interval(0.06 * float(strike))
		tween.tween_callback(line.show)
		tween.tween_interval(0.07 if strike < 2 else 0.12)
		tween.tween_callback(line.hide)


static func thunder_hit(parent: Node, spot: Vector3) -> void:
	var root := holder(parent, spot, 1.0)
	light(root, Color("aebcff"), 3.2, 7.0, 0.3)
	flash(root, Look.SPARK, Color(1.3, 1.2, 0.8, 1.0), 2.2, 0.22)
	flash(root, Look.RING, Color(0.3, 0.4, 1.3, 0.7), 1.7, 0.3)
	particles(root, {"once": true, "look": Look.SPARK, "amount": 26, "life": 0.6, "size": 0.15, "radius": 0.15, "speed": [2.5, 7.0], "damping": 3.0,
		"gravity": Vector3(0.0, -8.0, 0.0), "colors": [Color(1.6, 1.5, 0.9), Color(0.5, 0.6, 1.7), Color(0.15, 0.2, 0.9, 0.0)]})


static func _jagged(from: Vector3, to: Vector3, sway: float) -> PackedVector3Array:
	var points: PackedVector3Array = [from]
	var steps := clampi(int(from.distance_to(to) / 0.3), 3, 36)
	for index in range(1, steps):
		points.append(from.lerp(to, float(index) / float(steps)) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * sway)
	points.append(to)
	return points


## Uma fita pelos pontos, de frente para `eye` e mais fina na ponta.
static func _ribbon(mesh: ImmediateMesh, points: PackedVector3Array, width: float, color: Color, eye: Vector3) -> void:
	var sides: PackedVector3Array = []
	for index in range(points.size()):
		var along := points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]
		# Junto da câmera, fina: senão a ponta do cajado tapa a tela.
		var taper := lerpf(1.0, 0.35, float(index) / float(points.size() - 1)) * clampf(eye.distance_to(points[index]) / 4.0, 0.12, 1.0)
		sides.append(along.cross(eye - points[index]).normalized() * width * 0.5 * taper)
	for index in range(points.size() - 1):
		for corner: Array in [[index, 0.0], [index, 1.0], [index + 1, 1.0], [index, 0.0], [index + 1, 1.0], [index + 1, 0.0]]:
			var at: int = corner[0]
			mesh.surface_set_color(color)
			mesh.surface_set_uv(Vector2(0.5, corner[1]))
			mesh.surface_add_vertex(points[at] + sides[at] * (float(corner[1]) * 2.0 - 1.0))


## O material das fitas (rastros e raios): forte no meio, some nas bordas.
static func ribbon_material() -> StandardMaterial3D:
	if not _materials.has("ribbon"):
		var material := glow_material(Color.WHITE, true).duplicate() as StandardMaterial3D
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.32, 0.5, 0.68, 1.0])
		ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		var texture := GradientTexture2D.new()
		texture.gradient = ramp
		texture.width = 4
		texture.height = 64
		texture.fill_from = Vector2(0.0, 0.0)
		texture.fill_to = Vector2(0.0, 1.0)
		material.albedo_texture = texture
		material.texture_repeat = false
		_materials["ribbon"] = material
	return _materials["ribbon"]


# --- Lua --------------------------------------------------------------------------

const MOON := [Color(0.85, 0.7, 1.4, 0.9), Color(0.45, 0.25, 1.1, 0.55), Color(0.15, 0.08, 0.6, 0.0)]


static func moon_burst(parent: Node, spot: Vector3) -> void:
	var root := holder(parent, spot, 1.3)
	light(root, Color("a48cff"), 1.6, 4.5, 0.45)
	flash(root, Look.SOFT, Color(0.45, 0.25, 1.0, 0.7), 1.3, 0.25)
	flash(root, Look.RING, Color(0.55, 0.32, 1.2, 0.8), 1.9, 0.42)
	particles(root, {"once": true, "look": Look.SPARK, "amount": 22, "life": 0.9, "size": 0.17, "radius": 0.15, "speed": [0.8, 2.8], "damping": 2.0,
		"gravity": Vector3(0.0, 0.8, 0.0), "colors": MOON})


# --- Da floresta ------------------------------------------------------------------

## Folhas que se soltam e descem girando.
static func leaves(parent: Node, spot: Vector3, radius: float, amount: int, pine: bool, burst := 0.6) -> void:
	var root := holder(parent, spot, 3.2)
	var green := Color("3f6b3a") if pine else Color("6b9a3a")
	particles(root, {"once": true, "look": Look.LEAF, "amount": amount, "life": 2.4, "size": 0.13, "radius": radius, "speed": [burst * 0.4, burst * 1.6], "damping": 0.8,
		"explosive": 0.8, "gravity": Vector3(0.0, -1.5, 0.0), "spin": 220.0, "colors": [green.lightened(0.15), green, Color(green.darkened(0.1), 0.0)], "grow": [1.0, 0.9]})


## Lascas de madeira clara e escura, que voam para o lado de `away`.
static func splinters(parent: Node, spot: Vector3, away: Vector3, amount: int) -> void:
	var root := holder(parent, spot, 1.2)
	for tint: Color in [Color("e2bd86"), Color("8a5a32")]:
		var node := particles(root, {"once": true, "amount": maxi(amount / 2, 1), "life": 0.75, "radius": 0.05, "direction": away + Vector3.UP * 0.7, "spread": 38.0,
			"speed": [1.6, 3.6], "gravity": Vector3(0.0, -9.0, 0.0), "colors": [tint, tint], "grow": [1.0, 0.7], "spin": 600.0})
		var chip := BoxMesh.new()
		chip.size = Vector3(0.022, 0.01, 0.055)
		chip.material = LowPoly.material(false)
		node.mesh = chip
