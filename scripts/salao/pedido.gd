class_name Pedido
extends RefCounted
## Pedido de uma mesa: nasce quando o atendente anota, a cozinha prepara
## sozinha no tempo do prato, o atendente retira no balcão e entrega na mesa.

enum Estado { PREPARANDO, PRONTO, EM_MAOS, ENTREGUE }

const TRANSICOES := {
	Estado.PREPARANDO: [Estado.PRONTO],
	Estado.PRONTO: [Estado.EM_MAOS],
	Estado.EM_MAOS: [Estado.ENTREGUE],
	Estado.ENTREGUE: [],
}

var numero_mesa: int
var prato: Prato
## Quantas pessoas comem o prato; a conta é o preço vezes isso.
var porcoes: int
var estado: Estado = Estado.PREPARANDO
var tempo_de_preparo_restante: float


func _init(p_numero_mesa: int, p_prato: Prato, p_porcoes: int) -> void:
	numero_mesa = p_numero_mesa
	prato = p_prato
	porcoes = p_porcoes
	tempo_de_preparo_restante = prato.tempo_de_preparo


func valor() -> int:
	return prato.preco * porcoes


## Avança o preparo na cozinha. Devolve true no quadro em que o pedido fica pronto.
func atualizar(delta: float) -> bool:
	if estado != Estado.PREPARANDO:
		return false
	tempo_de_preparo_restante -= delta
	if tempo_de_preparo_restante <= 0.0:
		_mudar_estado(Estado.PRONTO)
		return true
	return false


func esta_pronto() -> bool:
	return estado == Estado.PRONTO


func retirar() -> void:
	_mudar_estado(Estado.EM_MAOS)


func entregar() -> void:
	_mudar_estado(Estado.ENTREGUE)


func _mudar_estado(novo_estado: Estado) -> void:
	if novo_estado not in TRANSICOES[estado]:
		push_error("Pedido da mesa %d: transição inválida %s -> %s" % [
			numero_mesa, Estado.keys()[estado], Estado.keys()[novo_estado]
		])
		return
	estado = novo_estado
