class_name PropertyData
extends Resource
## Uma propriedade da cidade que o jogador compra do dono: a taverna, as lojas,
## as casas e a mansão. O dono fica parado na frente do lugar (Town), e E perto
## dele abre a conversa (TownPanel). O preço sobe a cada compra
## (GameState.property_price), e cada uma dá alguma coisa todo dia ou para sempre.

@export var id: String
@export var name: String
## Onde fica o dono (a chave de Town.spots). A taverna e a mansão são do mesmo dono.
@export var place: String
@export var owner_name: String
## O modelo do dono, em assets/kaykit_customers/characters.
@export var owner_model := "Rogue.glb"
## O que o dono diz antes de vender e depois.
@export_multiline var pitch: String
@export_multiline var sold_line: String
## O que ela dá, em texto, para o painel.
@export_multiline var benefit: String
@export var price := 1000
## Soma de estrelas dos turnos que o dono pede para vender.
@export var min_reputation := 0
## Só se vende depois de comprada a taverna.
@export var needs_tavern := true
## Só se vende depois de todas as outras.
@export var last := false
@export_group("O que dá")
## Moedas no fim de cada dia.
@export var daily_coins := 0
## id do ingrediente ou mineral -> unidades no fim de cada dia.
@export var daily_goods: Dictionary = {}
## Quanto o fornecedor desconta (0,25 = 25%).
@export var supplier_discount := 0.0
## Grupos de clientes a mais por turno.
@export var extra_groups := 0
