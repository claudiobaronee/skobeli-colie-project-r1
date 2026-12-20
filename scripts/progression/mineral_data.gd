class_name MineralData
extends Resource
## O que sai de um bloco de rocha minerado na masmorra (MineableRock). Por
## enquanto só existe a pedra, que sai de todo bloco. Um minério novo (ferro,
## prata...) é outro .tres em data/minerals/, listado no Catalog: o bloco que
## tem o veio dele (DungeonLayout.vein_for) dá a pedra e mais o minério.

@export var id: String
@export var name: String
@export var icon: Texture2D
## Golpes de espada para quebrar um bloco com este veio (a pedra pura usa a
## da pedra).
@export var hardness := 4
## Quantas unidades um bloco dá, sorteado entre os dois.
@export var min_yield := 1
@export var max_yield := 2
## A cor das pintas do veio na rocha; transparente na pedra, que não tem veio.
@export var vein_color := Color(0.0, 0.0, 0.0, 0.0)
## De que nível da masmorra (DungeonLevels) o veio começa a aparecer e a
## chance de um bloco ter este veio. A pedra não tem veio (chance 0).
@export var min_level := 1
@export_range(0.0, 1.0) var vein_chance := 0.0


func roll_yield(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(min_yield, maxi(min_yield, max_yield))
