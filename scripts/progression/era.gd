class_name Era
extends RefCounted
## As eras do jogo, como em Valheim: a picareta de uma era quebra o minério da
## seguinte. O jogador está na era da melhor picareta que já fabricou. Cada
## ferramenta (ToolData) e peça de armadura (ArmorData) que se fabrica diz de
## que era é (`era`, o índice nesta lista), e a bancada as separa assim.
##
## - Pedra: a rocha comum e o carvão saem com qualquer coisa. A picareta de
##   pedra quebra cobre e estanho.
## - Bronze: cobre (desde a Cripta) e estanho (das Catacumbas para baixo). A
##   picareta quebra ferro e a rocha de granito.
## - Ferro: do Covil para baixo. A picareta quebra prata e basalto.
## - Prata: da Biblioteca para baixo. A picareta quebra obsidiana.

const LIST: Array[Dictionary] = [
	{"name": "Era da Pedra", "short": "Pedra"},
	{"name": "Era do Bronze", "short": "Bronze"},
	{"name": "Era do Ferro", "short": "Ferro"},
	{"name": "Era da Prata", "short": "Prata"},
]


## A era de agora: a da melhor picareta que o jogador tem.
static func current() -> int:
	var best := 0
	for item in Catalog.tools():
		if item.kind == ToolData.Kind.PICKAXE and GameState.tool_count(item.id) > 0:
			best = maxi(best, item.era)
	return best


static func name_of(era: int) -> String:
	return String(LIST[clampi(era, 0, LIST.size() - 1)]["name"])
