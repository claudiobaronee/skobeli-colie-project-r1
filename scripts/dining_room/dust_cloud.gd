class_name DustCloud
extends Node3D
## Nuvenzinha de poeira de desenho animado: algumas bolinhas que crescem,
## sobem e somem. Marca o lugar de onde um cliente sumiu e se apaga sozinha.

const DURATION := 0.6
const PUFF_COUNT := 7
const RADIUS := 0.28
## Branca e quase opaca; a luz da cena dá volume às bolinhas.
const COLOR := Color(1.0, 1.0, 1.0, 1.0)
## Fração da animação em que a nuvem fica opaca antes de começar a sumir.
const OPAQUE_FRACTION := 0.55


## Cria uma nuvem em spawn_position (coordenadas globais) como filha de pai.
static func spawn(parent: Node3D, spawn_position: Vector3) -> void:
	var cloud := DustCloud.new()
	cloud.name = "DustCloud"
	parent.add_child(cloud)
	cloud.global_position = spawn_position


func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = RADIUS
	mesh.height = RADIUS * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	var tween := create_tween().set_parallel(true)
	for index in range(PUFF_COUNT):
		var material := StandardMaterial3D.new()
		material.roughness = 1.0
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = COLOR
		var puff := MeshInstance3D.new()
		puff.mesh = mesh
		puff.material_override = material
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU * float(index) / float(PUFF_COUNT) + randf_range(-0.3, 0.3)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		puff.position = direction * 0.15 + Vector3(0.0, randf_range(0.25, 0.6), 0.0)
		puff.scale = Vector3.ONE * 0.4
		add_child(puff)
		var target := puff.position + direction * randf_range(0.35, 0.55) + Vector3(0.0, randf_range(0.2, 0.45), 0.0)
		tween.tween_property(puff, "position", target, DURATION).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(puff, "scale", Vector3.ONE * randf_range(1.2, 1.6), DURATION).set_ease(Tween.EASE_OUT)
		tween.tween_property(material, "albedo_color:a", 0.0, DURATION * (1.0 - OPAQUE_FRACTION)).set_delay(DURATION * OPAQUE_FRACTION)
	tween.chain().tween_callback(queue_free)
