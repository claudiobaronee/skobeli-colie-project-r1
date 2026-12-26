class_name PiecePreview
extends SubViewportContainer
## O desenho de uma peça no catálogo de construir: um pequeno palco 3D, num mundo só
## dele, com o modelo girando devagar sob uma luz quente.

const SPIN_SPEED := 0.35

var _pivot: Node3D


## `build` recebe o nó e o monta ali.
static func make_of(build: Callable, preview_size: Vector2i, zoom := 1.0) -> PiecePreview:
	var preview := PiecePreview.new()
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
