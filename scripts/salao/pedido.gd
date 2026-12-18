class_name Pedido
extends RefCounted
## Pedido de uma mesa: nasce quando o atendente anota, a cozinha prepara
## sozinha, o atendente retira no balcão e entrega na mesa.

enum Estado { PREPARANDO, PRONTO, EM_MAOS, ENTREGUE }

const TEMPO_DE_PREPARO := 5.0
const TRANSICOES := {
	Estado.PREPARANDO: [Estado.PRONTO],
	Estado.PRONTO: [Estado.EM_MAOS],
	Estado.EM_MAOS: [Estado.ENTREGUE],
	Estado.ENTREGUE: [],
}

var numero_mesa: int
var estado: Estado = Estado.PREPARANDO
var tempo_de_preparo_restante := TEMPO_DE_PREPARO


func _init(p_numero_mesa: int) -> void:
	numero_mesa = p_numero_mesa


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
