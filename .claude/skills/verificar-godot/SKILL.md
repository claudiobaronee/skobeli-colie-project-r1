---
name: verificar-godot
description: Verifica o Restaurante Pequeno sem abrir o editor - importa o projeto, checa a sintaxe de cada script GDScript e roda o jogo alguns segundos procurando erros. Use depois de editar qualquer .gd, .tscn ou project.godot, e antes de abrir um PR.
---

# Verificar o projeto com o Godot headless

## Achar o Godot

O script usa, nesta ordem: a variável `GODOT`, depois `godot` no PATH. No Windows
(Git Bash), aponte para o executável de console, que mostra a saída no terminal:

```bash
export GODOT="/c/caminho/Godot_v4.7.2-stable_win64_console.exe"
```

Se não houver Godot nesta máquina, diga isso ao usuário e não finja que verificou.
A versão precisa ser 4.7.x (`"$GODOT" --version`).

## Rodar

Da raiz do projeto:

```bash
bash .claude/skills/verificar-godot/verificar.sh
```

O script faz três passos e sai com código diferente de 0 se algo falhar:

1. `--import`: recria `.godot/` (necessário para `class_name` resolver).
2. `--check-only --script` em cada `.gd`: pega erros de sintaxe e de tipo.
3. Roda a cena principal por ~3 s (`--quit-after`) e procura `SCRIPT ERROR` e `ERROR:`
   na saída: pega erros que só aparecem no `_ready` e nos primeiros quadros.

## Limites

- `--check-only` não acusa chamada a método inexistente em variável sem tipo; tipar
  variáveis faz o checador pegar mais erros.
- A rodada curta não joga o turno. Para mudanças de jogabilidade, peça ao usuário para
  jogar um turno (F5) e conferir os itens "Pronto quando" do pedido.
- Não há testes automatizados ainda. Para criar, use a skill
  `godot-gdscript-headless-testing` do pacote godot.
