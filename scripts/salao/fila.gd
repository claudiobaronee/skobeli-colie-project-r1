class_name Fila
extends RefCounted
## Fila de espera na entrada. Os grupos ficam um atrás do outro, perdem
## paciência enquanto esperam e vão embora quando ela acaba.

const ESPACO_ENTRE_LINHAS := 0.75

var capacidade: int
## Ponto da entrada onde começa a primeira linha da fila.
var origem: Vector3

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
	_reposicionar()


## Gasta a paciência de quem espera. Devolve quantos grupos desistiram.
func atualizar(delta: float) -> int:
	var desistencias := 0
	for indice in range(_grupos.size() - 1, -1, -1):
		var grupo := _grupos[indice]
		if grupo.consumir_paciencia(delta):
			grupo.ir_embora()
			_grupos.remove_at(indice)
			desistencias += 1
	if desistencias > 0:
		_reposicionar()
	return desistencias


func esvaziar() -> void:
	for grupo in _grupos:
		grupo.ir_embora()
	_grupos.clear()


func _reposicionar() -> void:
	for indice in range(_grupos.size()):
		_grupos[indice].posicionar(origem + Vector3(0.0, 0.0, float(indice) * ESPACO_ENTRE_LINHAS))
