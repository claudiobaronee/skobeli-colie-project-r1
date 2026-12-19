class_name LightFlicker
extends Node
## Faz a luz de uma chama (tocha, vela, lustre) tremular de leve: a força e a
## posição seguem um ruído suave, não um sorteio a cada quadro, e cada chama
## tem a sua semente para não piscarem juntas. Fica como filha da luz.

## Quanto a força varia (0,12 = 12% para mais ou para menos).
@export var amount := 0.12
## Quanto a luz anda em volta do pavio, em metros.
@export var wander := 0.025
## Rapidez do tremor.
@export var speed := 7.0

static var _noise: FastNoiseLite
static var _next_seed := 0

var base_energy := 1.0
var _light: Light3D
var _base_position := Vector3.ZERO
var _seed := 0.0
var _time := 0.0


## Põe o tremor numa luz já montada (com a força e a posição finais).
static func add(light: Light3D, flicker_amount := 0.12, flicker_wander := 0.025) -> LightFlicker:
	var flicker := LightFlicker.new()
	flicker.amount = flicker_amount
	flicker.wander = flicker_wander
	light.add_child(flicker)
	return flicker


## Um fator em volta de 1 para quem controla a força da luz por conta
## própria (a tocha do explorador, que enfraquece no fim).
static func factor(time: float, seed_value: float, factor_amount := 0.1) -> float:
	return 1.0 + _sample(time * 7.0 + seed_value) * factor_amount


static func _sample(at: float) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 0.35
		_noise.fractal_octaves = 2
	return _noise.get_noise_1d(at)


func _ready() -> void:
	name = "Flicker"
	_light = get_parent() as Light3D
	if _light == null:
		return
	base_energy = _light.light_energy
	_base_position = _light.position
	_next_seed += 1
	_seed = float(_next_seed) * 37.13
	_time = randf() * 10.0


func _process(delta: float) -> void:
	if _light == null:
		return
	_time += delta
	var at := _time * speed + _seed
	_light.light_energy = base_energy * (1.0 + _sample(at) * amount)
	if wander > 0.0:
		_light.position = _base_position + Vector3(_sample(at + 101.0), _sample(at + 211.0) * 0.6, _sample(at + 307.0)) * wander
