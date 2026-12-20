# Restaurante Pequeno

Jogo de gerenciamento de salão de restaurante em **Godot 4.7** (3D, renderizador
Forward+ no desktop e GL Compatibility no mobile), escrito em **GDScript**. O jogador é o garçom: acomoda os grupos da fila
nas mesas, anota os pedidos, leva os pratos do balcão, recolhe a louça e a deixa na pia,
num turno de dois minutos que termina com o resumo de caixa e gorjetas. O `README.md`
descreve as regras, os controles e o cardápio.

## Código

- `main.tscn` + `scripts/restaurant_demo.gd`: a cena e o script principal (montagem do
  salão, garçom, turno e interações).
- `scripts/dining_room/`: as regras do salão em classes pequenas: `GuestQueue` (fila e
  paciência), `GuestGroup`, `Table`, `Order`, `Menu` e `Dish` (cardápio) e `DustCloud`.
- `scripts/progression/`: o progresso entre dias. `GameState` (estático, sem autoload) guarda cofre,
  reputação (soma das estrelas e as dos últimos dias, que dão a avaliação calculada por `Reputation`), despensa, receitas conhecidas, quadro do cardápio, melhorias e onde fica cada mesa, e salva em
  `user://save_1.json`; `RecipeData`, `IngredientData` e `UpgradeData` são os Resources de `data/`, que o
  `Catalog` carrega.
- `scripts/ui/`: o HUD (`Hud`), os balões sobre mesas e grupos (`WorldBubble`), os ícones
  (`UiIcons`) o menu do Esc (`PauseMenu`) e os painéis da taverna antes do turno (`TavernPanel`, com a
  lousa do cardápio `MenuPanel` e o baú de melhorias `UpgradePanel`).
- `scripts/settings/`: `GameSettings`, as teclas e a câmera que o jogador escolhe no menu,
  salvas em `user://configuracoes.cfg`. As teclas padrão ficam em `GameSettings.DEFAULT_KEYS`;
  ação nova aparece sozinha no menu, dê um nome a ela em `GameSettings.ACTION_LABELS`.
- `dungeon.tscn` + `scripts/dungeon/`: a masmorra, que se desce pela boca de caverna do salão de pedra, em frente à porta da taverna.
  A armadura: `ArmorData` (Resources em `data/armor/`, listados no `Catalog` com os sets em
  `Catalog.ARMOR_SETS`), a coleção e o que está vestido em `GameState` (`armor_stats()` soma os bônus),
  `ArmorLook` (`scripts/world/`) veste os bonecos com as malhas KayKit e `ArmorPanel` é o manequim.
  `DungeonLayout` gera a planta do andar a partir de uma semente (`GameState.dungeon_seed()`),
  `DungeonFloor` monta as peças (e as pedras onde os rogues se escondem), `Explorer` é o herói com espada, `SkeletonEnemy` os inimigos
  (vida, dano e velocidade de cada um ficam só em `EnemyStats`),
  `LootPickup` o saque, `IceBolt` a bola de gelo do mago, `DungeonHud` o HUD e `DungeonRun` a expedição (tocha, mochila e a volta
  com `GameState.bring_home`). `DungeonLevels` lista os níveis (dificuldade, o que os libera), e
  `DungeonLevelPanel` (`scripts/ui/`) é a escolha na boca da caverna.
- `scripts/world/follow_camera.gd`: a câmera em primeira pessoa (nos olhos do garçom e do explorador);
  `scripts/world/rig_animations.gd` põe as animações KayKit nos bonecos.
  `CaveDressing` (rocha, estalactites, fachos de luz com `light_shaft.gdshader` e poeira) veste a
  caverna.
- `assets/`: modelos KayKit (CC0), creditados em `ASSET_CREDITS.md`.

## Skills

`.claude/skills/` tem skills open source para desenvolvimento em Godot, design de jogos e
escrita de prompts. A lista, a origem e a licença de cada uma estão em
`.claude/skills/README.md`.

## Rodar e verificar

- Jogar: abrir `project.godot` no Godot 4.7 e apertar F5.
- Sem abrir o editor: `godot --headless --path . --import` e depois
  `godot --headless --path . --quit-after 180`, procurando `SCRIPT ERROR` na saída.
  Testes da progressão: `godot --headless --path . -s tests/test_progression.gd` e da masmorra:
  `-s tests/test_dungeon.gd` e da armadura: `-s tests/test_armor.gd` (saem com código 1 se algo falhar).
  As skills `godot-gdscript` e `godot-gdscript-headless-testing` detalham isso.

## Fluxo

- Uma branch e um PR por mudança.
- Assets novos só com licença compatível e crédito em `ASSET_CREDITS.md`.
