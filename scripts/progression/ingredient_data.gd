class_name IngredientData
extends Resource
## Um ingrediente da despensa. Os comuns o fornecedor vende por moedas; os
## raros (supplier_price 0) só vêm da masmorra.

@export var id: String
@export var name: String
## Preço de uma unidade no fornecedor. 0 quer dizer que ele não vende.
@export var supplier_price := 0


func sold_by_supplier() -> bool:
	return supplier_price > 0
