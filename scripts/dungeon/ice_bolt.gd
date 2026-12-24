class_name IceBolt
extends Node3D
## A bola de gelo do mago esqueleto: voa reto e devagar, à altura do peito, e
## tira vida do explorador se o alcança. Dá para desviar com o dash (que deixa
## intocável) ou segurar no escudo de frente. Some ao bater na parede ou
## depois de LIFETIME segundos.
##
## A flecha do ranger é o mesmo tiro com outra cara: voa bem mais rápido
## (ARROW_SPEED), é uma haste com ponta e penas e não tem luz.

const SPEED := 6.0
const ARROW_SPEED := 14.0
const LIFETIME := 4.0
const HIT_RADIUS := 0.6
const HEIGHT := 1.0

var direction := Vector3.FORWARD
var damage := 1
var target: Explorer
var layout: DungeonLayout
## Flecha (do ranger) em vez de bola de gelo.
var arrow := false
var speed := SPEED
## A cor da bola (a dos cultistas é vermelha).
var color := Color("7fd0ff")
## Diz se um ponto está dentro de algo que segura o tiro (as estantes caídas).
var blocked: Callable
var _age := 0.0


static func make(from: Vector3, p_direction: Vector3, p_damage: int, p_target: Explorer, p_layout: DungeonLayout, p_arrow := false) -> IceBolt:
	var bolt := IceBolt.new()
	bolt.name = "Arrow" if p_arrow else "IceBolt"
	bolt.arrow = p_arrow
	bolt.speed = ARROW_SPEED if p_arrow else SPEED
	bolt.position = Vector3(from.x, HEIGHT, from.z)
	var flat := Vector3(p_direction.x, 0.0, p_direction.z)
	bolt.direction = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	bolt.damage = p_damage
	bolt.target = p_target
	bolt.layout = p_layout
	return bolt


func _ready() -> void:
	if arrow:
		_build_arrow()
		return
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	var material := StandardMaterial3D.new()
	material.albedo_color = color.lightened(0.5)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 2.0
	var ball := MeshInstance3D.new()
	ball.mesh = mesh
	ball.material_override = material
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.0
	light.omni_range = 2.5
	add_child(light)


func _physics_process(delta: float) -> void:
	_age += delta
	position += direction * speed * delta
	if target != null and is_instance_valid(target) and target.is_alive():
		var to_target := target.global_position - global_position
		to_target.y = 0.0
		if to_target.length() < HIT_RADIUS:
			target.take_hit(damage, direction)
			queue_free()
			return
	var off_floor := layout != null and not layout.is_open(DungeonLayout.world_to_tile(global_position))
	if _age >= LIFETIME or off_floor or (blocked.is_valid() and blocked.call(global_position)):
		queue_free()


## A flecha deitada na direção do voo: haste de madeira, ponta de ferro e
## penas atrás.
func _build_arrow() -> void:
	rotation.y = atan2(direction.x, direction.z)
	var parts := [
		[Vector3(0.025, 0.025, 0.7), Vector3(0.0, 0.0, 0.0), Color("8a6a43")],
		[Vector3(0.06, 0.06, 0.12), Vector3(0.0, 0.0, 0.38), Color("9aa0a8")],
		[Vector3(0.1, 0.01, 0.14), Vector3(0.0, 0.0, -0.3), Color("d8d0c0")],
		[Vector3(0.01, 0.1, 0.14), Vector3(0.0, 0.0, -0.3), Color("b23a2a")],
	]
	for part in parts:
		var mesh := BoxMesh.new()
		mesh.size = part[0]
		var piece := MeshInstance3D.new()
		piece.mesh = mesh
		piece.position = part[1]
		var material := StandardMaterial3D.new()
		material.albedo_color = part[2]
		material.roughness = 0.7
		piece.material_override = material
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(piece)
