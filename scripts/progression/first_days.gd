class_name FirstDays
extends RefCounted
## Os primeiros dias de um jogo novo: cada coisa do jogo abre num dia, com uma
## carta (Story) e um objetivo curto que paga umas moedas. O objetivo pode ficar
## para depois; o dia seguinte abre a próxima coisa do mesmo jeito. Passo novo:
## uma entrada em STEPS e quem chama complete() com o id dele.

const STEPS: Array[Dictionary] = [
	{"id": "servir", "day": 1, "reward": 20, "opens": "", "goal": "abra o salão e atenda 3 grupos."},
	{"id": "lojas", "day": 2, "reward": 20, "opens": "as lojas abrem", "goal": "compre um ingrediente de um vendedor da vila."},
	{"id": "construir", "day": 3, "reward": 30, "opens": "a construção abre", "goal": "aperte B e ponha uma peça nova no restaurante (Tomé vende a madeira)."},
	{"id": "floresta", "day": 4, "reward": 30, "opens": "a floresta e a bancada abrem", "goal": "traga algo da floresta ou do rio."},
	{"id": "masmorra", "day": 5, "reward": 40, "opens": "a masmorra abre", "goal": "desça à masmorra e volte com algum ingrediente."},
]
## Quantos grupos o primeiro objetivo pede.
const GROUPS_TO_SERVE := 3

## O que acabou de ser cumprido, para a tela avisar; quem mostra, limpa.
static var news := ""


## Vale só no jogo novo, até o jogador pular; os testes ficam de fora (Story.quiet).
static func is_active() -> bool:
	return GameState.first_days and not Story.quiet


static func step(id: String) -> Dictionary:
	for entry in STEPS:
		if entry["id"] == id:
			return entry
	return {}


## Se esta parte do jogo já abriu.
static func is_open(id: String) -> bool:
	return GameState.debug_mode or not is_active() or GameState.day >= int(step(id)["day"])


## "Dia 4", para as dicas do que ainda está fechado.
static func day_text(id: String) -> String:
	return "Dia %d" % int(step(id)["day"])


## A frase de quem tenta usar o que ainda está fechado.
static func closed_text(id: String) -> String:
	return "No dia %d, %s." % [int(step(id)["day"]), step(id)["opens"]]


## O primeiro objetivo aberto que falta cumprir, ou {}.
static func current() -> Dictionary:
	if not is_active():
		return {}
	for entry in STEPS:
		if GameState.day >= int(entry["day"]) and not GameState.goals_done.has(entry["id"]):
			return entry
	return {}


## O objetivo numa frase, ou "" se não há nenhum.
static func goal() -> String:
	var entry := current()
	if entry.is_empty():
		return ""
	return "Objetivo: %s Vale $%d." % [entry["goal"], int(entry["reward"])]


## Cumpre o objetivo, uma vez só, e paga por ele.
static func complete(id: String) -> void:
	if not is_active() or GameState.debug_mode or not is_open(id) or GameState.goals_done.has(id):
		return
	GameState.goals_done.append(id)
	GameState.coins += int(step(id)["reward"])
	news = "Objetivo cumprido: +$%d!" % int(step(id)["reward"])
	GameState.save_game()


## Abre tudo de uma vez.
static func skip() -> void:
	GameState.first_days = false
	GameState.save_game()
