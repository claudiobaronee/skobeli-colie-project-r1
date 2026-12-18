---
name: escrever-pedido
description: Transforma uma ideia solta para o Restaurante Pequeno ("quero que tenha X", "e se o cliente...") num pedido claro antes de escrever código. Use quando o pedido for vago, misturar várias ideias ou não disser como o jogador percebe a mudança.
---

# Escrever um pedido claro

Antes de codar uma ideia vaga, transforme-a num pedido que caiba num PR.

## 1. Entender o que já existe

Leia o `README.md` (regras atuais) e, se a ideia mexe numa parte específica, o arquivo
dela em `scripts/salao/`. Muitas ideias já existem em parte; diga isso ao autor.

## 2. Perguntar só o que falta

Faça no máximo 5 perguntas, todas de uma vez, e só as que mudam o resultado. Ofereça
uma resposta sugerida em cada uma para o autor poder só dizer "pode ser". Bons temas:

- O que o jogador vê, ouve ou aperta de diferente?
- Quando acontece (fila, mesa, cozinha, pia, fim do turno)?
- Muda dinheiro, paciência, gorjeta ou o resumo final?
- Precisa de modelo ou animação nova, ou dá com o que há em `assets/`?
- Como saber que ficou bom (o que testar jogando)?

Se a ideia tiver várias partes independentes, proponha dividir em pedidos separados e
comece pela menor que já dá para jogar.

## 3. Devolver o pedido

Use exatamente este formato, em português:

```
## Objetivo
Uma frase: o que o jogador ganha com isso.

## Como funciona no jogo
- Passos do ponto de vista do jogador, na ordem do turno.

## Controles e HUD
- Teclas novas ou alteradas (registradas com _add_key_action).
- O que aparece no HUD ou sobre a mesa/fila.

## Números
| Constante | Valor | Arquivo |

## Fora do escopo
- O que fica para depois.

## Pronto quando
- [ ] Critérios que dá para conferir jogando um turno.
- [ ] README atualizado.
- [ ] verificar-godot sem erros.
```

Mostre o pedido e espere o "ok" antes de implementar.
