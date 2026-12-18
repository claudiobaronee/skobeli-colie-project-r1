class_name Cardapio
extends RefCounted
## Os pratos que a cozinha sabe fazer. Pratos rápidos são baratos; os
## demorados rendem mais, mas gastam a paciência de quem espera.

var pratos: Array[Prato] = []


static func padrao() -> Cardapio:
	var cardapio := Cardapio.new()
	cardapio.pratos.append(Prato.new("Hambúrguer", 4.0, 10, "food_burger", 0.22))
	cardapio.pratos.append(Prato.new("Prato executivo", 7.0, 16, "food_dinner", 0.2))
	cardapio.pratos.append(Prato.new("Jantar especial", 11.0, 24, "food_dinner", 0.26))
	return cardapio


## Escolhe o prato de um grupo. Quem está com pressa prefere o que sai
## rápido; quem está tranquilo prefere os pratos mais caros.
func escolher_para(perfil: String) -> Prato:
	var pesos: Array[float] = []
	var total := 0.0
	for indice in range(pratos.size()):
		var peso := float(pratos.size() - indice) if perfil == GrupoDeClientes.PERFIL_COM_PRESSA else float(indice + 1)
		pesos.append(peso)
		total += peso
	var sorteio := randf() * total
	for indice in range(pratos.size()):
		sorteio -= pesos[indice]
		if sorteio <= 0.0:
			return pratos[indice]
	return pratos[pratos.size() - 1]
