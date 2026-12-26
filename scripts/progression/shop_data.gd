class_name ShopData
extends Resource
## A loja de um morador do vilarejo. Ele fica parado na frente do lugar (Town), e
## E perto dele abre a banca (ShopPanel). Cada coisa tem um limite por dia
## (GameState.shop_left), e o estoque volta no dia seguinte.

@export var id: String
@export var name: String
## Onde fica o dono (a chave de Town.spots).
@export var place: String
## Onde o vendedor fica, para os avisos ("no celeiro").
@export var where := ""
@export var owner_name: String
## O modelo do dono, em assets/kaykit_customers/characters.
@export var owner_model := "Rogue.glb"
@export_multiline var greeting: String
## O que se vende, na ordem da banca: {"item": id de ingrediente, mineral,
## ferramenta ou receita, "amount": quantos vêm, "price", "daily": quantas vezes
## por dia}.
@export var goods: Array = []
