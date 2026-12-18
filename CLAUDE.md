# Projeto Godot

Jogo em **Godot 4.7** (renderizador GL Compatibility), escrito em **GDScript**. A ideia do
jogo ainda está em aberto; o `README.md` descreve o protótipo atual.

## Skills

`.claude/skills/` tem skills open source para desenvolvimento em Godot, design de jogos e
escrita de prompts. A lista, a origem e a licença de cada uma estão em
`.claude/skills/README.md`.

## Rodar e verificar

- Jogar: abrir `project.godot` no Godot 4.7 e apertar F5.
- Sem abrir o editor: `godot --headless --path . --import` e depois
  `godot --headless --path . --quit-after 180`, procurando `SCRIPT ERROR` na saída.
  As skills `godot-gdscript` e `godot-gdscript-headless-testing` detalham isso.

## Fluxo

- Uma branch e um PR por mudança.
- Assets novos só com licença compatível e crédito em `ASSET_CREDITS.md`.
