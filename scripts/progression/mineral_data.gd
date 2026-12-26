class_name MineralData
extends Resource
## O que sai de um bloco de rocha minerado na masmorra (RockMass). A pedra
## sai de todo bloco; um minério (carvão, ferro...) é outro .tres em
## data/minerals/, listado no Catalog: o bloco que tem o veio dele
## (DungeonLayout._add_veins) dá o minério no lugar da pedra.

@export var id: String
@export var name: String
@export var icon: Texture2D
## Quanto de "força de mineração" (ToolData.mining_power) é preciso para
## quebrar um bloco com este veio; a espada velha tira 1 por golpe.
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
## A ferramenta mínima (ToolData.mining_tier) que quebra o bloco: 0 qualquer
## coisa, 1 picareta de pedra, 2 de bronze, 3 de ferro, 4 de prata.
@export var min_tier := 0
## Não é da masmorra: vem da floresta (a madeira). Fica guardado junto.
@export var outdoors := false
## O que cai no lugar dele ("" ele mesmo). As rochas duras em volta das câmaras
## seladas (granito, basalto, obsidiana) dão pedra comum.
@export var drops := ""


## O id do que vai para a mochila.
func drop_id() -> String:
	return drops if drops != "" else id


func roll_yield(rng: RandomNumberGenerator) -> int:
	return rng.randi_range(min_yield, maxi(min_yield, max_yield))
