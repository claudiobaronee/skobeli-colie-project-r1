class_name FloorMess
extends Node3D
## Sujeira no chão do salão: migalhas que um grupo deixa ao sair ou uma
## poça de cerveja derramada. Perto de uma mesa, deixa o grupo impaciente e
## corta a gorjeta; a poça ainda deixa o garçom mais lento. Some quando o
## garçom esfrega por SCRUB_TIME.

enum Kind { CRUMBS, SPILL }

const SCRUB_TIME := 0.8
## Até onde a sujeira incomoda quem está sentado à mesa.
const TABLE_REACH := 2.2
## Até onde o garçom anda devagar em cima da poça.
const SLIP_RADIUS := 0.55
## Cores claras, para a sujeira se destacar do piso escuro.
const SPILL_COLOR := Color(1.0, 0.72, 0.1, 0.92)
const CRUMB_COLOR := Color("f3d9a0")

var kind: Kind
var _material: StandardMaterial3D


## Cria a sujeira em spot (coordenadas globais, no chão) como filha de parent.
static func spawn(parent: Node3D, spot: Vector3, p_kind: Kind) -> FloorMess:
	var mess := FloorMess.new()
	mess.kind = p_kind
	mess.name = "Spill" if p_kind == Kind.SPILL else "Crumbs"
	parent.add_child(mess)
	mess.global_position = Vector3(spot.x, 0.0, spot.z)
	mess.rotation.y = randf() * TAU
	return mess


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if kind == Kind.SPILL:
		_material.albedo_color = SPILL_COLOR
		_material.roughness = 0.15
		_material.metallic_specular = 0.9
		# Uma mancha maior e duas gotas em volta, rentes ao chão.
		for blob in [[Vector3.ZERO, 0.45], [Vector3(0.42, 0.0, 0.18), 0.16], [Vector3(-0.3, 0.0, -0.34), 0.12]]:
			_add_disc(blob[0], blob[1])
	else:
		_material.albedo_color = CRUMB_COLOR
		_material.roughness = 1.0
		var crumb := BoxMesh.new()
		crumb.size = Vector3.ONE * 0.06
		crumb.material = _material
		for index in range(14):
			var bit := MeshInstance3D.new()
			bit.mesh = crumb
			bit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var angle := randf() * TAU
			var distance := sqrt(randf()) * 0.45
			bit.position = Vector3(cos(angle) * distance, 0.03, sin(angle) * distance)
			bit.rotation = Vector3(randf(), randf(), randf()) * PI
			bit.scale = Vector3.ONE * randf_range(0.6, 1.3)
			add_child(bit)
	# Aparece com um pulinho.
	scale = Vector3.ONE * 0.3
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _add_disc(offset: Vector3, radius: float) -> void:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.02
	mesh.radial_segments = 16
	mesh.material = _material
	disc.mesh = mesh
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.position = offset + Vector3(0.0, 0.035, 0.0)
	disc.scale = Vector3(1.0, 1.0, randf_range(0.7, 1.0))
	add_child(disc)


func ground_distance_to(point: Vector3) -> float:
	return Vector2(global_position.x, global_position.z).distance_to(Vector2(point.x, point.z))


## Mostra quanto falta enquanto o garçom esfrega: a sujeira vai sumindo.
func show_scrub_progress(fraction: float) -> void:
	_material.albedo_color.a = (SPILL_COLOR.a if kind == Kind.SPILL else 1.0) * (1.0 - 0.7 * fraction)


## Limpa: encolhe e some.
func wipe() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(1.2, 1.0, 1.2) * 0.01, 0.2)
	tween.tween_callback(queue_free)
