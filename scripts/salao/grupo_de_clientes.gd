class_name GrupoDeClientes
extends RefCounted
## Um grupo de clientes, da fila até sair do restaurante. Guarda o perfil,
## a paciência e os personagens 3D que representam o grupo.

enum Estado { CHEGANDO, NA_FILA, NA_MESA, FOI_EMBORA }

const PERFIL_COM_PRESSA := "Com pressa"
const PERFIL_TRANQUILO := "Tranquilo"
const PACIENCIA_COM_PRESSA := 22.0
const PACIENCIA_TRANQUILO := 34.0
const ESCALA_PERSONAGEM := Vector3(0.55, 0.55, 0.55)
## Fração da conta que vira gorjeta quando o grupo não perdeu paciência nenhuma.
const GORJETA_MAXIMA := 0.3
const ESPACO_NA_FILA := 0.45
## Lugares à mesa, na ordem em que são ocupados: posição em relação ao
## centro da mesa e para onde o cliente fica virado (igual à cadeira).
const LUGARES := [
	{"posicao": Vector3(0.0, 0.0, 1.04), "rotacao": PI},
	{"posicao": Vector3(0.0, 0.0, -1.04), "rotacao": 0.0},
	{"posicao": Vector3(-1.04, 0.0, 0.0), "rotacao": PI * 0.5},
	{"posicao": Vector3(1.04, 0.0, 0.0), "rotacao": -PI * 0.5},
]
const TRANSICOES := {
	Estado.CHEGANDO: [Estado.NA_FILA],
	Estado.NA_FILA: [Estado.NA_MESA, Estado.FOI_EMBORA],
	Estado.NA_MESA: [Estado.FOI_EMBORA],
	Estado.FOI_EMBORA: [],
}

var id: int
var perfil: String
var tamanho: int
var paciencia: float
## Paciência no começo da espera atual; serve de régua para a gorjeta.
var paciencia_maxima: float
var estado: Estado = Estado.CHEGANDO
var visual: Node3D

var _personagens: Array[String]
var _animacoes: Dictionary
var _membros: Array[Dictionary] = []


func _init(p_id: int, p_perfil: String, p_tamanho: int, personagens: Array[String], animacoes: Dictionary) -> void:
	id = p_id
	perfil = p_perfil
	tamanho = p_tamanho
	_renovar_paciencia(0.0)
	_personagens = personagens
	_animacoes = animacoes


static func paciencia_do_perfil(p_perfil: String) -> float:
	return PACIENCIA_COM_PRESSA if p_perfil == PERFIL_COM_PRESSA else PACIENCIA_TRANQUILO


## Cria os personagens em pé, prontos para a fila.
func entrar_na_fila(pai: Node3D) -> void:
	_mudar_estado(Estado.NA_FILA)
	_criar_visual(pai, Vector3.ZERO, false)


func posicionar(posicao: Vector3) -> void:
	if visual != null and is_instance_valid(visual):
		visual.position = posicao


## Gasta paciência. Devolve true quando ela acaba.
func consumir_paciencia(delta: float) -> bool:
	paciencia -= delta
	return paciencia <= 0.0


## Troca os personagens da fila por personagens sentados à mesa e
## recomeça a paciência para esperar o pedido.
func sentar(pai: Node3D, posicao_mesa: Vector3) -> void:
	_mudar_estado(Estado.NA_MESA)
	_remover_visual()
	_renovar_paciencia(0.0)
	_criar_visual(pai, posicao_mesa, true)


## Depois de pedir, o grupo espera a comida com a paciência cheia, mais
## um tempo extra para pratos demorados.
func esperar_comida(tempo_de_preparo: float) -> void:
	_renovar_paciencia(tempo_de_preparo)


func fracao_de_paciencia() -> float:
	if paciencia_maxima <= 0.0:
		return 0.0
	return clampf(paciencia / paciencia_maxima, 0.0, 1.0)


## Gorjeta proporcional à paciência que sobrou: servir rápido rende até
## GORJETA_MAXIMA da conta; servir no limite não rende nada.
func calcular_gorjeta(conta: int) -> int:
	return roundi(float(conta) * GORJETA_MAXIMA * fracao_de_paciencia())


func _renovar_paciencia(extra: float) -> void:
	paciencia_maxima = paciencia_do_perfil(perfil) + extra
	paciencia = paciencia_maxima


func ir_embora() -> void:
	_mudar_estado(Estado.FOI_EMBORA)
	_remover_visual()


func tocar_animacao(nome_animacao: String) -> void:
	if not _tem_visual():
		return
	for membro in _membros:
		_tocar_animacao_do_membro(membro, nome_animacao)


## Durante a refeição, cada cliente faz um gesto de vez em quando.
func animar_refeicao(delta: float) -> void:
	if not _tem_visual():
		return
	for membro in _membros:
		membro["eat_timer"] = float(membro["eat_timer"]) - delta
		if float(membro["eat_timer"]) <= 0.0:
			var animation_player: AnimationPlayer = membro["animation_player"]
			if animation_player.has_animation("Interact"):
				animation_player.play("Interact")
				animation_player.queue("Sit_Chair_Idle")
			membro["eat_timer"] = randf_range(2.0, 4.0)


func _criar_visual(pai: Node3D, posicao: Vector3, sentado: bool) -> void:
	visual = Node3D.new()
	visual.name = "GuestGroup"
	visual.position = posicao
	pai.add_child(visual)
	_membros = []
	for indice_membro in range(tamanho):
		var caminho := _personagens[randi_range(0, _personagens.size() - 1)]
		var cena := load(caminho) as PackedScene
		if cena == null:
			push_error("Could not load customer character: " + caminho)
			continue
		var personagem := cena.instantiate() as Node3D
		personagem.name = "Customer_%02d" % indice_membro
		personagem.scale = ESCALA_PERSONAGEM
		if sentado:
			var lugar: Dictionary = LUGARES[indice_membro % LUGARES.size()]
			personagem.position = lugar["posicao"]
			personagem.rotation.y = lugar["rotacao"]
		else:
			var x_offset := (float(indice_membro) - (float(tamanho) - 1.0) * 0.5) * ESPACO_NA_FILA
			personagem.position = Vector3(x_offset, 0.0, 0.0)
		visual.add_child(personagem)
		var animation_player := AnimationPlayer.new()
		animation_player.name = "CustomerAnimationPlayer"
		animation_player.root_node = NodePath("..")
		var library := AnimationLibrary.new()
		for nome_animacao in _animacoes:
			library.add_animation(String(nome_animacao), _animacoes[nome_animacao])
		animation_player.add_animation_library("", library)
		personagem.add_child(animation_player)
		var membro := {"character": personagem, "animation_player": animation_player, "eat_timer": randf_range(0.8, 2.5)}
		_membros.append(membro)
		_tocar_animacao_do_membro(membro, "Sit_Chair_Down" if sentado else "Idle_A")


func _remover_visual() -> void:
	if _tem_visual():
		visual.queue_free()
	visual = null
	_membros = []


func _tem_visual() -> bool:
	return visual != null and is_instance_valid(visual)


func _tocar_animacao_do_membro(membro: Dictionary, nome_animacao: String) -> void:
	var animation_player: AnimationPlayer = membro["animation_player"]
	if animation_player.has_animation(nome_animacao):
		animation_player.play(nome_animacao)


func _mudar_estado(novo_estado: Estado) -> void:
	if novo_estado not in TRANSICOES[estado]:
		push_error("Grupo %d: transição inválida %s -> %s" % [
			id, Estado.keys()[estado], Estado.keys()[novo_estado]
		])
		return
	estado = novo_estado
