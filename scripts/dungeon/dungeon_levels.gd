class_name DungeonLevels
extends RefCounted
## Os níveis da masmorra. Cada um tem um nome, a dificuldade base (que
## multiplica a vida e o dano dos esqueletos; a tocha de reserva soma por
## cima) e a receita que o libera: o pergaminho achado no baú do fundo do
## nível anterior. Na boca da caverna o jogador escolhe o nível da descida
## do dia (DungeonLevelPanel); com um nível só, desce direto.
##
## - 1, Cripta rasa: minion, rogue e guerreiro; cogumelo das cavernas.
## - 2, Catacumbas alagadas: entra o mago esqueleto, que lança bolas de gelo;
##   o chão tem poças que deixam o explorador mais lento; peixe cego e musgo
##   luminoso, e o pergaminho do Peixe cego na brasa.

const LEVELS: Array[Dictionary] = [
	{"id": 1, "name": "Cripta rasa", "difficulty": 1.0, "unlock_recipe": "", "flooded": false},
	{"id": 2, "name": "Catacumbas alagadas", "difficulty": 1.25, "unlock_recipe": "ensopado_de_cogumelo", "flooded": true},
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
