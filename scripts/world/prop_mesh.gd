class_name PropMesh
extends RefCounted
## Junta caixas, peças torneadas e placas numa malha só, com a cor em cada vértice
## (PaintedMaterials.trinket): uma placa de loja ou um vaso inteiro custa um desenho.
## O alfa da cor é o acabamento: 1 fosco, 0,5 metal, 0 aceso.

const MATTE := 1.0
const METAL := 0.5
const GLOW := 0.0

static var _ready_meshes := {}

var _tool := SurfaceTool.new()
var _rng := RandomNumberGenerator.new()
## Tudo o que se põe entra por esta transformação.
var at := Transform3D.IDENTITY


func _init(seed_value := 1) -> void:
	_rng.seed = seed_value
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func commit(material: Material = null) -> ArrayMesh:
	var mesh := _tool.commit()
	mesh.surface_set_material(0, material if material != null else PaintedMaterials.trinket())
	return mesh


## A malha `key`, montada uma vez por `build` (que recebe a PropMesh).
static func cached(key: String, build: Callable, material: Material = null) -> ArrayMesh:
	if not _ready_meshes.has(key):
		var shape := PropMesh.new(hash(key))
		build.call(shape)
		_ready_meshes[key] = shape.commit(material)
	return _ready_meshes[key]


## Põe a malha na cena; some a `reach` metros (0 = nunca).
static func show(parent: Node3D, mesh: Mesh, spot := Vector3.ZERO, yaw := 0.0, shadows := true, reach := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = spot
	node.rotation.y = yaw
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = reach
	parent.add_child(node)
	return node


func vary(color: Color, amount: float) -> Color:
	var shade := _rng.randf_range(-amount, amount)
	return color.lightened(shade) if shade > 0.0 else color.darkened(-shade)


## Uma caixa com as quinas cortadas, como peça feita à mão.
func box(size: Vector3, spot: Vector3, color: Color, finish := MATTE, turn := Basis.IDENTITY, bevel := 0.012) -> void:
	var half := size * 0.5
	var cut := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.6)
	var paint := Color(vary(color, 0.07), finish)
	var place := Transform3D(turn, spot)
	var corner := func(x: float, y: float, z: float, axis: int) -> Vector3:
		var point := Vector3(x, y, z) * (half - Vector3.ONE * cut)
		point[axis] = Vector3(x, y, z)[axis] * half[axis]
		return point
	for axis in range(3):
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side: float in [-1.0, 1.0]:
			var face: Array[Vector3] = []
			for pair: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var sign_of := Vector3.ZERO
				sign_of[axis] = side
				sign_of[u] = pair.x
				sign_of[v] = pair.y
				face.append(corner.call(sign_of.x, sign_of.y, sign_of.z, axis))
			_fan(place, face, paint)
			# As quinas deste eixo, mais claras.
			for other: float in [-1.0, 1.0]:
				var edge: Array[Vector3] = []
				for step: Array in [[-1.0, u], [1.0, u], [1.0, v], [-1.0, v]]:
					var sign_at := Vector3.ZERO
					sign_at[axis] = step[0]
					sign_at[u] = side
					sign_at[v] = other
					edge.append(corner.call(sign_at.x, sign_at.y, sign_at.z, step[1]))
				_fan(place, edge, Color(paint.lightened(0.14), finish))
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				_fan(place, [corner.call(x, y, z, 0), corner.call(x, y, z, 1), corner.call(x, y, z, 2)] as Array[Vector3], Color(paint.lightened(0.14), finish))


func _fan(place: Transform3D, points: Array[Vector3], color: Color) -> void:
	for index in range(1, points.size() - 1):
		triangle(place * points[0], place * points[index], place * points[index + 1], place.origin, color)


## Um triângulo virado para longe de `inside`.
func triangle(a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	LowPoly.face(_tool, at * a, at * b, at * c, at * inside, color)


## Uma peça torneada em volta de y: `profile` são os pontos (raio, altura) de baixo para cima.
func lathe(profile: PackedVector2Array, spot: Vector3, color: Color, finish := MATTE, sides := 10, turn := Basis.IDENTITY) -> void:
	var place := Transform3D(turn, spot)
	for index in range(profile.size() - 1):
		var low := profile[index]
		var high := profile[index + 1]
		var paint := Color(vary(color, 0.05), finish)
		var slope := Vector2(high.y - low.y, low.x - high.x).normalized()
		for side in range(sides):
			var a := Vector2.from_angle(TAU * side / sides)
			var b := Vector2.from_angle(TAU * (side + 1) / sides)
			var points := [Vector3(a.x * low.x, low.y, a.y * low.x), Vector3(b.x * low.x, low.y, b.y * low.x), Vector3(b.x * high.x, high.y, b.y * high.x), Vector3(a.x * high.x, high.y, a.y * high.x)]
			var normals := [Vector3(a.x * slope.x, slope.y, a.y * slope.x), Vector3(b.x * slope.x, slope.y, b.y * slope.x)]
			for corner: Array in [[0, 0], [1, 1], [2, 1], [0, 0], [2, 1], [3, 0]]:
				_tool.set_color(paint)
				_tool.set_normal((at.basis * place.basis * (normals[corner[1]] as Vector3)).normalized())
				_tool.add_vertex(at * (place * (points[corner[0]] as Vector3)))


## Uma bola em facetas, achatada por `size`.
func ball(size: Vector3, spot: Vector3, color: Color, finish := MATTE, sides := 7) -> void:
	var profile := PackedVector2Array()
	for index in range(5):
		var angle := lerpf(-PI * 0.5, PI * 0.5, index / 4.0)
		profile.append(Vector2(maxf(cos(angle), 0.001), sin(angle)))
	lathe(profile, spot, color, finish, sides, Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(size))


## Uma vareta de `from` a `to`.
func rod(from: Vector3, to: Vector3, radius: float, color: Color, finish := MATTE, sides := 6) -> void:
	var along := (to - from).normalized()
	var across := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	lathe(PackedVector2Array([Vector2(0.0001, 0.0), Vector2(radius, 0.0), Vector2(radius, from.distance_to(to)), Vector2(0.0001, from.distance_to(to))]),
		from, color, finish, sides, Basis(across, along, across.cross(along)))
