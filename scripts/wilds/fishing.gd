class_name Fishing
extends RefCounted
## As regras da pesca, sem nada de cena (Wilds desenha a linha e a boia): lança,
## espera o peixe, fisga na hora em que a boia afunda e puxa sem deixar a linha
## arrebentar. Segurar traz o peixe e estica a linha; soltar afrouxa, mas ele se
## afasta um pouco. Os peixes mais fortes puxam em arrancadas.

enum State { IDLE, CAST, WAIT, BITE, REEL }

const CAST_TIME := 0.55
const WAIT_MIN := 2.0
const WAIT_MAX := 6.0
## Quanto tempo a boia fica afundada, para fisgar.
const BITE_TIME := 1.1
const START_PROGRESS := 0.3
const START_TENSION := 0.25

## Pegou o peixe.
signal caught(fish_id: String)
## Perdeu: "cedo" (puxou antes da hora), "tarde", "arrebentou" ou "fugiu".
signal lost(reason: String)
## A boia afundou.
signal bit

var state := State.IDLE
var fish_id := ""
## Quanto do peixe já veio e quanto a linha está esticada, de 0 a 1.
var progress := 0.0
var tension := 0.0
## O peixe está numa arrancada.
var surging := false
var time_left := 0.0

var _fish: Array[String] = []
var _rng := RandomNumberGenerator.new()
var _surge_left := 0.0


func is_active() -> bool:
	return state != State.IDLE


## Lança a linha; `fish` são os peixes de hoje.
func cast(fish: Array[String], seed_value := 0) -> void:
	_fish = fish
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	state = State.CAST
	time_left = CAST_TIME


## O aperto de E (ou o clique): fisga se a boia afundou; antes disso, recolhe.
func press() -> void:
	match state:
		State.WAIT:
			_lose("cedo")
		State.BITE:
			state = State.REEL
			progress = START_PROGRESS
			tension = START_TENSION
			surging = false
			_surge_left = 0.7


func cancel() -> void:
	state = State.IDLE


func step(delta: float, holding: bool) -> void:
	time_left -= delta
	match state:
		State.CAST:
			if time_left <= 0.0:
				state = State.WAIT
				time_left = _rng.randf_range(WAIT_MIN, WAIT_MAX)
		State.WAIT:
			if time_left <= 0.0:
				state = State.BITE
				time_left = BITE_TIME
				fish_id = WildsMap.roll_fish(_rng, _fish)
				bit.emit()
		State.BITE:
			if time_left <= 0.0:
				_lose("tarde")
		State.REEL:
			_reel(delta, holding)


func _reel(delta: float, holding: bool) -> void:
	var fight := float(WildsMap.FISH[fish_id]["fight"])
	_surge_left -= delta
	if _surge_left <= 0.0:
		surging = not surging
		_surge_left = _rng.randf_range(0.5, 0.9) if surging else _rng.randf_range(0.9, 1.8)
	if holding:
		progress += (0.34 - 0.14 * fight) * delta * (0.5 if surging else 1.0)
		tension += (0.32 + fight * (0.95 if surging else 0.2)) * delta
	else:
		tension -= 0.8 * delta
		progress -= (0.04 + fight * (0.16 if surging else 0.04)) * delta
	tension = maxf(tension, 0.0)
	if tension >= 1.0:
		_lose("arrebentou")
	elif progress >= 1.0:
		state = State.IDLE
		caught.emit(fish_id)
	elif progress <= 0.0:
		_lose("fugiu")


func _lose(reason: String) -> void:
	state = State.IDLE
	lost.emit(reason)
