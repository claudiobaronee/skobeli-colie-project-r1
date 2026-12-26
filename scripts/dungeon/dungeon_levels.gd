class_name DungeonLevels
extends RefCounted
## Os níveis da masmorra. Cada um tem um nome, a dificuldade base (que
## multiplica a vida e o dano dos esqueletos; a tocha de reserva soma por
## cima) e a receita que o libera: o pergaminho achado no baú do fundo do
## nível anterior. Na boca da caverna o jogador escolhe o nível da descida
## do dia (DungeonLevelPanel); com um nível só, desce direto.
##
## - 1, Cripta rasa: minion, rogue e guerreiro; cogumelo das cavernas.
## - 2, Catacumbas alagadas: só magos esqueletos, que lançam bolas de gelo;
##   o chão tem poças que deixam o explorador mais lento; peixe cego e musgo
##   luminoso, e o pergaminho do Peixe cego na brasa.
## - 3, Covil dos saqueadores: só ranger (arqueiro) e bárbaro (como o
##   guerreiro); carne de caça e o pergaminho do Assado de caça.
## - 4, Ninho das aranhas: só aranhas, e duas aranhas-mãe no baú; teias no chão que
##   deixam o explorador mais lento; ovo de aranha e o pergaminho da Omelete
##   do ninho.
## - 5, Biblioteca afundada: cultistas (ladinos e magos) e magos esqueletos
##   que invocam outros esqueletos; estantes caídas seguram os tiros e as
##   poças atrasam; ervas raras e os pergaminhos da Torta de ervas e do
##   Chá de ervas.
## - 6, Salão do Rei Esqueleto: a guarda do rei (guerreiros e magos) e, na
##   sala do trono, o Rei Esqueleto (SkeletonKing). O baú atrás do trono só
##   abre depois que ele cai; trufa negra e o pergaminho do Banquete do Rei.
##
## O resto de cada nível:
## - mobs: "only" (o único tipo das salas) ou "basic", "sneaky" e "heavy"
##   (o comum, o que se esconde e o forte, que só aparece longe da entrada,
##   com a chance "heavy_chance", 20% se o nível não disser, e no máximo
##   "heavy_max" por sala, se o nível disser).
## - guards: quem guarda o baú do fundo.
## - rare: o ingrediente raro que os mobs deixam cair (o primeiro da lista
##   é o principal; o segundo, se houver, cai às vezes no lugar dele).
## - chest: o que o baú do fundo espalha (id -> quantidade), e scroll: o
##   pergaminho de receita que ele tem enquanto a receita não é conhecida
##   (extra_scrolls: outros pergaminhos, na mesma regra).
## - floor: o chão especial ("water": poças; "webs": teias; "library":
##   poças com livros e estantes caídas; "throne": a sala do baú é a do
##   trono, de teto alto; "": nada).
## - seal: a rocha dura em volta da câmara selada (um MineralData): granito pede
##   picareta de bronze; basalto, a de ferro; obsidiana, a de prata.

const LEVELS: Array[Dictionary] = [
	{"id": 1, "name": "Cripta rasa", "difficulty": 2.0, "unlock_recipe": "", "floor": "", "seal": "granito",
		"mobs": {"basic": "minion", "sneaky": "rogue", "heavy": "warrior"}, "guards": ["warrior", "minion"],
		"rare": ["cogumelo_das_cavernas"], "scroll": "ensopado_de_cogumelo",
		"chest": {"cogumelo_das_cavernas": 3, "especiarias": 3}},
	{"id": 2, "name": "Catacumbas alagadas", "difficulty": 2.5, "unlock_recipe": "ensopado_de_cogumelo", "floor": "water", "seal": "granito",
		"mobs": {"only": "mage"}, "guards": ["mage", "mage"],
		"rare": ["peixe_cego", "musgo_luminoso"], "scroll": "peixe_cego_na_brasa",
		"chest": {"peixe_cego": 2, "musgo_luminoso": 2, "especiarias": 2}},
	{"id": 3, "name": "Covil dos saqueadores", "difficulty": 3.0, "unlock_recipe": "peixe_cego_na_brasa", "floor": "", "seal": "basalto",
		"mobs": {"basic": "ranger", "sneaky": "ranger", "heavy": "barbarian", "heavy_chance": 0.35},
		"guards": ["barbarian", "barbarian", "ranger", "ranger", "ranger"],
		"rare": ["carne_de_caca"], "scroll": "assado_de_caca",
		"chest": {"carne_de_caca": 3, "especiarias": 2}},
	{"id": 4, "name": "Ninho das aranhas", "difficulty": 3.5, "unlock_recipe": "assado_de_caca", "floor": "webs", "seal": "basalto",
		"mobs": {"only": "spider"}, "guards": ["spider_mother", "spider_mother", "spider", "spider"],
		"rare": ["ovo_de_aranha"], "scroll": "omelete_do_ninho",
		"chest": {"ovo_de_aranha": 3, "legumes": 2}},
	{"id": 5, "name": "Biblioteca afundada", "difficulty": 4.0, "unlock_recipe": "omelete_do_ninho", "floor": "library", "seal": "obsidiana",
		"mobs": {"basic": "cultist", "sneaky": "cult_mage", "heavy": "summoner", "heavy_max": 1},
		"guards": ["cultist", "cultist", "cult_mage", "cult_mage", "summoner"],
		"rare": ["ervas_raras"], "scroll": "torta_de_ervas", "extra_scrolls": ["cha_de_ervas"],
		"chest": {"ervas_raras": 4, "especiarias": 2}},
	{"id": 6, "name": "Salão do Rei Esqueleto", "difficulty": 5.0, "unlock_recipe": "cha_de_ervas", "floor": "throne", "seal": "obsidiana",
		"mobs": {"basic": "royal_guard", "sneaky": "royal_mage", "heavy": "royal_guard"}, "guards": ["skeleton_king"],
		"rare": ["trufa_negra"], "scroll": "banquete_do_rei",
		"chest": {"trufa_negra": 4, "especiarias": 2}},
]

## O nível da próxima descida, escolhido na boca da caverna (não fica salvo).
static var chosen := 1


static func get_level(level_id: int) -> Dictionary:
	for level in LEVELS:
		if int(level["id"]) == level_id:
			return level
	return LEVELS[0]


## Liberado: sem receita pedida, ou a receita já é conhecida (no modo debug,
## todos).
static func is_unlocked(level_id: int) -> bool:
	var recipe := String(get_level(level_id)["unlock_recipe"])
	return recipe.is_empty() or GameState.knows(recipe) or GameState.debug_mode


static func unlocked_count() -> int:
	var count := 0
	for level in LEVELS:
		if is_unlocked(int(level["id"])):
			count += 1
	return count


## A dificuldade com vírgula: "1,25".
static func difficulty_text(value: float) -> String:
	var text := ("%.2f" % value).rstrip("0")
	if text.ends_with("."):
		text += "0"
	return text.replace(".", ",")
