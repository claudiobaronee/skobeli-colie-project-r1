class_name CaveDressing
extends RefCounted
## Peças de caverna feitas no código, para a taverna e a masmorra não ficarem
## numa caixa com o teto preto: a abóbada de rocha (uma malha de alturas com
## ruído), estalactites, raios de luz descendo de frestas e poeira no ar.
## Tudo leve para o renderizador Compatibility: sem sombras e poucas luzes.

const SHAFT_SHADER := preload("res://scripts/world/light_shaft.gdshader")
const ROCK_DARK := Color("3c3542")
const ROCK_LIGHT := Color("7a6e7c")


## Material de rocha fosca, colorido pelos vértices.
static func rock_material(cull := BaseMaterial3D.CULL_DISABLED) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color.WHITE
	material.roughness = 1.0
	material.metallic_specular = 0.2
	material.cull_mode = cull
	return material


## Uma superfície de alturas sobre a área [from, to] do chão, em passos de
## `step` metros. `height` recebe (x, z) e devolve a altura; `facing_down`
## escolhe se a face de frente (e a normal) olha para baixo (teto) ou para
## cima (chão de rocha por cima das paredes).
static func height_field(from: Vector2, to: Vector2, step: float, height: Callable, noise: FastNoiseLite, facing_down: bool) -> ArrayMesh:
	var columns := int(ceil((to.x - from.x) / step)) + 1
	var rows := int(ceil((to.y - from.y) / step)) + 1
	var points: Array[Vector3] = []
	for row in range(rows):
		for column in range(columns):
			var x := from.x + column * step
			var z := from.y + row * step
			points.append(Vector3(x, float(height.call(x, z)), z))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rows - 1):
		for column in range(columns - 1):
			var a := row * columns + column
			var quad := [a, a + 1, a + columns + 1, a + columns]
			var triangles := [[quad[0], quad[1], quad[2]], [quad[0], quad[2], quad[3]]]
			for triangle in triangles:
				# Godot desenha a face cuja volta é horária vista de frente.
				var order: Array = [triangle[0], triangle[2], triangle[1]] if facing_down else triangle
				for index in order:
					var point: Vector3 = points[index]
					surface.set_color(_rock_color(noise, point))
					surface.set_normal(_normal(points, columns, rows, index, facing_down))
					surface.add_vertex(point)
	return surface.commit()


static func _rock_color(noise: FastNoiseLite, point: Vector3) -> Color:
	var shade := clampf(noise.get_noise_2d(point.x * 3.0, point.z * 3.0) * 0.5 + 0.5, 0.0, 1.0)
	return ROCK_DARK.lerp(ROCK_LIGHT, shade * 0.8)


static func _normal(points: Array[Vector3], columns: int, rows: int, index: int, facing_down: bool) -> Vector3:
	var row := index / columns
	var column := index % columns
	var left: Vector3 = points[row * columns + maxi(column - 1, 0)]
	var right: Vector3 = points[row * columns + mini(column + 1, columns - 1)]
	var back: Vector3 = points[maxi(row - 1, 0) * columns + column]
	var front: Vector3 = points[mini(row + 1, rows - 1) * columns + column]
	var dx := (right.y - left.y) / maxf(right.x - left.x, 0.001)
	var dz := (front.y - back.y) / maxf(front.z - back.z, 0.001)
	var up := Vector3(-dx, 1.0, -dz).normalized()
	return -up if facing_down else up


static func noise(seed_value: int, frequency := 0.12) -> FastNoiseLite:
	var result := FastNoiseLite.new()
	result.seed = seed_value
	result.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	result.frequency = frequency
	result.fractal_octaves = 3
	return result


## Uma estalactite: um cone de rocha pendurado em `top`, apontando para baixo.
static func stalactite(parent: Node3D, top: Vector3, length: float, radius: float, material: Material) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = radius
	cone.bottom_radius = 0.0
	cone.height = length
	cone.radial_segments = 6
	cone.rings = 1
	var instance := MeshInstance3D.new()
	instance.mesh = cone
	instance.material_override = material
	instance.position = top - Vector3(0.0, length * 0.5 - 0.1, 0.0)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


## Material das estalactites: a mesma rocha, numa cor só.
static func stalactite_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = ROCK_DARK.lerp(ROCK_LIGHT, 0.45)
	material.roughness = 1.0
	return material


## Um raio de luz de `top` até o chão, com uma luz fraca em cima do chão e
## poeira girando dentro dele.
static func light_shaft(parent: Node3D, top: Vector3, color := Color("8fa8ff")) -> void:
	var length := top.y
	var cone := CylinderMesh.new()
	cone.top_radius = 0.45
	cone.bottom_radius = 1.5
	cone.height = 1.0
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 16
	var material := ShaderMaterial.new()
	material.shader = SHAFT_SHADER
	material.set_shader_parameter("shaft_color", color)
	var instance := MeshInstance3D.new()
	instance.name = "LightShaft"
	instance.mesh = cone
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = Vector3(top.x, length * 0.5, top.z)
	instance.scale = Vector3(1.0, length, 1.0)
	parent.add_child(instance)
	var pool := OmniLight3D.new()
	pool.light_color = color
	pool.light_energy = 0.7
	pool.omni_range = 3.0
	pool.position = Vector3(top.x, 0.6, top.z)
	parent.add_child(pool)
	dust(parent, AABB(Vector3(top.x - 1.0, 0.2, top.z - 1.0), Vector3(2.0, minf(length - 0.5, 6.0), 2.0)), 24, color)


## Poeira flutuando devagar numa caixa.
static func dust(parent: Node3D, box: AABB, amount: int, color := Color("ffd9a8")) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = "Dust"
	particles.amount = amount
	particles.lifetime = 9.0
	particles.preprocess = 9.0
	particles.position = box.get_center()
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = box.size * 0.5
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 180.0
	particles.gravity = Vector3(0.0, -0.01, 0.0)
	particles.initial_velocity_min = 0.02
	particles.initial_velocity_max = 0.08
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.2
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.022, 0.022)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(color, 0.35)
	mesh.material = material
	particles.mesh = mesh
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.3, Color(1, 1, 1, 1))
	ramp.add_point(0.7, Color(1, 1, 1, 1))
	particles.color_ramp = ramp
	parent.add_child(particles)
	return particles


## Uma superfície sobre ladrilhos soltos (os do chão, para um teto; os de
## fora, para a rocha por cima das paredes), cada um dividido em
## `subdivisions` × `subdivisions` pedaços. `height` recebe (x, z) no mundo;
## `tile_origin` recebe o ladrilho e devolve o canto de menor x e z dele.
static func tile_surface(tiles: Array, tile_size: float, tile_origin: Callable, height: Callable, rock_noise: FastNoiseLite, facing_down: bool, subdivisions := 2) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := tile_size / subdivisions
	for tile in tiles:
		var origin: Vector2 = tile_origin.call(tile)
		for i in range(subdivisions):
			for j in range(subdivisions):
				var corners: Array[Vector3] = []
				for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
					var x: float = origin.x + (i + corner.x) * step
					var z: float = origin.y + (j + corner.y) * step
					corners.append(Vector3(x, float(height.call(x, z)), z))
				var normal := (corners[1] - corners[0]).cross(corners[3] - corners[0]).normalized()
				# Esse produto aponta para baixo (x para a direita, z para a frente).
				if not facing_down:
					normal = -normal
				for triangle in [[0, 1, 2], [0, 2, 3]]:
					var order: Array = [triangle[0], triangle[2], triangle[1]] if facing_down else triangle
					for index in order:
						var point: Vector3 = corners[index]
						surface.set_color(_rock_color(rock_noise, point))
						surface.set_normal(normal)
						surface.add_vertex(point)
	return surface.commit()


# --- Luz e atmosfera (Forward+) ----------------------------------------------------

## O acabamento de luz da masmorra (o do vilarejo é default_env.tres): tonemap AgX, oclusão de
## ambiente e luz de rebote moderadas, brilho só no que passa do branco (as
## chamas) e uma névoa volumétrica fraca, que faz as tochas e as fendas
## desenharem fachos. No renderizador de compatibilidade isso é ignorado.
static func refine_environment(environment: Environment, fog_color: Color, fog_density: float) -> void:
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 1.15
	environment.ssao_enabled = true
	environment.ssao_radius = 0.9
	environment.ssao_intensity = 1.6
	environment.ssao_power = 1.4
	environment.ssao_detail = 0.6
	environment.ssil_enabled = true
	environment.ssil_radius = 3.0
	environment.ssil_intensity = 0.7
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_strength = 0.9
	environment.glow_bloom = 0.0
	environment.glow_hdr_threshold = 1.15
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	environment.volumetric_fog_enabled = true
	environment.volumetric_fog_density = fog_density
	environment.volumetric_fog_albedo = fog_color
	environment.volumetric_fog_length = 48.0
	environment.volumetric_fog_detail_spread = 1.6
	environment.volumetric_fog_ambient_inject = 0.15
	environment.volumetric_fog_temporal_reprojection_enabled = true
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.04
	environment.adjustment_saturation = 0.9


## Brasas subindo de uma chama: poucas faíscas laranja que somem no ar.
static func embers(parent: Node3D, spot: Vector3, amount := 6) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = "Embers"
	particles.position = spot
	particles.amount = amount
	particles.lifetime = 1.8
	particles.randomness = 0.6
	particles.preprocess = 2.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.06
	particles.direction = Vector3.UP
	particles.spread = 25.0
	particles.initial_velocity_min = 0.25
	particles.initial_velocity_max = 0.6
	particles.gravity = Vector3(0.0, 0.12, 0.0)
	particles.damping_min = 0.1
	particles.damping_max = 0.3
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.0
	var fade := Gradient.new()
	fade.set_color(0, Color(2.6, 1.3, 0.45, 1.0))
	fade.set_color(1, Color(1.5, 0.4, 0.1, 0.0))
	particles.color_ramp = fade
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.025, 0.025)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	mesh.material = material
	particles.mesh = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(particles)
	return particles


# --- Detalhes postos à mão ---------------------------------------------------------

static var _textures: Dictionary = {}


## Uma mancha irregular (sujeira, umidade, musgo) com borda macia, em branco
## com transparência: a cor vem do modulate do decal.
static func stain_texture(variant := 0) -> Texture2D:
	var key := "stain_%d" % variant
	if _textures.has(key):
		return _textures[key]
	var size := 128
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var blot := FastNoiseLite.new()
	blot.seed = 11 + variant * 7
	blot.frequency = 0.045
	blot.fractal_octaves = 4
	for y in range(size):
		for x in range(size):
			var offset := Vector2(x - size * 0.5, y - size * 0.5) / (size * 0.5)
			var falloff := 1.0 - offset.length()
			var value := falloff * 1.35 + blot.get_noise_2d(x, y) * 0.9 - 0.35
			image.set_pixel(x, y, Color(1, 1, 1, clampf(value, 0.0, 1.0) * 0.85))
	var texture := ImageTexture.create_from_image(image)
	_textures[key] = texture
	return texture


## Um decal de mancha virado para `normal` (para cima no chão, para fora na
## parede), com tamanho, giro e cor.
static func stain(parent: Node3D, spot: Vector3, size: Vector2, color: Color, normal := Vector3.UP, variant := 0, yaw := 0.0) -> Decal:
	var decal := Decal.new()
	decal.texture_albedo = stain_texture(variant)
	decal.modulate = color
	decal.size = Vector3(size.x, 0.6, size.y)
	decal.upper_fade = 0.3
	decal.lower_fade = 0.3
	decal.cull_mask = 1
	parent.add_child(decal)
	decal.position = spot
	if normal.is_equal_approx(Vector3.UP):
		decal.rotation.y = yaw
	else:
		# O decal projeta ao longo do seu -Y: o Y dele aponta para fora da parede.
		var up := normal.normalized()
		var side := Vector3.UP.cross(up).normalized()
		decal.basis = Basis(side, up, side.cross(up))
	return decal


## Uma teia de aranha (raios e voltas tortas) para os cantos altos.
static func cobweb_texture() -> Texture2D:
	if _textures.has("web"):
		return _textures["web"]
	var size := 256
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var spokes: Array[float] = []
	for i in range(9):
		spokes.append(PI * 0.5 * float(i) / 8.0 + rng.randf_range(-0.05, 0.05))
	var thread := Color(0.92, 0.92, 0.9, 0.55)
	for angle in spokes:
		_draw_line(image, Vector2.ZERO, Vector2(cos(angle), sin(angle)) * size * 1.0, thread)
	var radius := 22.0
	while radius < size * 0.95:
		for i in range(spokes.size() - 1):
			var sag := radius * 0.08
			var a := Vector2(cos(spokes[i]), sin(spokes[i])) * radius
			var b := Vector2(cos(spokes[i + 1]), sin(spokes[i + 1])) * (radius + rng.randf_range(-4.0, 4.0))
			var middle := (a + b) * 0.5 - (a + b).normalized() * sag
			_draw_line(image, a, middle, thread)
			_draw_line(image, middle, b, thread)
		radius += rng.randf_range(16.0, 26.0)
	var texture := ImageTexture.create_from_image(image)
	_textures["web"] = texture
	return texture


static func _draw_line(image: Image, from: Vector2, to: Vector2, color: Color) -> void:
	var steps := int(from.distance_to(to)) + 1
	for i in range(steps + 1):
		var point := from.lerp(to, float(i) / steps)
		var x := int(point.x)
		var y := int(point.y)
		if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
			image.set_pixel(x, y, color)


## Uma teia num canto: o quadrado sai do canto (`corner`) para dentro, na
## direção de `inward` (no chão, sem altura) e para baixo.
static func cobweb(parent: Node3D, corner: Vector3, inward: Vector3, size := 0.9) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	var material := StandardMaterial3D.new()
	material.albedo_texture = cobweb_texture()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.75, 0.74, 0.72, 0.8)
	mesh.material = material
	var web := MeshInstance3D.new()
	web.mesh = mesh
	web.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(web)
	# O centro da teia (o canto de cima-esquerda da textura) fica no canto da
	# sala; a teia sai para dentro da sala e para baixo, num plano vertical na
	# diagonal do canto.
	var flat := Vector3(inward.x, 0.0, inward.z).normalized()
	var normal := flat.cross(Vector3.UP).normalized()
	web.basis = Basis(flat, Vector3.UP, normal)
	web.position = corner + flat * size * 0.5 - Vector3.UP * size * 0.5
	return web


## Material simples de cor (pedra, osso, tecido, metal).
static func plain(color: Color, roughness := 0.85, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


static func _piece(parent: Node3D, mesh: Mesh, material: Material, spot: Vector3, rotation := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = spot
	instance.rotation = rotation
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## Um tapete gasto de listras, quase colado no chão.
static func rug(parent: Node3D, spot: Vector3, size: Vector2, yaw: float, base: Color, stripe: Color) -> MeshInstance3D:
	var key := "rug_%s_%s" % [base.to_html(), stripe.to_html()]
	if not _textures.has(key):
		var image := Image.create(64, 96, false, Image.FORMAT_RGBA8)
		var wear := FastNoiseLite.new()
		wear.frequency = 0.08
		for y in range(96):
			for x in range(64):
				var color := base
				if (y > 8 and y < 13) or (y > 83 and y < 88) or (x > 5 and x < 8) or (x > 56 and x < 59):
					color = stripe
				elif (y / 6) % 4 == 0 and y > 16 and y < 80 and x > 12 and x < 52:
					color = base.lerp(stripe, 0.45)
				color = color.darkened(clampf(wear.get_noise_2d(x, y) * 0.35 + 0.05, 0.0, 0.3))
				if x < 2 or x > 61:
					color.a = 0.0
				image.set_pixel(x, y, color)
		_textures[key] = ImageTexture.create_from_image(image)
	var material := PaintedMaterials.rug(_textures[key])
	var mesh := PlaneMesh.new()
	mesh.size = size
	return _piece(parent, mesh, material, spot + Vector3(0.0, 0.012, 0.0), Vector3(0.0, yaw, 0.0), false)


## Um saco de pano cheio (uma esfera achatada e torta).
static func sack(parent: Node3D, spot: Vector3, yaw: float, size := 1.0) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.28 * size
	mesh.height = 0.62 * size
	mesh.radial_segments = 10
	mesh.rings = 6
	var bag := _piece(parent, mesh, plain(Color("9c8363"), 1.0), spot + Vector3(0.0, 0.26 * size, 0.0), Vector3(0.12, yaw, 0.08))
	bag.scale = Vector3(1.0, 0.9, 0.85)
	var neck := CylinderMesh.new()
	neck.top_radius = 0.05 * size
	neck.bottom_radius = 0.09 * size
	neck.height = 0.14 * size
	neck.radial_segments = 8
	_piece(bag, neck, plain(Color("8a7253"), 1.0), Vector3(0.0, 0.33 * size, 0.0))
	return bag


## Uma garrafa de vidro escuro ou uma caneca, para prateleiras e balcões.
static func bottle(parent: Node3D, spot: Vector3, color: Color, height := 0.28) -> void:
	var glass := plain(color, 0.15, 0.0)
	var body := CylinderMesh.new()
	body.top_radius = 0.045
	body.bottom_radius = 0.05
	body.height = height * 0.65
	body.radial_segments = 10
	_piece(parent, body, glass, spot + Vector3(0.0, height * 0.325, 0.0))
	var neck := CylinderMesh.new()
	neck.top_radius = 0.016
	neck.bottom_radius = 0.04
	neck.height = height * 0.35
	neck.radial_segments = 8
	_piece(parent, neck, glass, spot + Vector3(0.0, height * 0.65 + height * 0.175, 0.0))


## Um osso solto (canela) ou uma caveira pequena, para o chão da masmorra.
static func bones(parent: Node3D, spot: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var bone_material := plain(Color("d8cfb8"), 0.9)
	for i in range(rng.randi_range(2, 4)):
		var shaft := CapsuleMesh.new()
		shaft.radius = 0.025
		shaft.height = rng.randf_range(0.22, 0.38)
		shaft.radial_segments = 6
		shaft.rings = 2
		var offset := Vector3(rng.randf_range(-0.25, 0.25), 0.025, rng.randf_range(-0.25, 0.25))
		_piece(parent, shaft, bone_material, spot + offset, Vector3(PI * 0.5, yaw + rng.randf_range(-1.2, 1.2), 0.0), false)
	if rng.randf() < 0.5:
		var skull := SphereMesh.new()
		skull.radius = 0.09
		skull.height = 0.16
		skull.radial_segments = 8
		skull.rings = 5
		_piece(parent, skull, bone_material, spot + Vector3(0.1, 0.075, -0.05), Vector3(0.3, yaw, 0.2))


## Uma corrente pendurada na parede: elos de toro alternando o giro.
static func chain(parent: Node3D, top: Vector3, links: int, face: Vector3) -> void:
	var iron := plain(Color("3a3836"), 0.55, 0.7)
	var link := TorusMesh.new()
	link.inner_radius = 0.028
	link.outer_radius = 0.05
	link.rings = 8
	link.ring_segments = 5
	var yaw := atan2(face.x, face.z)
	for i in range(links):
		var spin := 0.0 if i % 2 == 0 else PI * 0.5
		_piece(parent, link, iron, top + Vector3(0.0, -0.075 * i, 0.0) + face * 0.04, Vector3(PI * 0.5, yaw + spin, 0.0), false)


## Uma poça d'água rasa: um plano escuro e liso que reflete as tochas.
static func puddle(parent: Node3D, spot: Vector3, size: Vector2, yaw: float, variant := 0) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.06, 0.08, 0.1, 0.85)
	material.albedo_texture = stain_texture(variant + 3)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.04
	material.metallic = 0.3
	material.metallic_specular = 0.9
	var mesh := PlaneMesh.new()
	mesh.size = size
	return _piece(parent, mesh, material, spot + Vector3(0.0, 0.015, 0.0), Vector3(0.0, yaw, 0.0), false)


## Um tufo de cogumelos que brilham fraquinho, com uma luz pequena sem sombra.
static func glow_mushrooms(parent: Node3D, spot: Vector3, rng: RandomNumberGenerator, with_light := true) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(rng.randi_range(3, 5)):
		var height := rng.randf_range(0.06, 0.16)
		var offset := Vector3(rng.randf_range(-0.16, 0.16), 0.0, rng.randf_range(-0.16, 0.16))
		mushroom_shape(tool, offset, height, 0.018, rng.randf_range(0.03, 0.055), float(i) * 0.23)
	_piece(parent, tool.commit(), PaintedMaterials.mushroom(Color("4fa89a"), Color("5fe3c6"), 1.5), spot, Vector3.ZERO, false)
	if with_light:
		var light := OmniLight3D.new()
		light.light_color = Color("5fe3c6")
		light.light_energy = 0.7
		light.omni_range = 1.8
		light.position = spot + Vector3(0.0, 0.25, 0.0)
		parent.add_child(light)


## Um cogumelo de `height` metros em `tool`, para o glow_mushroom.gdshader: o pé
## curvo, as lamelas e o chapéu de raio `cap`. `own` (0 a 1) é o sorteio dele.
static func mushroom_shape(tool: SurfaceTool, spot: Vector3, height: float, foot: float, cap: float, own: float) -> void:
	# [raio, altura, parte do COLOR.r], do chão à ponta.
	var rings: Array = [
		[foot * 1.25, 0.0, 0.0], [foot * 0.8, height * 0.35, 0.0], [foot * 0.65, height, 0.0],
		[foot * 0.65, height - cap * 0.05, 0.5], [cap * 0.96, height - cap * 0.16, 0.5],
		[cap * 0.96, height - cap * 0.16, 1.0], [cap, height, 1.0], [cap * 0.86, height + cap * 0.3, 1.0], [cap * 0.55, height + cap * 0.56, 1.0], [0.0, height + cap * 0.68, 1.0],
	]
	var sides := 12
	for part: Vector2i in [Vector2i(0, 2), Vector2i(3, 4), Vector2i(5, 9)]:
		for ring in range(part.x, part.y):
			var low: Array = rings[ring]
			var high: Array = rings[ring + 1]
			var slope := Vector2(high[1] - low[1], low[0] - high[0]).normalized()
			for side in range(sides):
				for corner: Array in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]:
					var level: Array = high if corner[0] == 1 else low
					var way := Vector2.from_angle(TAU * (side + corner[1]) / sides)
					var along := float(ring + corner[0] - part.x) / (part.y - part.x)
					tool.set_color(Color(level[2], own, 0.0))
					tool.set_uv(Vector2(float(side + corner[1]) / sides, 1.0 - along))
					tool.set_normal(Vector3(way.x * slope.x, slope.y, way.y * slope.x))
					tool.add_vertex(spot + Vector3(way.x * float(level[0]), level[1], way.y * float(level[0])))


static var _blobs: Dictionary = {}


## Uma pedra calombuda: uma esfera de raio 1 com a superfície empurrada por
## ruído e colorida pelos vértices, entre `dark` e `light` (use com
## rock_material). A mesma semente dá a mesma pedra, e a malha fica guardada.
static func rock_blob(seed_value: int, dark: Color, light: Color, lumpiness := 0.22) -> ArrayMesh:
	var key := "%d_%s_%s_%.2f" % [seed_value, dark.to_html(), light.to_html(), lumpiness]
	if _blobs.has(key):
		return _blobs[key]
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 22
	sphere.rings = 12
	var arrays := sphere.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var shape := noise(seed_value, 0.9)
	var shade := noise(seed_value + 7, 2.2)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var moved := PackedVector3Array()
	var colors := PackedColorArray()
	for vertex in vertices:
		var push := 1.0 + shape.get_noise_3dv(vertex * 1.6) * lumpiness * 2.0
		moved.append(vertex * push)
		var tone := clampf(shade.get_noise_3dv(vertex * 2.0) * 0.6 + 0.5 + vertex.y * 0.15, 0.0, 1.0)
		colors.append(dark.lerp(light, tone))
	for i in range(0, indices.size(), 3):
		for index in [indices[i], indices[i + 1], indices[i + 2]]:
			surface.set_color(colors[index])
			surface.add_vertex(moved[index])
	# Junta os vértices iguais, para as normais saírem suaves (a textura dá o relevo).
	surface.index()
	surface.generate_normals()
	var mesh := surface.commit()
	_blobs[key] = mesh
	return mesh
