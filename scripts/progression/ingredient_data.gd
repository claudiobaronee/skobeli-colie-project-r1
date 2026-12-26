class_name IngredientData
extends Resource
## Um ingrediente da despensa. Os comuns (`common`) os vendedores da vila sempre
## têm; os outros vêm da masmorra, da floresta ou do rio, e a vila vende pouco.

@export var id: String
@export var name: String
## Dá para comprar na vila todo dia, sem ir buscar.
@export var common := false
## Por quantos dias ele serve, contando o dia em que chegou. 0: não estraga.
@export var keeps := 0
## Onde se acha fora da masmorra: "floresta", "rio" ou "" (em nenhum dos dois).
@export var place := ""


## De onde vem o que não é comum: "da floresta", "do rio" ou
## "da masmorra".
func origin() -> String:
	return String({"floresta": "da floresta", "rio": "do rio"}.get(place, "da masmorra"))
