class_name Reputation
extends RefCounted
## As contas da reputação da taverna:
## - cada grupo sai com uma nota de 1 a 5 (group_score), pela paciência que
##   sobrou em cada etapa do atendimento, a cerveja e a sujeira por perto;
## - as estrelas do dia (0 a 5) são a média das notas do turno (day_stars);
## - a avaliação da taverna é a média dos últimos dias, com o mais recente
##   pesando mais (rating). Ela muda o movimento do salão: quantos grupos
##   chegam, quantos são tranquilos e quanto de gorjeta deixam.
## A soma de todas as estrelas (GameState.reputation) libera as melhorias.

const MAX_STARS := 5
## Nota de quem desiste (na fila, na mesa ou porque não havia o que pedir) e
## de quem a taverna manda para casa no fechamento.
const GAVE_UP_SCORE := 1
const SENT_HOME_SCORE := 2
## Abaixo disto a nota vira cara brava; a partir de HAPPY_SCORE, feliz.
const ANGRY_BELOW := 3
const HAPPY_SCORE := 4
## Quantos dias entram na avaliação e o peso de cada um, do mais recente ao
## mais antigo.
const RATING_WEIGHTS: Array[float] = [3.0, 2.0, 1.0]
## Avaliação de uma taverna sem dias fechados; nela o salão fica como sempre foi.
const NEUTRAL_RATING := 3.0
## Cada estrela de avaliação acima (ou abaixo) da neutra muda a chance de o
## grupo ser tranquilo, o tempo entre grupos e a gorjeta, dentro dos limites.
const RELAXED_PER_STAR := 0.1
const RELAXED_MIN := 0.3
const RELAXED_MAX := 0.7
const ARRIVAL_PER_STAR := 0.1
## O tempo entre grupos fica entre estes múltiplos do normal; o máximo garante
## movimento mesmo com avaliação baixa.
const ARRIVAL_MIN := 0.8
const ARRIVAL_MAX := 1.25
const TIP_PER_STAR := 0.05


## A nota de um grupo que comeu: `stage_patience` é a média da paciência que
## sobrou em cada etapa (0 a 1); a cerveja pedida e servida soma um ponto e
## sujeira perto da mesa tira um.
static func group_score(stage_patience: float, got_beer: bool, messes_near: int) -> int:
	var score := 1 + roundi(clampf(stage_patience, 0.0, 1.0) * float(MAX_STARS - 1))
	if got_beer:
		score += 1
	if messes_near > 0:
		score -= 1
	return clampi(score, 1, MAX_STARS)


## Estrelas do dia: a média das notas, arredondada. Sem grupos, nenhuma.
static func day_stars(scores: Array[int]) -> int:
	if scores.is_empty():
		return 0
	var total := 0
	for score in scores:
		total += score
	return clampi(roundi(float(total) / float(scores.size())), 0, MAX_STARS)


## A avaliação da taverna (0 a 5) pelas estrelas dos últimos dias, na ordem em
## que foram ganhas (o último é o mais recente).
static func rating(history: Array[int]) -> float:
	if history.is_empty():
		return NEUTRAL_RATING
	var total := 0.0
	var weights := 0.0
	for index in range(mini(history.size(), RATING_WEIGHTS.size())):
		var weight := RATING_WEIGHTS[index]
		total += float(history[history.size() - 1 - index]) * weight
		weights += weight
	return total / weights


## Chance de um grupo que chega ser tranquilo.
static func relaxed_chance(p_rating: float) -> float:
	return clampf(0.5 + RELAXED_PER_STAR * (p_rating - NEUTRAL_RATING), RELAXED_MIN, RELAXED_MAX)


## Multiplica o tempo entre um grupo e o próximo (menor = mais movimento).
static func arrival_multiplier(p_rating: float) -> float:
	return clampf(1.0 - ARRIVAL_PER_STAR * (p_rating - NEUTRAL_RATING), ARRIVAL_MIN, ARRIVAL_MAX)


## Multiplica a gorjeta.
static func tip_multiplier(p_rating: float) -> float:
	return maxf(1.0 + TIP_PER_STAR * (p_rating - NEUTRAL_RATING), 0.0)
