class_name Story
extends RefCounted
## A história do restaurante: as cartas que chegam conforme o jogador cresce e o
## objetivo do momento. Cada carta aparece uma vez (GameState.letters_read), na
## primeira ocasião em que `is_due` vale. Carta nova: uma entrada em LETTERS e a
## condição dela em is_due.

const LETTERS := {
	"comeco": {
		"title": "Uma casinha e muito mato",
		"text": "Se você está lendo isto, o restaurante agora é seu. É pequeno, eu sei: duas mesas, um balcão e uma tina de lavar.\n\nMas repare no terreno em volta. É grande, está tomado de mato e o Tomé vende um pedaço de cada vez. Eu sempre quis ver aquilo cheio de mesas, com lampião no quintal. Não deu tempo.\n\nAperte B para ver tudo de cima e mexer nas paredes. Tudo muda de lugar, até o balcão.\n\nE converse com os vizinhos: cada um vende uma coisa, quase sempre mais barato que o fornecedor.",
		"from": "Seu tio Anselmo",
	},
	"terreno": {
		"title": "O terreno inteiro",
		"text": "Nove pedaços, e agora são todos seus. Não sobrou mato nenhum para eu vender.\n\nPassei ali ontem à noite, só para olhar. Lembrei daquela casinha de duas mesas.\n\nGuarde um lugar para mim no quintal.",
		"from": "Tomé",
	},
}

## Os testes ligam isto para as cartas não abrirem sozinhas.
static var quiet := false


static func is_due(id: String) -> bool:
	match id:
		"comeco":
			return true
		"terreno":
			return GameState.owns_all_land()
	return false


## A próxima carta por ler, ou "".
static func pending() -> String:
	if quiet:
		return ""
	for id: String in LETTERS:
		if not GameState.letters_read.has(id) and is_due(id):
			return id
	return ""


static func mark_read(id: String) -> void:
	if not GameState.letters_read.has(id):
		GameState.letters_read.append(id)
		GameState.save_game()


## O que fazer agora, numa frase, para o bilhete do dia.
static func goal() -> String:
	var all := GameState.PARCELS * GameState.PARCELS
	if GameState.owns_all_land():
		return "O terreno inteiro é seu."
	return "Objetivo: o terreno todo. Você tem %d de %d pedaços, e o próximo custa $%d." % [GameState.parcels.size(), all, GameState.parcel_price()]
