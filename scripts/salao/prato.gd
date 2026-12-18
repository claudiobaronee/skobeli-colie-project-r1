class_name Prato
extends RefCounted
## Um prato do cardápio: quanto tempo a cozinha leva para prepará-lo,
## quanto custa por pessoa e qual modelo aparece no balcão e na mesa.

var nome: String
var tempo_de_preparo: float
## Preço por pessoa do grupo.
var preco: int
## Nome do modelo em assets/kaykit_restaurant, sem extensão.
var modelo: String
var escala_modelo: float


func _init(p_nome: String, p_tempo_de_preparo: float, p_preco: int, p_modelo: String, p_escala_modelo: float = 0.22) -> void:
	nome = p_nome
	tempo_de_preparo = p_tempo_de_preparo
	preco = p_preco
	modelo = p_modelo
	escala_modelo = p_escala_modelo
