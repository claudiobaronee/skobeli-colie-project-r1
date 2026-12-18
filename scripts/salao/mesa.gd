class_name Mesa
extends RefCounted
## Uma mesa do salão e a sua máquina de estados:
##
##   LIVRE -> AGUARDANDO_PEDIDO -> AGUARDANDO_COMIDA -> COMENDO -> SAINDO -> SUJA -> LIVRE
##
## Em AGUARDANDO_PEDIDO e AGUARDANDO_COMIDA o grupo pode perder a paciência e
## ir embora sem pagar (volta a LIVRE). Em AGUARDANDO_COMIDA o andamento fica
## no Pedido (preparando, pronto, em mãos).

signal grupo_desistiu(mesa: Mesa)
signal pedido_ficou_pronto(mesa: Mesa)

enum Estado { LIVRE, AGUARDANDO_PEDIDO, AGUARDANDO_COMIDA, COMENDO, SAINDO, SUJA }

const TEMPO_COMENDO := 8.0
const TEMPO_SAINDO := 0.8
const TRANSICOES := {
	Estado.LIVRE: [Estado.AGUARDANDO_PEDIDO],
	Estado.AGUARDANDO_PEDIDO: [Estado.AGUARDANDO_COMIDA, Estado.LIVRE],
	Estado.AGUARDANDO_COMIDA: [Estado.COMENDO, Estado.LIVRE],
	Estado.COMENDO: [Estado.SAINDO],
	Estado.SAINDO: [Estado.SUJA],
	Estado.SUJA: [Estado.LIVRE],
}

var indice: int
var posicao: Vector2
## Quantos lugares a mesa tem; só cabe grupo até esse tamanho.
var capacidade: int
var estado: Estado = Estado.LIVRE
var grupo: GrupoDeClientes
var pedido: Pedido
var refeicao_visual: Node3D

var _marcador: Label3D
var _tempo_restante := 0.0


func _init(p_indice: int, p_posicao: Vector2, p_capacidade: int, marcador: Label3D) -> void:
	indice = p_indice
	posicao = p_posicao
	capacidade = p_capacidade
	_marcador = marcador
	_atualizar_marcador()


func numero() -> int:
	return indice + 1


func posicao_3d() -> Vector3:
	return Vector3(posicao.x, 0.0, posicao.y)


func esta_livre() -> bool:
	return estado == Estado.LIVRE


func cabe(candidato: GrupoDeClientes) -> bool:
	return esta_livre() and candidato.tamanho <= capacidade


func tem_pedido_pronto() -> bool:
	return estado == Estado.AGUARDANDO_COMIDA and pedido != null and pedido.esta_pronto()


## O grupo já deve estar sentado (GrupoDeClientes.sentar) nesta mesa.
func acomodar(novo_grupo: GrupoDeClientes) -> void:
	grupo = novo_grupo
	_mudar_estado(Estado.AGUARDANDO_PEDIDO)


func anotar_pedido(prato: Prato) -> Pedido:
	pedido = Pedido.new(numero(), prato, grupo.tamanho)
	grupo.esperar_comida(prato.tempo_de_preparo)
	_mudar_estado(Estado.AGUARDANDO_COMIDA)
	return pedido


func retirar_pedido() -> void:
	pedido.retirar()
	_atualizar_marcador()


## Entrega a comida e devolve a gorjeta, calculada com a paciência que
## sobrou ao grupo.
func servir(refeicao: Node3D) -> int:
	var gorjeta := grupo.calcular_gorjeta(pedido.valor())
	pedido.entregar()
	refeicao_visual = refeicao
	_tempo_restante = TEMPO_COMENDO
	_mudar_estado(Estado.COMENDO)
	return gorjeta


func limpar() -> void:
	_remover_refeicao()
	pedido = null
	_mudar_estado(Estado.LIVRE)


func atualizar(delta: float) -> void:
	match estado:
		Estado.AGUARDANDO_PEDIDO:
			if grupo.consumir_paciencia(delta):
				_desistir()
				return
			_atualizar_marcador()
		Estado.AGUARDANDO_COMIDA:
			if pedido.atualizar(delta):
				pedido_ficou_pronto.emit(self)
			if grupo.consumir_paciencia(delta):
				_desistir()
				return
			_atualizar_marcador()
		Estado.COMENDO:
			_tempo_restante -= delta
			grupo.animar_refeicao(delta)
			if _tempo_restante <= 0.0:
				_tempo_restante = TEMPO_SAINDO
				_mudar_estado(Estado.SAINDO)
		Estado.SAINDO:
			_tempo_restante -= delta
			if _tempo_restante <= 0.0:
				_dispensar_grupo()
				_mudar_estado(Estado.SUJA)


## Volta a mesa para LIVRE de qualquer estado, ao recomeçar o turno.
func resetar() -> void:
	_dispensar_grupo()
	_remover_refeicao()
	pedido = null
	_tempo_restante = 0.0
	estado = Estado.LIVRE
	_atualizar_marcador()


## O grupo cansou de esperar e sai sem pagar. O pedido, se houver, é
## descartado; quem ouve grupo_desistiu ainda consegue lê-lo em mesa.pedido.
func _desistir() -> void:
	_dispensar_grupo(true)
	_mudar_estado(Estado.LIVRE)
	grupo_desistiu.emit(self)
	pedido = null
	_atualizar_marcador()


func _mudar_estado(novo_estado: Estado) -> void:
	if novo_estado not in TRANSICOES[estado]:
		push_error("Mesa %d: transição inválida %s -> %s" % [
			numero(), Estado.keys()[estado], Estado.keys()[novo_estado]
		])
		return
	estado = novo_estado
	_atualizar_marcador()
	_ao_entrar(novo_estado)


func _ao_entrar(novo_estado: Estado) -> void:
	if grupo == null:
		return
	match novo_estado:
		Estado.AGUARDANDO_PEDIDO:
			grupo.tocar_animacao("Sit_Chair_Down")
		Estado.COMENDO:
			grupo.tocar_animacao("Sit_Chair_Idle")
		Estado.SAINDO:
			grupo.tocar_animacao("Sit_Chair_StandUp")


func _dispensar_grupo(com_poeira := false) -> void:
	if grupo != null:
		grupo.ir_embora(com_poeira)
	grupo = null


func _remover_refeicao() -> void:
	if refeicao_visual != null and is_instance_valid(refeicao_visual):
		refeicao_visual.queue_free()
	refeicao_visual = null


func _atualizar_marcador() -> void:
	var texto := ""
	var cor := Color("ffffff")
	match estado:
		Estado.LIVRE:
			# Mesa livre não mostra nada.
			texto = ""
		Estado.AGUARDANDO_PEDIDO:
			texto = "PEDIDO"
			cor = Color("ffe08a")
		Estado.AGUARDANDO_COMIDA:
			match pedido.estado:
				Pedido.Estado.PREPARANDO:
					texto = "PREPARANDO %ds" % ceili(pedido.tempo_de_preparo_restante)
					cor = Color("c5e6ff")
				Pedido.Estado.PRONTO:
					texto = "PRONTO"
					cor = Color("b5f0b0")
				Pedido.Estado.EM_MAOS:
					texto = "ENTREGAR"
					cor = Color("ffe08a")
			texto += "\n" + pedido.prato.nome
		Estado.COMENDO:
			texto = "COMENDO"
			cor = Color("b5f0b0")
		Estado.SAINDO:
			texto = "SAINDO"
			cor = Color("b5f0b0")
		Estado.SUJA:
			texto = "LIMPAR"
			cor = Color("ffb09c")
	if grupo != null and estado in [Estado.AGUARDANDO_PEDIDO, Estado.AGUARDANDO_COMIDA]:
		var fracao := grupo.fracao_de_paciencia()
		texto += "\npaciência %d%%" % roundi(fracao * 100.0)
		if fracao < 0.35:
			cor = cor.lerp(Color("ff6a5c"), 1.0 - fracao / 0.35)
	_marcador.text = texto
	_marcador.modulate = cor
	_marcador.visible = not texto.is_empty()
