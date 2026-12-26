class_name WildRiver
extends Node3D
## O rio a leste da floresta: o leito cavado no chão (com o mesmo material do
## terreno do vilarejo), a água (river_water.gdshader), a ponte de madeira que
## leva à outra margem, o trapiche de pesca e as pedras da margem. O traçado vem de
## WildsMap.river_x. É o Village quem o cria, porque o chão dele tem de deixar
## o buraco (hole).

const WATER_SHADER := preload("res://scripts/wilds/river_water.gdshader")
const WATER_LEVEL := -0.34
const DEPTH := 1.3
const STEP := 1.5
## O perfil de uma margem: [distância do meio menos RIVER_HALF, altura].
const PROFILE := [[0.55, 0.0], [0.2, -0.16], [-0.15, -0.5], [-1.0, -0.95], [-RIVER_HALF_SPAN, -DEPTH]]
const RIVER_HALF_SPAN := WildsMap.RIVER_HALF

var room_width: float
var span: Rect2


## `p_span` é o buraco do chão que o rio preenche (veja hole).
func _init(p_room_width: float, p_span: Rect2, terrain: Material) -> void:
	name = "River"
	room_width = p_room_width
	span = p_span
	_build_bed(terrain)
	_build_water()
	_build_bridge()
	_build_dock()
	_build_rocks()


## O retângulo do chão que fica por conta do rio, entre z0 e z1.
static func hole(p_room_width: float, z0: float, z1: float) -> Rect2:
	var west := WildsMap.west_edge(p_room_width) + WildsMap.RIVER_X - 3.4 - WildsMap.RIVER_HALF - 1.0
	return Rect2(Vector2(west, z0), Vector2((3.4 + WildsMap.RIVER_HALF + 1.0) * 2.0, z1 - z0))


func _build_bed(terrain: Material) -> void:
	var rows := ceili(span.size.y / STEP)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := PROFILE.size() * 2 + 1
	for row in range(rows + 1):
		var z := span.position.y + span.size.y * float(row) / float(rows)
		var middle := WildsMap.river_x(room_width, z)
		var line: Array[Vector3] = [Vector3(span.position.x, 0.0, z)]
		for stop: Array in PROFILE:
			line.append(Vector3(middle - WildsMap.RIVER_HALF - float(stop[0]), float(stop[1]), z))
		for index in range(PROFILE.size() - 2, -1, -1):
			var stop: Array = PROFILE[index]
			line.append(Vector3(middle + WildsMap.RIVER_HALF + float(stop[0]), float(stop[1]), z))
		line.append(Vector3(span.end.x, 0.0, z))
		for point in line:
			surface.set_uv(Vector2(point.x, point.z))
			surface.add_vertex(point + Vector3(0.0, -0.01, 0.0))
	for row in range(rows):
		for column in range(columns - 1):
			var a := row * columns + column
			var b := a + 1
			var c := a + columns
			for index in [a, b, c, b, c + 1, c]:
				surface.add_index(index)
	surface.generate_normals()
	surface.generate_tangents()
	var bed := MeshInstance3D.new()
	bed.name = "Bed"
	bed.mesh = surface.commit()
	bed.material_override = terrain
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bed)


func _build_water() -> void:
	var rows := ceili(span.size.y / STEP)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rows + 1):
		var z := span.position.y + span.size.y * float(row) / float(rows)
		for side in [0.0, 1.0]:
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(side, z))
			surface.add_vertex(Vector3(WildsMap.river_x(room_width, z) + (side * 2.0 - 1.0) * (WildsMap.RIVER_HALF + 0.05), WATER_LEVEL, z))
	for row in range(rows):
		var a := row * 2
		for index in [a, a + 1, a + 2, a + 1, a + 3, a + 2]:
			surface.add_index(index)
	var material := ShaderMaterial.new()
	material.shader = WATER_SHADER
	material.set_shader_parameter("ripple_noise", VillageKit.noise_texture())
	var water := MeshInstance3D.new()
	water.name = "Water"
	water.mesh = surface.commit()
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


## A ponte: tábuas de lado a lado, vigas embaixo e corrimãos de corda e estaca.
func _build_bridge() -> void:
	var bridge := Node3D.new()
	bridge.name = "Bridge"
	bridge.position = Vector3(WildsMap.river_x(room_width, WildsMap.BRIDGE_Z), 0.0, WildsMap.BRIDGE_Z)
	add_child(bridge)
	var length := (WildsMap.RIVER_HALF + WildsMap.BANK) * 2.0 + 2.2
	_planks(bridge, Vector3(-length * 0.5, 0.0, 0.0), length, WildsMap.BRIDGE_HALF + 0.25)
	var dark := VillageKit.surface_material("wood", Color("7a5a44"))
	for side: float in [-1.0, 1.0]:
		var z := side * (WildsMap.BRIDGE_HALF + 0.15)
		_box(bridge, Vector3(length, 0.18, 0.2), Vector3(0.0, -0.13, z), dark)
		for index in range(5):
			var x := lerpf(-length * 0.5 + 0.15, length * 0.5 - 0.15, float(index) / 4.0)
			var deep := 0.4 if index in [0, 4] else 1.5
			_box(bridge, Vector3(0.14, 1.0 + deep, 0.14), Vector3(x, (1.0 - deep) * 0.5, z), dark)
		_box(bridge, Vector3(length, 0.08, 0.1), Vector3(0.0, 0.95, z), dark)
		_box(bridge, Vector3(length, 0.06, 0.06), Vector3(0.0, 0.5, z), dark)


## O trapiche: uma plataforma curta sobre a água, com estacas, um banquinho,
## um caixote e um lampião.
func _build_dock() -> void:
	var end := WildsMap.dock_end(room_width)
	var dock := Node3D.new()
	dock.name = "Dock"
	dock.position = Vector3(end.x - WildsMap.DOCK_LENGTH - 0.8, 0.0, end.z)
	add_child(dock)
	var length := WildsMap.DOCK_LENGTH + 1.1
	_planks(dock, Vector3.ZERO, length, WildsMap.DOCK_HALF + 0.2)
	var dark := VillageKit.surface_material("wood", Color("7a5a44"))
	for side: float in [-1.0, 1.0]:
		var z := side * (WildsMap.DOCK_HALF + 0.12)
		_box(dock, Vector3(length, 0.14, 0.14), Vector3(length * 0.5, -0.12, z), dark)
		for x: float in [1.4, length - 0.1]:
			_box(dock, Vector3(0.16, 2.1, 0.16), Vector3(x, -0.6, z), dark)
	VillageKit.place(dock, VillageKit.village("Prop_Crate"), Vector3(-0.5, 0.0, 1.5), 0.4, 0.6)
	var barrel := DungeonTavern._load("barrel_small")
	barrel.position = Vector3(-0.6, 0.0, -1.5)
	barrel.scale = Vector3.ONE * 0.5
	dock.add_child(barrel)
	var post := Vector3(length - 0.1, 0.0, -WildsMap.DOCK_HALF - 0.12)
	_box(dock, Vector3(0.09, 1.9, 0.09), post + Vector3(0.0, 0.95, 0.0), dark)
	_box(dock, Vector3(0.24, 0.3, 0.24), post + Vector3(0.0, 1.95, 0.0), _glow())
	var light := OmniLight3D.new()
	light.position = post + Vector3(-0.3, 1.8, 0.3)
	light.light_color = Village.LAMP_COLOR
	light.light_energy = 1.4
	light.omni_range = 6.0
	dock.add_child(light)
	LightFlicker.add(light, 0.08, 0.015)


func _planks(parent: Node3D, from: Vector3, length: float, half: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var tones := [Color("b0906c"), Color("a08060"), Color("947556")]
	var count := ceili(length / 0.34)
	for index in range(count):
		var plank := _box(parent, Vector3(length / float(count) - 0.025, 0.07, (half + rng.randf_range(-0.05, 0.08)) * 2.0),
				from + Vector3((float(index) + 0.5) * length / float(count), -0.02 + rng.randf_range(-0.008, 0.008), rng.randf_range(-0.03, 0.03)), VillageKit.surface_material("wood", tones[rng.randi_range(0, 2)]))
		plank.rotation.y = rng.randf_range(-0.015, 0.015)


## Pedras e tufos altos ao longo das margens, fora da ponte e do trapiche.
func _build_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var rocks: Array = [[] as Array[Transform3D], [] as Array[Transform3D], [] as Array[Transform3D]]
	var reeds: Array[Transform3D] = []
	var z := span.position.y
	while z < span.end.y:
		z += rng.randf_range(0.5, 1.3)
		if absf(z - WildsMap.BRIDGE_Z) < 2.4 or absf(z - WildsMap.DOCK_Z) < 2.0:
			continue
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var x := WildsMap.river_x(room_width, z) + side * (WildsMap.RIVER_HALF + rng.randf_range(-0.35, 0.35))
		var yaw := Basis(Vector3.UP, rng.randf() * TAU)
		if rng.randf() < 0.42:
			(rocks[rng.randi_range(0, 2)] as Array[Transform3D]).append(Transform3D(yaw.scaled(Vector3.ONE * rng.randf_range(0.12, 0.34)), Vector3(x, -0.4, z)))
		else:
			reeds.append(Transform3D(yaw.scaled(Vector3(0.3, rng.randf_range(0.4, 0.65), 0.3)), Vector3(x + side * 0.25, -0.12, z)))
	var stone := VillageKit.rock_material(0.0, Color("a8a49c"))
	for index in range(3):
		VillageKit.scatter(self, "Rock_Medium_%d" % (index + 1), rocks[index], false, 0.0, stone)
	VillageKit.scatter(self, "Grass_Wispy_Tall", reeds, false, 45.0)


static func _glow() -> StandardMaterial3D:
	var material := CaveDressing.plain(Village.LAMP_COLOR, 0.4)
	material.emission_enabled = true
	material.emission = Village.LAMP_COLOR
	material.emission_energy_multiplier = 2.4
	return material


func _box(parent: Node3D, size: Vector3, spot: Vector3, material: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = box
	piece.material_override = material
	piece.position = spot
	parent.add_child(piece)
	return piece
