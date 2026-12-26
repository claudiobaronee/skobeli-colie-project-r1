class_name UpgradeData
extends Resource
## Uma melhoria que o cofre compra no baú de melhorias. Cada uma pede moedas
## e uma reputação mínima. As mesas podem ser compradas várias vezes e o
## jogador escolhe onde ficam; as da cozinha e as ampliações do salão são
## compradas uma vez só.

enum Kind { TABLE, KITCHEN, EXPANSION }

@export var id: String
@export var name: String
@export_multiline var description: String
@export var cost := 50
## O que mais ela gasta: id do mineral (a madeira) -> unidades.
@export var materials: Dictionary = {}
## Soma de estrelas dos turnos necessária para comprar.
@export var min_reputation := 0
@export var kind := Kind.TABLE
@export_group("Mesa")
@export var table_capacity := 2
@export_group("Cozinha")
## Multiplica o tempo de preparo de todos os pratos (0,75 = 25% mais rápido).
@export var prep_multiplier := 1.0
@export_group("Ampliação")
## Quantos metros o salão cresce para a direita (eixo x).
@export var room_extra := 0.0
## Quantas mesas a mais cabem no salão depois da ampliação.
@export var extra_tables := 0
## A melhoria que precisa ser comprada antes desta ("" se nenhuma).
@export var requires := ""
