class_name RoofShape
extends RefCounted
## O telhado de uma sala de qualquer formato: a altura em cada ponto cresce com a
## distância até a parede de fora mais perto, então um retângulo ganha quatro águas
## e um L ganha o rincão sozinho. Tudo numa grade de STEP metros, com o beiral um
## passo para fora.

const STEP := 0.5
## Quanto sobe por metro.
const SLOPE := 0.72
## Daqui para dentro o telhado fica plano, para um salão enorme não virar uma torre.
const DEEPEST := 6.0
## Metros por repetição da textura das telhas.
const TILE_SIZE := 2.0


## A distância (em metros, pelos quadrados) de cada ponto da grade até o lado de
## fora: Vector2i(ponto) -> metros. O beiral fica em -STEP.
static func distances(cells: Array) -> Dictionary:
	var per_cell := roundi(BuildRules.MODULE / STEP)
	var filled := {}
	for cell: Vector2i in cells:
		for x in range(per_cell):
			for z in range(per_cell):
				filled[cell * per_cell + Vector2i(x, z)] = true
	var level := {}
	var points := {}
	for tile: Vector2i in filled:
		for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			points[tile + corner] = true
	# Camada por camada, de fora para dentro.
	var layer: Array[Vector2i] = []
	for point: Vector2i in points:
		for around: Vector2i in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.UP, -Vector2i.ONE]:
			if not filled.has(point + around):
				level[point] = 0.0
				layer.append(point)
				break
	var depth := 0.0
	while not layer.is_empty():
		depth += STEP
		var next: Array[Vector2i] = []
		for point in layer:
			for dx in range(-1, 2):
				for dz in range(-1, 2):
					var other := point + Vector2i(dx, dz)
					if points.has(other) and not level.has(other):
						level[other] = depth
						next.append(other)
		layer = next
	# O beiral.
	for point: Vector2i in points:
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var other := point + Vector2i(dx, dz)
				if not level.has(other):
					level[other] = -STEP
	return level


static func mesh(cells: Array) -> ArrayMesh:
	var level := distances(cells)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector2i in level:
		var corners: Array[Vector2i] = [point, point + Vector2i.RIGHT, point + Vector2i.ONE, point + Vector2i.DOWN]
		if not corners.all(func(corner: Vector2i) -> bool: return level.has(corner)):
			continue
		var heights: Array[float] = []
		for corner in corners:
			heights.append(float(level[corner]))
		# O espigão e o rincão correm pela diagonal que muda de altura.
		if absf(heights[0] - heights[2]) >= absf(heights[1] - heights[3]):
			_triangle(tool, level, corners[0], corners[1], corners[2])
			_triangle(tool, level, corners[0], corners[2], corners[3])
		else:
			_triangle(tool, level, corners[1], corners[2], corners[3])
			_triangle(tool, level, corners[1], corners[3], corners[0])
	tool.generate_tangents()
	return tool.commit()


static func _spot(level: Dictionary, point: Vector2i) -> Vector3:
	return Vector3(point.x * STEP, minf(float(level[point]), DEEPEST) * SLOPE, point.y * STEP)


static func _triangle(tool: SurfaceTool, level: Dictionary, a: Vector2i, b: Vector2i, c: Vector2i) -> void:
	var spots: Array[Vector3] = [_spot(level, a), _spot(level, b), _spot(level, c)]
	var normal := (spots[2] - spots[0]).cross(spots[1] - spots[0]).normalized()
	# As telhas descem a água: a textura acompanha o lado para onde ela cai.
	var down := Vector2(normal.x, normal.z)
	down = Vector2(0.0, 1.0) if down.length() < 0.01 else down.normalized()
	var across := Vector2(-down.y, down.x)
	var stretch := sqrt(1.0 + SLOPE * SLOPE)
	for spot in spots:
		var flat := Vector2(spot.x, spot.z)
		tool.set_normal(normal)
		tool.set_uv(Vector2(flat.dot(across), flat.dot(down) * stretch) / TILE_SIZE)
		tool.add_vertex(spot)


## As beiradas do beiral, para a tábua da testeira: [de, até] no chão.
static func eaves(cells: Array) -> Array[Array]:
	var list: Array[Array] = []
	var filled := {}
	for cell: Vector2i in cells:
		filled[cell] = true
	for cell: Vector2i in cells:
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			if filled.has(cell + step):
				continue
			var out := Vector2(step)
			var side := Vector2(-out.y, out.x)
			var middle := (Vector2(cell) + Vector2.ONE * 0.5 + out * 0.5) * BuildRules.MODULE + out * STEP
			var ends: Array[Vector2] = []
			for sign_value: float in [-1.0, 1.0]:
				var beside := Vector2i(side * sign_value)
				var reach := 1.0
				if filled.has(cell + beside + step):
					# Canto para dentro: a testeira para no beiral do vizinho.
					reach -= STEP
				elif not filled.has(cell + beside):
					reach += STEP
				ends.append(middle + side * sign_value * reach)
			list.append([ends[0], ends[1]])
	return list
