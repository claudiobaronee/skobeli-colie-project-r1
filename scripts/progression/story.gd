class_name Story
extends RefCounted
## A história do restaurante: as cartas que chegam conforme o jogador cresce e o
## objetivo do momento. Cada carta aparece uma vez (GameState.letters_read), na
## primeira ocasião em que `is_due` vale. Carta nova: uma entrada em LETTERS e a
## condição dela em is_due.

const LETTERS := {
	"comeco": {
		"title": "Uma casinha e muito mato",
		"text": "Se você está lendo isto, o restaurante agora é seu. É pequeno, eu sei: duas mesas, um balcão e uma tina de lavar.\n\nDeixei a despensa cheia para o primeiro dia. Abra a porta, sente as pessoas, anote os pedidos e leve os pratos enquanto estão quentes. Só isso, por hoje.\n\nO resto você descobre com calma. Cada dia traz uma coisa.",
		"from": "Seu tio Anselmo",
	},
	"lojas": {
		"title": "Bom dia, vizinho",
		"text": "Vi luz no restaurante e fiquei contente.\n\nQuando a despensa baixar, venha à minha barraca: tenho arroz, feijoada e legumes. A carne é com a Joana, no celeiro. Cada um de nós traz só um tanto por dia, então venha cedo.\n\nE não compre demais. Carne e feijoada duram três dias, depois só servem para os porcos.",
		"from": "Dona Rosa",
	},
	"construir": {
		"title": "Sobre o terreno",
		"text": "Eu cuidava desse terreno para o seu tio. É grande, está tomado de mato e eu vendo um pedaço de cada vez.\n\nAperte B para ver tudo de cima. Dá para pôr mesas, levantar paredes e mudar tudo de lugar, até o balcão. Mais mesas, mais gente.\n\nA madeira é comigo: fico ao lado da pilha de lenha, no fundo do seu terreno.",
		"from": "Tomé",
	},
	"floresta": {
		"title": "A leste da vila",
		"text": "A trilha da floresta secou e já dá para passar. Tem amora, ervas, mel e bicho, e depois da ponte o rio está cheio de peixe.\n\nO que se acha lá ensina receita nova, e receita nova traz cliente novo. Machado, arco e vara se fazem na bancada, do lado de fora da sua porta.",
		"from": "Joana",
	},
	"masmorra": {
		"title": "A grade está aberta",
		"text": "Consertei a grade da caverna, no morro em frente ao seu restaurante. Lá embaixo crescem cogumelos que não nascem em nenhum outro lugar.\n\nTambém há esqueletos. Vá com a espada na mão e volte antes de a tocha apagar.",
		"from": "Mestre Bento",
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
		"lojas", "construir", "floresta", "masmorra":
			# As cartas dos primeiros dias chegam quando a coisa abre.
			return FirstDays.is_active() and FirstDays.is_open(id)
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
	var first := FirstDays.goal()
	if first != "":
		return first
	var all := GameState.PARCELS * GameState.PARCELS
	if GameState.owns_all_land():
		return "O terreno inteiro é seu."
	return "Objetivo: o terreno todo. Você tem %d de %d pedaços, e o próximo custa $%d." % [GameState.parcels.size(), all, GameState.parcel_price()]
