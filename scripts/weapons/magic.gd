class_name Magic
extends RefCounted
## As magias dos cajados (ToolData.spell), sem nada de cena: o que cada uma
## gasta, a cor, o som e a força. Quem lança é Ranged, quem voa é Shot e o
## brilho vem de SpellFx.
##
## - Fogo: uma bola que explode, pega todos em volta e deixa queimando.
## - Gelo: três estilhaços em leque que deixam o alvo lento.
## - Trovão: um raio que cai na hora no alvo da mira e pula para os de perto.
## - Lua: três luas crescentes que procuram os inimigos e curam quem lançou.

const MAX_MANA := 100.0
## Quanto volta por segundo.
const MANA_REGEN := 9.0

const SPELLS := {
	"fogo": {"about": "Bola de fogo que explode e deixa queimando", "mana": 20, "cooldown": 0.75, "color": Color("ff8a2a"), "sound": "magia_fogo"},
	"gelo": {"about": "Três estilhaços que deixam o alvo lento", "mana": 16, "cooldown": 0.6, "color": Color("7fd6ff"), "sound": "magia_gelo"},
	"trovao": {"about": "Raio que pula de um inimigo para outro", "mana": 26, "cooldown": 0.8, "color": Color("ffe88a"), "sound": "magia_trovao"},
	"lua": {"about": "Três luas que perseguem e curam você", "mana": 32, "cooldown": 1.0, "color": Color("b9a4ff"), "sound": "magia_lua"},
}

const FIRE_RADIUS := 2.6
## Quantas vezes o fogo tira 1 de vida depois do golpe.
const BURN_TICKS := 3
const CHILL_TIME := 3.5
const ICE_SHARDS := 3
const THUNDER_REACH := 14.0
## Até onde o raio pula, e em quantos inimigos no total.
const THUNDER_JUMP := 5.5
const THUNDER_TARGETS := 4
const MOONS := 3
const MOON_SIGHT := 12.0
## Corações que cada lua que acerta devolve.
const MOON_HEAL := 0.25


static func color_of(spell: String) -> Color:
	return SPELLS[spell]["color"] if SPELLS.has(spell) else Color.WHITE
