---
name: componente-do-salao
description: Padrão para criar ou alterar classes de regra de jogo em scripts/salao do Restaurante Pequeno (Mesa, Fila, GrupoDeClientes, Pedido, Prato, Cardapio). Use ao adicionar um conceito novo ao salão (ex. reserva, cliente VIP, sobremesa) ou ao tirar lógica do restaurant_demo.gd.
---

# Componentes do salão

A lógica do salão fica em `scripts/salao/`, uma classe por arquivo. O
`restaurant_demo.gd` monta a cena e liga os componentes; ele não deve ganhar regra nova.

## Esqueleto

Leia `scripts/salao/mesa.gd` antes: ele é o modelo. Um componente novo segue isto:

```gdscript
class_name Reserva
extends RefCounted
## Uma frase dizendo o que é. Se tiver estados, desenhe o fluxo:
##
##   PENDENTE -> CONFIRMADA -> USADA

signal reserva_expirou(reserva: Reserva)

enum Estado { PENDENTE, CONFIRMADA, USADA }

const TEMPO_DE_TOLERANCIA := 10.0
const TRANSICOES := {
	Estado.PENDENTE: [Estado.CONFIRMADA],
	Estado.CONFIRMADA: [Estado.USADA],
	Estado.USADA: [],
}

var estado := Estado.PENDENTE


func _init(p_mesa: Mesa) -> void:
	pass


## Avança o tempo; chamada pelo demo em _process.
func atualizar(delta: float) -> void:
	pass


func _mudar_estado(novo_estado: Estado) -> void:
	if novo_estado not in TRANSICOES[estado]:
		push_error("Reserva: transição inválida %s -> %s" % [
			Estado.keys()[estado], Estado.keys()[novo_estado]
		])
		return
	estado = novo_estado
```

`mesa.gd` também chama `_ao_entrar(novo_estado)` depois de mudar, para disparar o que
cada estado faz ao começar; use o mesmo jeito quando precisar.

## Regras

- `class_name` em PascalCase português; arquivo em snake_case (`grupo_de_clientes.gd`).
- `extends RefCounted` para lógica. Se precisar de visual, receba o `Node3D` pai num
  método (como `GrupoDeClientes.sentar(pai, ...)`) e guarde só os nós que criou.
- Parâmetros do construtor com prefixo `p_`.
- Tudo tipado. Métodos privados com `_`.
- Números de jogo em `const` no topo, em MAIÚSCULAS, com `##` explicando a unidade.
- Avise o demo por `signal`; não guarde referência ao demo nem chame `get_tree()`.
- O tempo entra por `atualizar(delta)`, chamado pelo demo; não use `Timer` nem `await`.

## Ligar no demo

1. Crie a instância em `_ready` ou no ponto do turno onde ela nasce.
2. Conecte os sinais a métodos `_on_<sinal>` do demo.
3. Chame `atualizar(delta)` no `_process`, junto dos outros componentes.
4. Se tiver tecla nova, registre com `_add_key_action` e documente no README.

Ao terminar, rode a skill `verificar-godot` e atualize o README se o jogador percebe
a mudança.
