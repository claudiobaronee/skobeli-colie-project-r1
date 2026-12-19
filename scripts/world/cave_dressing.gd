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
