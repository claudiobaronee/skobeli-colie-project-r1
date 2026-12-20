class_name IceBolt
extends Node3D
## A bola de gelo do mago esqueleto: voa reto e devagar, à altura do peito, e
## tira vida do explorador se o alcança. Dá para desviar com o dash (que deixa
## intocável) ou segurar no escudo de frente. Some ao bater na parede ou
## depois de LIFETIME segundos.

const SPEED := 6.0
const LIFETIME := 4.0
const HIT_RADIUS := 0.6
const HEIGHT := 1.0

var direction := Vector3.FORWARD
var damage := 1
var target: Explorer
var layout: DungeonLayout
var _age := 0.0


static func make(from: Vector3, p_direction: Vector3, p_damage: int, p_target: Explorer, p_layout: DungeonLayout) -> IceBolt:
	var bolt := IceBolt.new()
	bolt.name = "IceBolt"
	bolt.position = Vector3(from.x, HEIGHT, from.z)
	var flat := Vector3(p_direction.x, 0.0, p_direction.z)
	bolt.direction = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	bolt.damage = p_damage
	bolt.target = p_target
	bolt.layout = p_layout
	return bolt


func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("bfe8ff")
	material.emission_enabled = true
	material.emission = Color("7fd0ff")
	material.emission_energy_multiplier = 2.0
	var ball := MeshInstance3D.new()
	ball.mesh = mesh
	ball.material_override = material
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	var light := OmniLight3D.new()
	light.light_color = Color("8fd8ff")
	light.light_energy = 1.0
	light.omni_range = 2.5
	add_child(light)


func _physics_process(delta: float) -> void:
	_age += delta
	position += direction * SPEED * delta
	if target != null and is_instance_valid(target) and target.is_alive():
		var to_target := target.global_position - global_position
		to_target.y = 0.0
		if to_target.length() < HIT_RADIUS:
			target.take_hit(damage, direction)
			queue_free()
			return
	var off_floor := layout != null and not layout.is_floor(DungeonLayout.world_to_tile(global_position))
	if _age >= LIFETIME or off_floor:
		queue_free()
