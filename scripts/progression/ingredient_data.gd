class_name IngredientData
extends Resource
## Um ingrediente da despensa. Os comuns o fornecedor vende por moedas; os
## raros (supplier_price 0) vêm da masmorra, da floresta ou do rio.

@export var id: String
@export var name: String
## Preço de uma unidade no fornecedor. 0 quer dizer que ele não vende.
@export var supplier_price := 0
## Onde se acha fora da masmorra: "floresta", "rio" ou "" (em nenhum dos dois).
@export var place := ""


func sold_by_supplier() -> bool:
	return supplier_price > 0


## De onde vem o que o fornecedor não vende: "da floresta", "do rio" ou
## "da masmorra".
func origin() -> String:
	return String({"floresta": "da floresta", "rio": "do rio"}.get(place, "da masmorra"))
