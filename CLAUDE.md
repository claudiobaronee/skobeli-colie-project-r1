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
  paciência), `GuestGroup`, `Table`, `Order`, `Menu` e `Dish` (cardápio), `OrderOdds` (a chance de cada pedido, em regras que multiplicam o peso do prato), `Drink` (cerveja e chá: `BeerMug` e `TeaCup`), `ServingStreak` (o combo de servir depressa) e `DustCloud`.
- `scripts/progression/`: o progresso entre dias. `GameState` (estático, sem autoload) guarda cofre,
  reputação (soma das estrelas e as dos últimos dias, que dão a avaliação calculada por `Reputation`; a soma é a fama, `Reputation.FAME`, que deixa os clientes mais exigentes), o plano do dia (`DayPlan`: o prato em alta, o evento e a hora do rush; `Traffic`, em regras, diz quantos grupos vêm e quando), despensa (o que chega entra por `store`, que guarda o dia; o que passa de `IngredientData.keeps` dias estraga no `finish_day`), minerais (pedra e minérios), ferramentas e a barra de 1 a 9, receitas conhecidas, quadro do cardápio, os pedaços do terreno e o que está construído, e salva em
  `user://save_1.json` (pelo editor, F5 ou F6, sempre um jogo novo em `user://save_editor.json`); `RecipeData`, `IngredientData`, `ShopData`, `MineralData` e `ToolData` são os Resources de `data/`, que o
  `Catalog` carrega.
- As lojas: `ShopData` (Resources em `data/shops/`, listados no `Catalog`) é o que cada morador vende e quanto por dia; `GameState` guarda o que já se comprou hoje (`shop_sold`, `buy_good`); `Story` (`scripts/progression/`) tem as cartas e o objetivo, e `FirstDays` o que abre em cada um dos primeiros dias (`is_open`, `complete`);
  `Town` (`scripts/world/`) põe os vendedores na frente dos lugares do `Village` (mudou uma casa de lugar, mude em `Town.spots`); `ShopPanel` é a banca e `LetterPanel` a carta (`scripts/ui/`). Não há mais compra da cidade, aluguel nem dívida.
- `scripts/building/`: o restaurante é todo feito de peças, num terreno de 24 por 24 m em nove pedaços (`GameState.parcels`, `buy_parcel`). `PieceData` (Resources em `data/pieces/`, listados no `Catalog`) é a peça: `role` diz para que serve no turno (cozinha, pia, barril, mesa...), `place` se fica dentro ou fora e `unique` se vem com o restaurante. `BuildRules` são as regras puras (encaixe na grade, arrasto, o que não cabe, salas fechadas, caminho livre, o que falta para abrir), `PieceModels` os modelos, `RoofShape` o telhado de qualquer formato, `BuildSite` o terreno montado (`refresh`, o sinal `rebuilt`, `find_role`, a porta da rua) e `BuildMode` o jogador construindo visto de cima, com a barra `BuildPanel` (`scripts/ui/`). O que está construído é a lista `GameState.building`, que começa em `START_BUILDING`;
  `restaurant_demo.gd` refaz as mesas do turno a partir dela (`_sync_tables`) e acha o balcão, a pia e o resto pelo papel (`_distance_to_role`, `_counter_spot`), nunca por posição fixa.
- `scripts/ui/`: o HUD (`Hud`), os balões sobre mesas e grupos (`WorldBubble`), os ícones
  (`UiIcons`) o menu do Esc (`PauseMenu`) e os painéis da taverna antes do turno (`TavernPanel`, com a
  lousa do cardápio `MenuPanel`).
- `scripts/audio/sfx.gd` (`Sfx`): todos os sons, por nome de arquivo (`Sfx.play("moeda")`), a música e o burburinho; os `.wav` de
  `assets/audio/` saem de `tools/gerar_sons.js` e som novo entra lá.
- `scripts/settings/`: `GameSettings`, as teclas, a câmera e os volumes que o jogador escolhe no menu,
  salvas em `user://configuracoes.cfg`. As teclas padrão ficam em `GameSettings.DEFAULT_KEYS`;
  ação nova aparece sozinha no menu, dê um nome a ela em `GameSettings.ACTION_LABELS`.
- `dungeon.tscn` + `scripts/dungeon/`: a masmorra, que se desce pela boca de caverna do morro do vilarejo, em frente à porta da taverna.
  As eras (`Era`, em `scripts/progression/`): Pedra, Bronze, Ferro e Prata. O campo `era` de `ToolData` e `ArmorData` diz a aba da bancada, e a picareta de uma era quebra (`mining_tier`) o minério (`min_tier`) da seguinte.
  A armadura: `ArmorData` (Resources em `data/armor/`, listados no `Catalog` com os sets em
  `Catalog.ARMOR_SETS`), a coleção e o que está vestido em `GameState` (`armor_stats()` soma os bônus),
  `ArmorLook` (`scripts/world/`) veste os bonecos com as malhas KayKit e `ArmorPanel` é o manequim.
  `DungeonLayout` gera a planta do andar a partir de uma semente (`GameState.dungeon_seed()`),
  com uma rede de cavernas naturais ligada à entrada (`layout.caverns` e `layout.cave`), as salas soltas dentro da rocha maciça (`layout.rock`: todo bloco que se cava, com o veio dele; os veios saem em `_add_veins`) e a câmara selada (`layout.vault`, cercada pela rocha `seal` do nível),
  `DungeonFloor` monta as peças (e as pedras onde os rogues se escondem), `CaveHalls` enfeita as cavernas, `RockMass` a rocha e o teto em voxels onde cada golpe abre uma cratera (surface nets por pedaços,
  rachaduras e pintas de minério em `scripts/world/rock_mass.gdshader`; minério novo é um `MineralData` em `data/minerals/`; as contas rodam em 4 threads, mais do que isso fica mais lento),
  `Explorer` é o herói (o que tem na mão é uma `ToolData` da barra de 1 a 9, em `data/tools/`; o craft fica em `GameState.craft` e na bancada lá fora, `WorkbenchPanel`; `HeldItem` anima o que está na mão e `ToolModels`, em `scripts/world/`, acende a magia na ponta dos cajados; `FirstPersonHand` é a mão com o braço (o modelo com esqueleto de `assets/godotxr_hands/`, com uma pose por `Pose`), `WaiterHands` as duas do garçom, e as formas em facetas feitas em código vêm de `LowPoly`), `SkeletonEnemy` os inimigos (esqueletos, o ranger e o bárbaro do
  KayKit e a aranha de `assets/opengameart_spider/`; vida, dano e velocidade de cada um ficam só em `EnemyStats`),
  `LibraryDressing` e `FloatingBooks` os livros e estantes do nível 5, `SkeletonKing` o chefe do nível 6 e `KingDressing` a coroa, o trono, os braseiros e os estandartes dele, `LootPickup` o saque, `IceBolt` a bola de gelo do mago, `DungeonHud` o HUD e `DungeonRun` a expedição (tocha, mochila e a volta
  com `GameState.bring_home`). `DungeonLevels` lista os níveis (dificuldade, o que os libera, os mobs, os guardas e o saque do baú, o chão especial), e
  `DungeonLevelPanel` (`scripts/ui/`) é a escolha na boca da caverna.
- `scripts/weapons/`: o que se usa na mão, igual em todo lugar. `ToolBelt` é a barra de 1 a 9 fora da masmorra (na masmorra é o `DungeonRun`), as duas com `GameState.hotbar` e `GameState.hand_slot`;
  `Ranged` o arco e os cajados na mão (puxar a corda, mana, lançar), `Shot` o que voa e o que ele acerta (`SkeletonEnemy` e `WildAnimal`, pelos grupos), `Magic` os números de cada magia, `SpellFx` os efeitos em partículas (com `Ribbon`, os rastros, e `magic_orb.gdshader`)
  e `Ailments` o fogo e o gelo que ficam no inimigo. Arma nova é uma `ToolData` em `data/tools/` listada no `Catalog`; as flechas (`Kind.ARROW`) ficam fora da barra, em `GameState.arrows()`. `Hotbar` e `AimHud` (`scripts/ui/`) são a barra e a mira na tela.
- `scripts/feel/`: as reações aos impactos, iguais em todo lugar. `GameFeelConfig` são os números, que se ajustam no inspetor em `data/game_feel.tres`; `GameFeel` a parada do tempo (só ele mexe em `Engine.time_scale`), o achatar dos modelos, a poeira e as lascas; `InputBuffer` guarda o botão apertado cedo. O tremor é da `FollowCamera` (`kick`, `kick_to`, `dip`). Só mexe em nó de desenho, nunca em corpo de colisão, e o que soma velocidade por passo tem de multiplicar por `delta`, senão a parada do tempo o aumenta.
- `scripts/wilds/`: a floresta e o rio a leste do vilarejo, para antes de abrir o salão. `WildsMap` é o mapa e as regras puras (onde nasce o quê, a trilha, a água, os peixes do dia e quanto cada coisa demora a voltar);
  `Wilds` a cena que `restaurant_demo.gd` atualiza (o alvo do E, o corte, a caça e a pesca com a ferramenta que o jogador pôs na mão); `WildTree`, `WildPlant` e `WildAnimal` as coisas da floresta, `WildRiver` o rio, a ponte e o trapiche,
  `Fishing` as regras da pesca, `WildModels` os bichos em código e `WildBow` o arco, com a corda que verga. O que já se tirou fica em `GameState.wilds_taken` (chave e dia, `wild_ready` e `take_wild`).
  Ingrediente de fora tem `place` ("floresta" ou "rio"); a receita se aprende por `learned_from`.
- `default_env.tres` é o `Environment` do vilarejo (céu, luz ambiente, tonemap, SSAO, glow, névoa volumétrica e color grading): mexa nele, não em código; o sol (`Sun`) e a luz fria (`CoolFillLight`) são nós da `main.tscn`. A masmorra monta o dela em `DungeonFloor`.
  `CharacterLook` (`scripts/world/`) dá o acabamento dos bonecos (fosco, com contorno), `VillageKit._stylize` o das casas e plantas, e `foliage.gdshader` varia a cor das folhas e da grama (com a `instance_color` que `VillageKit.scatter` sorteia por planta; o mato baixo é o `_build_undergrowth` do `Village`).
- O mundo pintado: `data/world_style.tres` (`WorldStyle`, em `scripts/world/`) tem as cores, o vento, a grama, a névoa de longe e a vida no ar, tudo no inspetor. Os shaders ficam em `shaders/stylized/` (`stylized_common.gdshaderinc` é o que todos dividem, com o vento e a cor do campo; árvore e casca usam o mesmo `style_tree_sway`, para a copa não se soltar) e o `foliage`, o `terrain` e o `triplanar_rock` de `scripts/world/` o incluem. `Meadow` planta o tapete de grama, as florzinhas, os vaga-lumes, a poeira e as folhas caindo (MultiMesh, movimento só na placa de vídeo); material novo passa por `WorldStyle.apply`. `WorldStyle` não pode citar o `VillageKit` (dependência em círculo).
- O mesmo estilo nas construções, nos interiores e nas cavernas: `data/ambience_style.tres` (`AmbienceStyle`, em `scripts/world/`) tem as cores e as luzes, tudo no inspetor. `PaintedMaterials` é a biblioteca de materiais (`painted_kit`, `painted_cloth`, `painted_flame`, `window_glow`, `chimney_smoke`, `crystal` e `glow_mushroom` em `shaders/stylized/`, mais a rocha de `rock_mass.gdshader`): material novo de construção, móvel ou caverna sai dela. `PropMesh` junta muitas formas numa malha só, com cor por vértice (o alfa da cor é o acabamento: 1 fosco, 0,5 metal, 0 aceso). `VillageDressing` põe a fumaça, os lampiões, as placas, os vasos, as bandeirinhas e as cortinas, e `CaveLife` (`scripts/dungeon/`) os cristais com luz, os fios, as partículas e a neblina das cavernas. Enfeite usa um sorteio próprio, nunca o `Village._rng` nem o `CaveHalls._rng`, para as plantas e as colisões não mudarem de lugar. `Weathering.apply(modelo, false)` deixa de pintar o que precisa continuar com `StandardMaterial3D` (os pratos e a comida). A vegetação foi aprovada pelo Claudio: não mexa nela sem ele pedir.
- `scripts/world/dungeon_tavern.gd` monta o que fica em volta do restaurante (chão, vilarejo) e `dungeon_gate.gd` (`DungeonGate`) o portal da masmorra na encosta (arco, pilastras, grade, escadaria);
  `scripts/world/village.gd` (`Village`) monta o vilarejo em volta (casas, praça, horta, celeiro, morro da caverna
  e a floresta que fecha o mapa); `WildsMap.whole()` é até onde o garçom anda lá fora.
  `VillageKit` (`scripts/world/village_kit.gd`) carrega os modelos com textura (Quaternius, em `assets/quaternius_village/` e
  `assets/quaternius_nature/`), monta as casas peça por peça, espalha plantas em MultiMesh e dá os materiais: o chão
  (`terrain.gdshader`, texturas Poly Haven com a máscara dos caminhos) e a rocha triplanar (`triplanar_rock.gdshader`).
- `scripts/world/follow_camera.gd`: a câmera em primeira pessoa (nos olhos do garçom e do explorador; o corpo fica só com a sombra, `_hide_body`);
  `scripts/world/rig_animations.gd` põe as animações KayKit nos bonecos.
  `CaveDressing` (rocha, pedras calombudas, estalactites, fachos de luz com `light_shaft.gdshader` e poeira) veste a
  masmorra e a boca de caverna.
- Os modelos próprios, feitos no Blender: armas e ferramentas, pratos, caneca, xícara e tudo o que cai no chão ficam em `assets/modelos/` (`ferramentas/`, `pratos/` e `itens/`), com o nome igual ao id (da `ToolData`, da receita em `RecipeData.model`, do ingrediente, do minério ou da peça de armadura), e `Crafted` (`scripts/world/`) os carrega. Os `.glb` são gerados: mude `tools/blender/` (`forja.py` são as formas e a pintura, `armas.py`, `comida.py`, `pratos.py` e `itens.py` os modelos) e rode `blender --background --factory-startup --python tools/blender/modelos.py` (com `-- nome` no fim, só os que têm esse nome). A cor vai nos vértices, com a sombra dos cantos gravada, e o alfa 0 é a louça, que as mordidas não comem. Ferramenta, receita, ingrediente ou minério novo precisa de um modelo: `tests/test_models.gd` acusa o que falta.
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
  `-s tests/test_dungeon.gd`, da armadura: `-s tests/test_armor.gd` da cerveja: `-s tests/test_beer.gd` do ritmo do turno (tarefas, combo e sons): `-s tests/test_flow.gd` do plano do dia: `-s tests/test_day.gd` do lado de fora: `-s tests/test_wilds.gd` das lojas e das cartas: `-s tests/test_town.gd` da construção: `-s tests/test_build.gd` dos primeiros dias, da comida que estraga e da fama: `-s tests/test_first_days.gd` das armas e da mochila: `-s tests/test_weapons.gd` dos modelos do Blender: `-s tests/test_models.gd` e do game feel: `-s tests/test_feel.gd` (saem com código 1 se algo falhar).
  As skills `godot-gdscript` e `godot-gdscript-headless-testing` detalham isso.

## Fluxo

- Uma branch e um PR por mudança.
- Assets novos só com licença compatível e crédito em `ASSET_CREDITS.md`.
