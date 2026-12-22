class_name EnemyStats
extends RefCounted
## Vida, dano e velocidade de todos os mobs da masmorra, num lugar só. Mude
## aqui, e o jogo, o README e os testes usam os mesmos números.
##
## Os valores são os de antes da dificuldade. A dificuldade da descida (a
## base do nível em DungeonLevels, mais 0,5 pela tocha de reserva) multiplica
## a vida, arredondada para cima, e o dano, arredondado para baixo e nunca
## menos de 1. Na Cripta rasa a dificuldade é 2: o minion fica com 6 de vida
## e 2 de dano, e o rogue com 4 de vida, 3 de dano de frente e 4 pelas costas.
## No Covil dos saqueadores (3) o ranger, com os números do rogue, fica com 6
## de vida e 4 de dano por flecha.
##
## - health: vida.
## - damage: dano do golpe (do mago, da bola de gelo). Aceita meio ponto, que
##   a dificuldade arredonda.
## - backstab: dano do golpe pelas costas do explorador (só quem tem).
## - speed: velocidade correndo, em m/s (o explorador anda a 4,2).
## - ranged: ataca de longe (o mago, com bolas de gelo; o ranger, com flechas).
## - arrow: o que ele lança é flecha (rápida), não bola de gelo.
## - interval: segundos entre um tiro e outro (sem isto, o do mago).
## - hides: espera atrás de uma pedra até o explorador chegar a metade da
##   sala (o raio de ameaça; HIDDEN_NOTICE fora de uma sala) ou o acertar.
## - invisible: fica invisível até começar o primeiro golpe (meio segundo
##   antes do dano) ou levar um golpe, e contorna o explorador para atacar
##   pelas costas.
## - summons: invoca esqueletos (SUMMON_*).
## - slam: dano do golpe em área (só o rei).
## - dodge: chance (0 a 1) de esquivar quando o explorador começa um golpe
##   com ele no alcance. Sem isto, não esquiva.

const KINDS := {
	"minion": {"health": 3, "damage": 1.0, "speed": 2.7},
	"rogue": {"health": 2, "damage": 1.5, "backstab": 2.0, "speed": 3.5, "hides": true, "invisible": true, "dodge": 0.35},
	"warrior": {"health": 5, "damage": 2.0, "speed": 2.3},
	"mage": {"health": 2, "damage": 1.0, "speed": 2.4, "ranged": true, "dodge": 0.15},
	# Covil dos saqueadores: o ranger é o arqueiro de lá, com a vida e o dano do
	# rogue (escondido atrás de uma pedra, mas visível e atirando de longe), e
	# o bárbaro é o guerreiro.
	"ranger": {"health": 2, "damage": 1.5, "speed": 3.5, "hides": true, "ranged": true, "arrow": true, "interval": 2.0, "dodge": 0.3},
	"barbarian": {"health": 5, "damage": 2.0, "speed": 2.3, "dodge": 0.1},
	# Ninho das aranhas: a aranha é rápida, e a aranha-mãe guarda o baú.
	"spider": {"health": 3, "damage": 1.5, "speed": 4.0, "dodge": 0.25},
	"spider_mother": {"health": 9, "damage": 3.0, "speed": 2.8},
	# Biblioteca afundada: o cultista corre e golpeia, à vista; o cultista mago
	# atira de longe; o invocador faz esqueletos surgirem do chão (o
	# "summoned", fraco e sem saque).
	"cultist": {"health": 3, "damage": 1.5, "speed": 3.5, "dodge": 0.35},
	"cult_mage": {"health": 2, "damage": 1.0, "speed": 2.4, "ranged": true, "dodge": 0.15},
	"summoner": {"health": 4, "damage": 1.0, "speed": 2.2, "ranged": true, "summons": true},
	"summoned": {"health": 1, "damage": 0.75, "speed": 2.7},
	# Salão do Rei Esqueleto: os guardas e o rei (SkeletonKing), que também
	# bate no chão ("slam", o golpe em área).
	"royal_guard": {"health": 4, "damage": 1.4, "speed": 2.5},
	"royal_mage": {"health": 3, "damage": 1.0, "speed": 2.4, "ranged": true, "dodge": 0.15},
	"skeleton_king": {"health": 20, "damage": 1.6, "slam": 2.0, "speed": 2.4},
}

## O escondido fora de uma sala só nota o explorador a menos desta distância
## (em metros); numa sala, o raio é metade do lado maior dela.
const HIDDEN_NOTICE := 3.0
## Invisível, desiste de chegar pelas costas depois deste tempo (segundos)
## e golpeia de onde estiver.
const STALK_TIME := 4.0
## Depois de esquivar, fica este tempo (segundos) sem poder esquivar de novo.
const DODGE_COOLDOWN := 2.5

## O invocador chama um esqueleto a cada tantos segundos, com este limite por
## sala: vivos ao mesmo tempo e no total.
const SUMMON_INTERVAL := 5.0
const SUMMON_MAX_ALIVE := 3
const SUMMON_MAX_TOTAL := 6


static func of(kind: String) -> Dictionary:
	return KINDS.get(kind, KINDS["minion"])


## A vida com a dificuldade (para cima).
static func health_at(kind: String, difficulty: float) -> int:
	return ceili(float(of(kind)["health"]) * difficulty)


## Um dano da tabela com a dificuldade (para baixo, nunca menos de 1).
static func scaled_damage(base: float, difficulty: float) -> int:
	return maxi(floori(base * difficulty + 0.0001), 1)


static func damage_at(kind: String, difficulty: float) -> int:
	return scaled_damage(float(of(kind)["damage"]), difficulty)


## A chance de esquivar de um golpe (0 para quem não esquiva).
static func dodge_chance(kind: String) -> float:
	return float(of(kind).get("dodge", 0.0))


## O dano pelas costas; quem não tem usa o dano normal.
static func backstab_at(kind: String, difficulty: float) -> int:
	var stats := of(kind)
	return scaled_damage(float(stats.get("backstab", stats["damage"])), difficulty)
