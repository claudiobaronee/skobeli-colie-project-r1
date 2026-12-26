class_name InputBuffer
extends RefCounted
## O último botão que não pôde sair na hora. Quem o guarda tenta de novo a cada
## passo, até sair ou passar GameFeelConfig.input_buffer. Conta no tempo do
## jogo: numa parada de impacto (GameFeel.hit_stop) o botão não se perde.

var _action := &""
var _left := 0.0


func press(action: StringName) -> void:
	_action = action
	_left = GameFeel.config.input_buffer


func update(delta: float) -> void:
	_left = maxf(_left - delta, 0.0)


func wants(action: StringName) -> bool:
	return _left > 0.0 and _action == action


func clear() -> void:
	_left = 0.0
