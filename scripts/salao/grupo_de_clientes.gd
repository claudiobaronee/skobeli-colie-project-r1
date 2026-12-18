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
## Marcador sobre o grupo na fila: número, segundos de paciência e uma barra.
const ALTURA_DO_MARCADOR := 1.55
const LARGURA_DA_BARRA := 1.0
const COR_PACIENCIA_CHEIA := Color("7ee08a")
const COR_PACIENCIA_MEDIA := Color("ffd166")
const COR_PACIENCIA_ACABANDO := Color("ff6a5c")
const COR_DESTAQUE := Color("fff8e9")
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
var _rotulo_fila: Label3D
var _barra_fila: MeshInstance3D
var _fundo_barra_fila: MeshInstance3D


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


## Mostra sobre o grupo na fila sua posição, a paciência que resta e se é o
## grupo escolhido para sentar.
func mostrar_espera(posicao: int, destacado: bool) -> void:
	if _rotulo_fila == null or not is_instance_valid(_rotulo_fila):
		return
	var fracao := fracao_de_paciencia()
	var cor := cor_da_paciencia(fracao)
	var texto := "%d · %dp · %ds" % [posicao, tamanho, ceili(maxf(paciencia, 0.0))]
	_rotulo_fila.text = ("» %s «" % texto) if destacado else texto
	_rotulo_fila.modulate = cor
	_rotulo_fila.outline_modulate = COR_DESTAQUE if destacado else Color(0.0, 0.0, 0.0, 0.85)
	_rotulo_fila.outline_size = 14 if destacado else 8
	_barra_fila.scale.x = maxf(fracao, 0.001)
	# A câmera olha o salão de frente, com a direita da tela no -X do mundo:
	# prender a barra no +X faz ela esvaziar da direita para a esquerda.
	_barra_fila.position.x = LARGURA_DA_BARRA * (1.0 - fracao) * 0.5
	(_barra_fila.material_override as StandardMaterial3D).albedo_color = cor
	(_fundo_barra_fila.material_override as StandardMaterial3D).albedo_color = COR_DESTAQUE if destacado else Color("1f2a2e")


## Verde com paciência sobrando, amarelo pela metade, vermelho no fim.
static func cor_da_paciencia(fracao: float) -> Color:
	if fracao >= 0.5:
		return COR_PACIENCIA_MEDIA.lerp(COR_PACIENCIA_CHEIA, (fracao - 0.5) / 0.5)
	return COR_PACIENCIA_ACABANDO.lerp(COR_PACIENCIA_MEDIA, fracao / 0.5)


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


## Tira o grupo da cena. Com poeira, cada cliente some numa nuvenzinha de
## poeira; é assim que sai quem perdeu a paciência, na fila ou na mesa.
func ir_embora(com_poeira := false) -> void:
	_mudar_estado(Estado.FOI_EMBORA)
	if com_poeira and _tem_visual():
		var pai := visual.get_parent() as Node3D
		for membro in _membros:
			var personagem: Node3D = membro["character"]
			if pai != null and is_instance_valid(personagem):
				NuvemDePoeira.soltar(pai, personagem.global_position)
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
			# Na fila o grupo fica em coluna, um atrás do outro, virado para a
			# frente da fila (para baixo na tela, onde fica a porta).
			var z_offset := (float(indice_membro) - (float(tamanho) - 1.0) * 0.5) * ESPACO_NA_FILA
			personagem.position = Vector3(0.0, 0.0, z_offset)
			personagem.rotation.y = PI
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
	if not sentado:
		_criar_marcador_da_fila()


func _criar_marcador_da_fila() -> void:
	_rotulo_fila = Label3D.new()
	_rotulo_fila.name = "PacienciaNaFila"
	_rotulo_fila.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo_fila.font_size = 40
	_rotulo_fila.pixel_size = 0.006
	_rotulo_fila.outline_size = 8
	_rotulo_fila.no_depth_test = true
	_rotulo_fila.position = Vector3(0.0, ALTURA_DO_MARCADOR + 0.2, 0.0)
	visual.add_child(_rotulo_fila)
	_fundo_barra_fila = _criar_barra(visual, Vector3(LARGURA_DA_BARRA + 0.08, 0.03, 0.2), Vector3(0.0, ALTURA_DO_MARCADOR, 0.0))
	_barra_fila = _criar_barra(_fundo_barra_fila, Vector3(LARGURA_DA_BARRA, 0.04, 0.14), Vector3(0.0, 0.02, 0.0))
	mostrar_espera(0, false)


## Uma caixa achatada, sem sombra e sem luz, que lida bem de cima pela câmera.
func _criar_barra(pai: Node3D, tamanho_caixa: Vector3, posicao: Vector3) -> MeshInstance3D:
	var malha := BoxMesh.new()
	malha.size = tamanho_caixa
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var barra := MeshInstance3D.new()
	barra.mesh = malha
	barra.material_override = material
	barra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	barra.position = posicao
	pai.add_child(barra)
	return barra


func _remover_visual() -> void:
	if _tem_visual():
		visual.queue_free()
	visual = null
	_membros = []
	_rotulo_fila = null
	_barra_fila = null
	_fundo_barra_fila = null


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
