class_name Fila
extends RefCounted
## Fila de espera do lado de fora da porta lateral. Os grupos ficam um atrás do outro, perdem
## paciência enquanto esperam e vão embora quando ela acaba. O jogador pode
## escolher qual grupo da fila será acomodado.

## Distância entre um grupo e o seguinte, da porta em direção ao fundo do
## salão (para cima na tela). Cabe a coluna de um grupo de quatro pessoas.
const ESPACO_ENTRE_GRUPOS := 2.4
const DIRECAO := Vector3(0.0, 0.0, 1.0)

var capacidade: int
## Ponto da entrada onde fica o primeiro grupo da fila.
var origem: Vector3

## Grupo que o jogador escolheu acomodar, ou null se ele ainda não escolheu.
var selecionado: GrupoDeClientes

var _grupos: Array[GrupoDeClientes] = []


func _init(p_capacidade: int, p_origem: Vector3) -> void:
	capacidade = p_capacidade
	origem = p_origem


func tamanho() -> int:
	return _grupos.size()


func esta_vazia() -> bool:
	return _grupos.is_empty()


func esta_cheia() -> bool:
	return _grupos.size() >= capacidade


func grupos() -> Array[GrupoDeClientes]:
	return _grupos.duplicate()


## Posição do grupo na fila, contando a partir de 1, ou 0 se ele não está nela.
func posicao_de(grupo: GrupoDeClientes) -> int:
	return _grupos.find(grupo) + 1


## Escolhe o grupo na posição indicada (a partir de 1). Devolve false se não
## houver grupo nessa posição.
func selecionar_posicao(posicao: int) -> bool:
	if posicao < 1 or posicao > _grupos.size():
		return false
	selecionado = _grupos[posicao - 1]
	return true


## Passa a escolha para o grupo seguinte, voltando ao primeiro depois do
## último. Começa por atual quando o jogador ainda não escolheu nenhum.
func selecionar_seguinte(atual: GrupoDeClientes) -> void:
	if _grupos.is_empty():
		selecionado = null
		return
	var indice := _grupos.find(atual)
	selecionado = _grupos[(indice + 1) % _grupos.size()]


func entrar(grupo: GrupoDeClientes) -> void:
	_grupos.append(grupo)
	_reposicionar()


## O primeiro grupo da fila para o qual cabe_em devolve true. Grupos
## pequenos podem passar à frente de um grupo grande que não cabe em
## nenhuma mesa livre.
func primeiro_que(cabe_em: Callable) -> GrupoDeClientes:
	for grupo in _grupos:
		if cabe_em.call(grupo):
			return grupo
	return null


## Tira um grupo específico da fila para acomodá-lo numa mesa.
func chamar(grupo: GrupoDeClientes) -> void:
	_grupos.erase(grupo)
	if selecionado == grupo:
		selecionado = null
	_reposicionar()


## Gasta a paciência de quem espera. Devolve quantos grupos desistiram.
func atualizar(delta: float) -> int:
	var desistencias := 0
	for indice in range(_grupos.size() - 1, -1, -1):
		var grupo := _grupos[indice]
		if grupo.consumir_paciencia(delta):
			grupo.ir_embora(true)
			_grupos.remove_at(indice)
			if selecionado == grupo:
				selecionado = null
			desistencias += 1
	if desistencias > 0:
		_reposicionar()
	return desistencias


func esvaziar() -> void:
	for grupo in _grupos:
		grupo.ir_embora()
	_grupos.clear()
	selecionado = null


## Atualiza o número, a paciência e o destaque que aparecem sobre cada grupo.
func atualizar_marcadores(destacado: GrupoDeClientes) -> void:
	for indice in range(_grupos.size()):
		var grupo := _grupos[indice]
		grupo.mostrar_espera(indice + 1, grupo == destacado)


func _reposicionar() -> void:
	for indice in range(_grupos.size()):
		_grupos[indice].posicionar(origem + DIRECAO * float(indice) * ESPACO_ENTRE_GRUPOS)
