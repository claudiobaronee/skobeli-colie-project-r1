class_name LowPoly
extends RefCounted
## Formas em facetas feitas em código, no estilo dos modelos KayKit, para as
## ferramentas (ToolModels) e as mãos (FirstPersonHand). Cada peça é uma fila
## de seções (anéis de pontos) ligadas umas às outras (loft), com a cor pintada
## em cada face.

## As malhas prontas, por chave: cada uma é montada só uma vez.
static var _meshes: Dictionary = {}
static var _metal: StandardMaterial3D
static var _matte: StandardMaterial3D


static func model(node_name: String, key: String, build: Callable) -> Node3D:
	if not _meshes.has(key):
		var metal := SurfaceTool.new()
		var matte := SurfaceTool.new()
		metal.begin(Mesh.PRIMITIVE_TRIANGLES)
		matte.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4242
		build.call(metal, matte, rng)
		metal.set_material(material(true))
		matte.set_material(material(false))
		_meshes[key] = matte.commit(metal.commit())
	var root := Node3D.new()
	root.name = node_name
	var piece := MeshInstance3D.new()
	piece.mesh = _meshes[key]
	root.add_child(piece)
	return root


static func material(shiny: bool) -> StandardMaterial3D:
	if _metal == null:
		_metal = StandardMaterial3D.new()
		_metal.vertex_color_use_as_albedo = true
		_metal.vertex_color_is_srgb = true
		# Pouco metálico: sem reflexos no ambiente, metal demais fica preto.
		_metal.metallic = 0.3
		_metal.roughness = 0.32
		_metal.metallic_specular = 0.8
		_matte = StandardMaterial3D.new()
		_matte.vertex_color_use_as_albedo = true
		_matte.vertex_color_is_srgb = true
		_matte.roughness = 0.85
	return _metal if shiny else _matte


# --- Formas ---------------------------------------------------------------------

static func section(center: Vector3, across: Vector3, side: Vector3, outline: PackedVector2Array) -> Dictionary:
	var points: PackedVector3Array = []
	for point in outline:
		points.append(center + across * point.x + side * point.y)
	return {"center": center, "points": points}


static func ring(sides: int, across: float, side := -1.0) -> PackedVector2Array:
	var depth := side if side >= 0.0 else across
	var outline: PackedVector2Array = []
	for index in range(sides):
		var angle := TAU * (float(index) + 0.5) / float(sides)
		outline.append(Vector2(cos(angle) * across, sin(angle) * depth))
	return outline


## Liga as seções numa peça fechada. `colors` são as cores em volta do anel (se
## repetem), `spread` quanto cada face clareia ou escurece ao acaso, `stain` uma
## mancha em algumas faces e `tints` a cor por seção no lugar de `colors`.
static func loft(tool: SurfaceTool, rng: RandomNumberGenerator, sections: Array[Dictionary], colors: Array[Color], spread: float, stain := Color.TRANSPARENT, tints: Array[Color] = []) -> void:
	for index in range(sections.size() - 1):
		var a: PackedVector3Array = sections[index]["points"]
		var b: PackedVector3Array = sections[index + 1]["points"]
		var inside: Vector3 = ((sections[index]["center"] as Vector3) + (sections[index + 1]["center"] as Vector3)) * 0.5
		for point in range(a.size()):
			var next := (point + 1) % a.size()
			var color := colors[point % colors.size()]
			if not tints.is_empty():
				color = tints[index].lerp(tints[index + 1], 0.5)
			color = vary(rng, color, spread)
			for corners: Array in [[a[point], a[next], b[next]], [a[point], b[next], b[point]]]:
				# A mancha pega meia face, para não virar um xadrez.
				var stained := stain.a > 0.0 and rng.randf() < 0.11
				var paint := color.lerp(stain, rng.randf_range(0.25, 0.6)) if stained else color
				face(tool, corners[0], corners[1], corners[2], inside, paint)
	# As duas tampas.
	for end: Array in [[0, 1], [sections.size() - 1, sections.size() - 2]]:
		var points: PackedVector3Array = sections[end[0]]["points"]
		var center: Vector3 = sections[end[0]]["center"]
		var color := vary(rng, colors[0] if tints.is_empty() else tints[end[0]], spread)
		for point in range(points.size()):
			face(tool, center, points[point], points[(point + 1) % points.size()], sections[end[1]]["center"], color)


static func vary(rng: RandomNumberGenerator, color: Color, amount: float) -> Color:
	var shade := rng.randf_range(-amount, amount)
	return color.lightened(shade) if shade > 0.0 else color.darkened(-shade)


## Um triângulo virado para longe de `inside`.
static func face(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-16:
		return
	normal = normal.normalized()
	var points := [a, c, b]
	if normal.dot((a + b + c) / 3.0 - inside) < 0.0:
		normal = -normal
		points = [a, b, c]
	for point: Vector3 in points:
		tool.set_normal(normal)
		tool.set_color(color)
		tool.add_vertex(point)


## Uma bolinha facetada: pomo, rebite, pedra.
static func knob(tool: SurfaceTool, rng: RandomNumberGenerator, center: Vector3, radius: float, color: Color) -> void:
	var sections: Array[Dictionary] = []
	for angle: float in [-80.0, -40.0, 0.0, 40.0, 80.0]:
		var turn := deg_to_rad(angle)
		sections.append(section(center + Vector3.UP * sin(turn) * radius, Vector3.RIGHT, Vector3.BACK, ring(8, cos(turn) * radius)))
	loft(tool, rng, sections, [color], 0.08)


## Um tubo que passa pelos pontos, com um raio em cada um: dedos, braço.
static func tube(tool: SurfaceTool, rng: RandomNumberGenerator, points: Array[Vector3], radii: Array[float], color: Color, spread := 0.05) -> void:
	var sections: Array[Dictionary] = []
	var across := Vector3.ZERO
	for index in range(points.size()):
		var along := (points[mini(index + 1, points.size() - 1)] - points[maxi(index - 1, 0)]).normalized()
		if across == Vector3.ZERO:
			across = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
		# Leva o eixo da seção anterior, para o tubo não torcer.
		across = (across - along * across.dot(along)).normalized()
		sections.append(section(points[index], across, along.cross(across), ring(8, radii[index])))
	loft(tool, rng, sections, [color], spread)
