class_name UpgradeData
extends Resource
## Uma melhoria que o cofre compra no baú de melhorias. Cada uma pede moedas
## e uma reputação mínima. As mesas podem ser compradas várias vezes e o
## jogador escolhe onde ficam; as da cozinha são compradas uma vez só.

enum Kind { TABLE, KITCHEN }

@export var id: String
@export var name: String
@export_multiline var description: String
@export var cost := 50
## Soma de estrelas dos turnos necessária para comprar.
@export var min_reputation := 0
@export var kind := Kind.TABLE
@export_group("Mesa")
@export var table_capacity := 2
@export_group("Cozinha")
## Multiplica o tempo de preparo de todos os pratos (0,75 = 25% mais rápido).
@export var prep_multiplier := 1.0
