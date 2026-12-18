class_name Dish
extends RefCounted
## Um prato do cardápio: quanto tempo a cozinha leva para prepará-lo,
## quanto custa por pessoa e qual modelo aparece no balcão e na mesa.

var name: String
var prep_time: float
## Preço por pessoa do grupo.
var price: int
## Nome do modelo em assets/kaykit_restaurant, sem extensão.
var model: String
var model_scale: float


func _init(p_name: String, p_prep_time: float, p_price: int, p_model: String, p_model_scale: float = 0.22) -> void:
	name = p_name
	prep_time = p_prep_time
	price = p_price
	model = p_model
	model_scale = p_model_scale
