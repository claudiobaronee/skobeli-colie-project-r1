class_name UpgradePreview
extends SubViewportContainer
## A imagem de uma melhoria no baú: um pequeno palco 3D, num mundo só dele,
## com o móvel girando devagar sob uma luz quente. Usa os mesmos modelos do
## salão (KayKit Dungeon), então a mesa do baú é a mesa que vai para o salão.

const SPIN_SPEED := 0.35
## As mesmas medidas do salão (veja _make_table_rig em restaurant_demo.gd).
const CHAIR_SCALE := 0.8
const CHAIR_OFFSET := 1.05

var _pivot: Node3D


static func make(upgrade: UpgradeData, preview_size: Vector2i) -> UpgradePreview:
	return make_of(_build_upgrade.bind(upgrade), preview_size)


## O mesmo palco para qualquer modelo: `build` recebe o nó e o monta ali.
static func make_of(build: Callable, preview_size: Vector2i, zoom := 1.0) -> UpgradePreview:
	var preview := UpgradePreview.new()
	preview.stretch = true
	preview.custom_minimum_size = Vector2(preview_size)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.size = preview_size
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	preview.add_child(viewport)
	preview._build_stage(viewport, build, zoom)
	return preview


func _process(delta: float) -> void:
	if _pivot != null and is_visible_in_tree():
		_pivot.rotation.y += SPIN_SPEED * delta


static func _build_upgrade(parent: Node3D, upgrade: UpgradeData) -> void:
	match upgrade.kind:
		UpgradeData.Kind.TABLE:
			_build_table(parent, upgrade.table_capacity)
		UpgradeData.Kind.KITCHEN:
			_build_stove(parent)
		UpgradeData.Kind.EXPANSION:
			_build_expansion(parent)


func _build_stage(viewport: SubViewport, build: Callable, zoom: float) -> void:
	_pivot = Node3D.new()
	viewport.add_child(_pivot)
	build.call(_pivot)
	_pivot.rotation.y = deg_to_rad(-30.0)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("8a93b8")
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	# Enquadra pelo tamanho do que foi montado.
	var bounds := DungeonTavern.mesh_bounds(_pivot)
	var radius := maxf(bounds.size.length() * 0.5, 0.5)
	var camera := Camera3D.new()
	camera.environment = environment
	camera.fov = 32.0
	var target := Vector3(0.0, bounds.get_center().y * (0.8 if zoom <= 1.0 else 1.0), 0.0)
	var distance := radius / sin(deg_to_rad(camera.fov * 0.5)) * 0.95 / zoom
	var eye := target + Vector3(0.0, sin(deg_to_rad(32.0)), cos(deg_to_rad(32.0))) * distance
	camera.transform = Transform3D(Basis.looking_at(target - eye), eye)
	viewport.add_child(camera)

	var key := DirectionalLight3D.new()
	key.light_color = Color("ffd9a8")
	key.light_energy = 1.3
	key.rotation_degrees = Vector3(-50.0, 35.0, 0.0)
	viewport.add_child(key)
	var rim := OmniLight3D.new()
	rim.light_color = DungeonTavern.CANDLE_COLOR
	rim.light_energy = 1.2
	rim.omni_range = radius * 4.0
	rim.position = Vector3(-radius, radius * 1.2, -radius)
	viewport.add_child(rim)


static func _add(parent: Node3D, piece: String, position: Vector3, model_scale: Vector3, yaw := 0.0) -> Node3D:
	var model := DungeonTavern._load(piece)
	model.position = position
	model.scale = model_scale
	model.rotation.y = yaw
	parent.add_child(model)
	return model


## A mesa com as cadeiras, como no salão.
static func _build_table(parent: Node3D, capacity: int) -> void:
	if capacity >= 4:
		_add(parent, "table_medium_tablecloth", Vector3.ZERO, Vector3(0.65, Table.TOP, 0.65))
	else:
		_add(parent, "table_small", Vector3.ZERO, Vector3(1.0, Table.TOP, 1.0))
	var seats: Array = [[Vector3(0.0, 0.0, -CHAIR_OFFSET), 0.0], [Vector3(0.0, 0.0, CHAIR_OFFSET), PI]]
	if capacity >= 4:
		seats.append([Vector3(-CHAIR_OFFSET, 0.0, 0.0), PI * 0.5])
		seats.append([Vector3(CHAIR_OFFSET, 0.0, 0.0), -PI * 0.5])
	for seat in seats:
		# A cadeira do KayKit olha para -X; um quarto de volta a mais a vira
		# para a mesa.
		_add(parent, "chair", seat[0], Vector3.ONE * CHAIR_SCALE, float(seat[1]) + PI * 0.5)
	_add(parent, "candle_lit" if capacity >= 4 else "candle_thin_lit", Vector3(0.18, Table.TOP, 0.15), Vector3.ONE * 0.45)


## Não há fogão nos modelos: um fogão de tijolos com a boca acesa, chapa de
## ferro, chaminé e um caldeirão em cima.
static func _build_stove(parent: Node3D) -> void:
	var brick := _material(Color("8a4a32"))
	var iron := _material(Color("2b2b30"))
	var ember := _material(Color("ff7a2a"))
	ember.emission_enabled = true
	ember.emission = Color("ff6a1a")
	ember.emission_energy_multiplier = 2.5
	_box(parent, Vector3(1.4, 0.8, 0.9), Vector3(0.0, 0.4, 0.0), brick)
	_box(parent, Vector3(1.5, 0.06, 1.0), Vector3(0.0, 0.83, 0.0), iron)
	_box(parent, Vector3(0.6, 0.32, 0.04), Vector3(-0.25, 0.32, 0.46), iron)
	_box(parent, Vector3(0.5, 0.22, 0.03), Vector3(-0.25, 0.3, 0.475), ember)
	_box(parent, Vector3(0.22, 0.9, 0.22), Vector3(0.5, 1.3, -0.25), iron)
	var pot := MeshInstance3D.new()
	var pot_mesh := CylinderMesh.new()
	pot_mesh.top_radius = 0.24
	pot_mesh.bottom_radius = 0.2
	pot_mesh.height = 0.3
	pot.mesh = pot_mesh
	pot.material_override = iron
	pot.position = Vector3(-0.2, 1.01, 0.0)
	parent.add_child(pot)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ff8a3a")
	glow.light_energy = 1.5
	glow.omni_range = 1.6
	glow.position = Vector3(-0.25, 0.3, 0.8)
	parent.add_child(glow)


## Um pedaço de salão novo: tábuas, a parede antiga derrubada e uma mesinha.
static func _build_expansion(parent: Node3D) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_add(parent, "floor_wood_large" if x > 0.0 and z < 0.0 else "floor_wood_large_dark", Vector3(x, 0.0, z), Vector3.ONE * DungeonTavern.TILE_SCALE)
	_add(parent, "wall_broken", Vector3(0.0, 0.0, -2.0), Vector3(DungeonTavern.TILE_SCALE, DungeonTavern.WALL_HEIGHT_SCALE, DungeonTavern.TILE_SCALE))
	_add(parent, "rubble_half", Vector3(-1.2, 0.0, -1.3), Vector3.ONE * 0.35, 0.6)
	_add(parent, "table_small", Vector3(0.5, 0.0, 0.4), Vector3(1.0, Table.TOP, 1.0))
	_add(parent, "chair", Vector3(0.5, 0.0, 1.45), Vector3.ONE * CHAIR_SCALE, PI + PI * 0.5)
	_add(parent, "candle_thin_lit", Vector3(0.68, Table.TOP, 0.55), Vector3.ONE * 0.45)


static func _box(parent: Node3D, size: Vector3, position: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	mesh_instance.position = position
	parent.add_child(mesh_instance)


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material
