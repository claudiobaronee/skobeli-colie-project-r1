class_name PieceData
extends Resource
## Uma peça do modo de construir: parede, porta, piso, móvel ou enfeite. O jogador
## a escolhe no catálogo (BuildPanel) e a põe no terreno dele (BuildMode). O
## desenho de cada uma sai de `look`, em PieceModels, e as regras de encaixe do
## `kind`, em BuildRules.

## WALL, WINDOW e DOOR ficam nas bordas da grade de 2 m; FLOOR ocupa um quadrado
## dela; FURNITURE e RUG ocupam `size` quadrados de 1 m (o tapete não impede de
## passar nem de pôr móvel em cima); HANG se pendura numa parede.
enum Kind { WALL, WINDOW, DOOR, FLOOR, FURNITURE, RUG, HANG }

@export var id: String
@export var name: String
@export_multiline var description: String
@export var kind := Kind.FURNITURE
## O desenho (PieceModels.make).
@export var look: String
## Largura e fundo em metros (só FURNITURE e RUG).
@export var size := Vector2i.ONE
## Altura do que colide, em metros.
@export var height := 1.0
@export var cost := 20
## id do mineral (madeira, pedra, minérios) -> unidades.
@export var materials: Dictionary = {}
## Onde ela pode ficar: em qualquer parte, dentro (entre paredes) ou no quintal.
enum Place { ANYWHERE, INSIDE, OUTSIDE }
@export var place := Place.ANYWHERE
## Vem com o restaurante e só há uma: muda de lugar, mas não se compra nem se desmonta.
@export var unique := false
## Lugares, se é uma mesa.
@export var seats := 0
## Soma de estrelas que a compra pede.
@export var min_reputation := 0
## Quanto do tempo normal a cozinha leva com ela (0,75 = 25% mais rápido).
@export var prep_multiplier := 1.0
## Pontos de conforto: cada um vale 1% de gorjeta (GameState.comfort).
@export var comfort := 0
## Uma parede baixa separa, mas não fecha o lugar nem segura o barulho.
@export var low := false
## O que ela faz no turno: "cozinha", "pia", "barril", "chaleira", "lousa",
## "manequim", "fogao" ou "mesa".
@export var role := ""


func is_edge() -> bool:
	return kind == Kind.WALL or kind == Kind.WINDOW or kind == Kind.DOOR


## Impede de passar e de pôr outro móvel no mesmo lugar.
func is_solid() -> bool:
	return kind == Kind.FURNITURE or kind == Kind.WALL or kind == Kind.WINDOW
