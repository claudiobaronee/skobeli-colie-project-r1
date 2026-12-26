class_name Story
extends RefCounted
## A história da cidade: as cartas que chegam conforme o jogador cresce e o
## objetivo do momento. Cada carta aparece uma vez (GameState.letters_read), na
## primeira ocasião em que `is_due` vale. Carta nova: uma entrada em LETTERS e a
## condição dela em is_due.

const LETTERS := {
	"comeco": {
		"title": "Uma herança com dívidas",
		"text": "Se você está lendo isto, a taverna agora é sua. Quer dizer, quase.\n\nO prédio é do Barão Valdemar. Ele foi comprando as dívidas de todo mundo, a minha também, e hoje meia cidade paga aluguel a ele. Deixei as panelas, seis mesas e um pouco de comida na despensa. Ele prometeu esperar dois dias antes de cobrar.\n\nEu sempre quis comprar a taverna de volta. Não deu tempo. Fale com ele na mansão, atrás da taverna, e com os vizinhos também. Tem gente boa aqui, só cansada.\n\nNão deixe a cidade ficar toda para ele.",
		"from": "Seu tio Anselmo",
	},
	"divida": {
		"title": "Aviso de cobrança",
		"text": "O aluguel não veio inteiro. O que falta fica anotado, com juros de 10% por dia.\n\nEnquanto você me dever, ninguém nesta cidade assina negócio com você. Nem propriedade, nem mesa nova.\n\nEu cobro no fechamento, mas aceito antes. Sabe onde me encontrar.",
		"from": "Barão Valdemar",
	},
	"escritura": {
		"title": "A escritura",
		"text": "Eu vi você sair da mansão com o papel na mão. A praça inteira viu.\n\nFaz vinte anos que ninguém compra nada do Barão. Agora os outros querem conversar: o Irineu, a Nina, a Celeste, a Joana, o Bento, o Tomé e até o Elias. Vá com calma, porque cada venda deixa todo mundo mais esperto no preço.\n\nSeu tio ia ficar orgulhoso.",
		"from": "Dona Rosa",
	},
	"metade": {
		"title": "Uma conversa entre vizinhos",
		"text": "Metade da cidade já é sua. Achei que você ia parar na taverna.\n\nNão vou fingir que gosto. Mas repare numa coisa: agora são eles que olham para você quando falta alguma coisa. Era assim que olhavam para mim, no começo.\n\nVamos ver o que você faz com isso.",
		"from": "Barão Valdemar",
	},
	"final": {
		"title": "A cidade é sua",
		"text": "Da taverna endividada à última escritura. Não há mais uma porta nesta cidade que não seja sua.\n\nHoje ninguém trabalhou. Puseram mesas na praça, a Celeste trouxe os hóspedes e o Bento chorou, mas disse que era fumaça da forja. Até o Barão apareceu, e pagou a própria cerveja.\n\nA taverna abre amanhã, como sempre. Todo mundo quer saber qual vai ser o prato.",
		"from": "Todos os seus vizinhos",
	},
}

## Os testes ligam isto para as cartas não abrirem sozinhas.
static var quiet := false


static func is_due(id: String) -> bool:
	match id:
		"comeco":
			return true
		"divida":
			return GameState.debt > 0
		"escritura":
			return GameState.owns_property(GameState.TAVERN)
		"metade":
			return GameState.properties.size() * 2 >= Catalog.properties().size()
		"final":
			return GameState.owns_city()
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
	if GameState.owns_city():
		return "A cidade inteira é sua."
	if GameState.debt > 0:
		return "Pague a dívida: com ela, ninguém vende nada a você."
	var tavern := Catalog.property(GameState.TAVERN)
	if not GameState.owns_property(tavern.id):
		return "Objetivo: comprar a taverna do Barão ($%d e %d estrelas)." % [GameState.property_price(tavern), tavern.min_reputation]
	return "Objetivo: a cidade toda. Você tem %d de %d propriedades." % [GameState.properties.size(), Catalog.properties().size()]
