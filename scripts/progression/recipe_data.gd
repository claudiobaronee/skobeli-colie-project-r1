class_name RecipeData
extends Resource
## Uma receita do cardápio: quanto tempo a cozinha leva, quanto custa por
## pessoa, que modelo aparece no balcão e na mesa e quanto de cada
## ingrediente da despensa uma porção gasta.

@export var id: String
@export var name: String
@export var prep_time := 5.0
## Preço por pessoa do grupo.
@export var price := 10
## Nome do modelo em assets/kaykit_restaurant, sem extensão.
@export var model: String
@export var model_scale := 0.22
## Ícone do prato nos balões das mesas e nas mãos do atendente.
@export var icon: Texture2D
## id do ingrediente -> unidades gastas por porção.
@export var ingredients: Dictionary[String, int] = {}
## 1 = começa sabendo; 2 ou mais = a receita vem da masmorra.
@export var tier := 1
## O ingrediente que ensina a receita na primeira vez que se acha ("" nenhum).
@export var learned_from := ""
## A receita sai do baú das ruínas.
@export var from_ruins := false
## Uma bebida (o chá): não vai para a lousa, e uma porção serve o grupo todo.
@export var drink := false


## Como se descobre a receita, para as dicas.
func where_to_learn() -> String:
	if from_ruins:
		return "Dizem que o pergaminho está nas ruínas, do outro lado do rio."
	if learned_from != "":
		var ingredient := Catalog.ingredient(learned_from)
		return "Se aprende ao achar um ingrediente novo %s." % (ingredient.origin() if ingredient != null else "")
	return "Dizem que o pergaminho está na masmorra."


## Quantas porções a despensa dá para fazer.
func portions_in(pantry: Dictionary) -> int:
	var best := 1 << 30
	for ingredient_id in ingredients:
		var per_portion: int = ingredients[ingredient_id]
		if per_portion <= 0:
			continue
		best = mini(best, int(pantry.get(ingredient_id, 0)) / per_portion)
	return 0 if best == 1 << 30 else best
