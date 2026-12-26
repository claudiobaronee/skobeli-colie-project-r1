class_name Ribbon
extends MeshInstance3D
## O rastro de algo que voa: uma fita que segue o pai, larga perto dele e fina
## na ponta, sempre de frente para a câmera.

var color := Color.WHITE
var width := 0.1
## Quantos segundos de voo ela mostra.
var span := 0.22

var _points: Array[Vector3] = []
var _times: Array[float] = []
var _clock := 0.0


func _init(p_color: Color, p_width: float, p_span := 0.22) -> void:
	name = "Ribbon"
	color = p_color
	width = p_width
	span = p_span
	top_level = true
	mesh = ImmediateMesh.new()
	material_override = SpellFx.ribbon_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_clock += delta
	global_transform = Transform3D.IDENTITY
	_points.push_front((get_parent() as Node3D).global_position)
	_times.push_front(_clock)
	while _times.size() > 1 and _clock - _times.back() > span:
		_times.pop_back()
		_points.pop_back()
	var lines := mesh as ImmediateMesh
	lines.clear_surfaces()
	var camera := get_viewport().get_camera_3d()
	if camera == null or _points.size() < 2:
		return
	lines.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in range(_points.size()):
		var along := _points[maxi(index - 1, 0)] - _points[mini(index + 1, _points.size() - 1)]
		var side := along.cross(camera.global_position - _points[index]).normalized()
		var left := 1.0 - clampf((_clock - _times[index]) / span, 0.0, 1.0)
		var paint := Color(color, color.a * left * left)
		for edge: float in [-0.5, 0.5]:
			lines.surface_set_color(paint)
			lines.surface_set_uv(Vector2(0.5, edge + 0.5))
			lines.surface_add_vertex(_points[index] + side * width * edge * left)
	lines.surface_end()
