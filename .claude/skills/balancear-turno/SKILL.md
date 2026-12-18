---
name: balancear-turno
description: Mapa dos números que controlam a dificuldade e a economia do Restaurante Pequeno (preços, tempos de preparo, paciência, gorjeta, duração do turno, mesas, tamanho dos grupos). Use para deixar o jogo mais fácil, difícil, curto ou lucrativo, ou ao mexer em qualquer um desses valores.
---

# Balancear o turno

## Onde estão os números

| O que | Constante | Arquivo |
| --- | --- | --- |
| Pratos, preparo (s) e preço por pessoa | `Cardapio.padrao()` | `scripts/salao/cardapio.gd` |
| Preferência de prato por perfil | `escolher_para` | `scripts/salao/cardapio.gd` |
| Duração do turno (s) | `SHIFT_DURATION` | `scripts/restaurant_demo.gd` |
| Lugares por mesa | `TABLE_CAPACITIES` | `scripts/restaurant_demo.gd` |
| Chance de grupo de 1 a 4 pessoas | `PARTY_SIZE_WEIGHTS` | `scripts/restaurant_demo.gd` |
| Tamanho máximo da fila | `MAX_QUEUE_SIZE` | `scripts/restaurant_demo.gd` |
| Alcance para interagir (m) | `INTERACTION_RANGE` | `scripts/restaurant_demo.gd` |
| Paciência por perfil (s) | `PACIENCIA_COM_PRESSA`, `PACIENCIA_TRANQUILO` | `scripts/salao/grupo_de_clientes.gd` |
| Gorjeta máxima (fração da conta) | `GORJETA_MAXIMA` | `scripts/salao/grupo_de_clientes.gd` |
| Tempo comendo e saindo (s) | `TEMPO_COMENDO`, `TEMPO_SAINDO` | `scripts/salao/mesa.gd` |

Antes de mudar, confira com `grep` se o nome ainda é esse; o código muda.

## Como mudar

1. Diga ao usuário o efeito esperado antes de editar ("paciência 22→28 s deixa os grupos
   com pressa 27% mais tolerantes").
2. Mude uma coisa por vez quando o objetivo for "sentir" o jogo; várias juntas escondem
   qual delas fez diferença.
3. Atualize o `README.md` no mesmo commit: a tabela do cardápio, os "dois minutos" do turno,
   o número de mesas e lugares e a gorjeta de "até 30%" aparecem lá.
4. Rode `verificar-godot`.

## Contas úteis

- Conta da mesa = preço do prato × pessoas do grupo.
- Gorjeta = conta × `GORJETA_MAXIMA` × fração de paciência que sobrou.
- A paciência enche ao sentar e de novo ao pedir, com extra igual ao preparo do prato.
  Pratos mais lentos não punem sozinhos; o que pune é o garçom demorar.
