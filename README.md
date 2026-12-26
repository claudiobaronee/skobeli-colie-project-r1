# Restaurante Pequeno — MVP de salão

Protótipo em Godot 4 para testar um turno curto de atendimento num restaurante medieval: uma casinha de 8 por 8 metros com duas mesas, balcão e pia, que cresce aos poucos num terreno grande, no meio de um vilarejo cercado de floresta, no fim da tarde. Em frente à porta, num morro de rocha, fica a boca de caverna que desce à masmorra. O jogo é em primeira pessoa: a câmera fica nos olhos do garçom.

## Como abrir

1. Extraia esta pasta se ela estiver compactada.
2. No Godot 4, escolha **Importar** e selecione `project.godot`.
3. Aguarde a importação dos modelos GLTF e execute o projeto.

## Controles

- `W` `A` `S` `D`: andar; o garçom olha para onde a câmera aponta e `A`/`D` andam de lado.
- Mouse ou setas `←` / `→`: girar a câmera (clique na janela para prender o mouse).
- `Esc`: pausa e abre o menu. Na aba **Controles**, clique na tecla de uma ação e aperte a nova (se ela já era de outra ação, as duas trocam). Na aba **Câmera**: sensibilidade do mouse, campo de visão e eixo Y invertido. Na aba **Som**: volume da música e dos efeitos. Tudo fica salvo e volta na próxima vez que o jogo abrir; **Restaurar padrões** desfaz a aba aberta.
- `E`: executar a ação mostrada sobre a cabeça do atendente (a tecla E com o ícone do que ela faz). Apertado no meio de uma tarefa (lavar, encher, esfregar), ele termina a tarefa se for na hora certa ou fica guardado para logo depois dela.
- `Shift` (segurando): correr.
- `Espaço`: dash, um impulso rápido para onde o garçom está andando (ou olhando, se estiver parado), com uma pausa curta antes do próximo. Apertado um pouco antes de a pausa acabar, ele sai assim que pode (o clique do golpe também).
- `Q`: escolher o próximo grupo da fila; `1`, `2` e `3` escolhem o grupo por posição. `E` na porta faz o grupo escolhido seguir o garçom, e `E` numa mesa livre o senta ali.
- `T`: na masmorra, acender a tocha de reserva.
- `Tab`: abrir e fechar a tela de personagem e inventário (pausa o jogo), em qualquer lugar.
- `Enter`: abrir o salão e começar o turno.
- `B`: antes de abrir o salão, ver o terreno de cima e construir (as teclas estão em **Construir com peças**).
- `F1`: modo debug, só para testar: dinheiro, ingredientes, minérios e ferramentas sem limite, todas as receitas, armaduras e níveis da masmorra, peças sem pedir reputação; dentro da masmorra, sem dano e tocha infinita. Não fica salvo: ao desligar, volta o que você tinha (o que foi construído fica).
- `F2`: com o `F1` ligado, dentro da masmorra, liga e desliga o dano dos mobs (começa desligado).
- Clique do mouse: usa o que está na mão, antes de abrir o salão, na floresta e na masmorra. Espada, picareta, machado e bastão golpeiam (segurando, os golpes saem sem parar); com o arco, segurar puxa a corda e soltar atira; o cajado lança a magia; a tocha se finca uma por clique, na masmorra.
- `1` a `9` ou rodinha do mouse: escolher o espaço da barra (o que vai na mão), na taverna antes de abrir, na floresta e na masmorra. Fora da masmorra, o mesmo número de novo guarda e deixa as mãos livres.
- `F`: com o arco na mão, trocar de flecha.
- `K` ou botão direito (segurar): erguer o escudo, só na masmorra e com um escudo vestido.
- `R`: durante o turno, perto do balcão, devolver a ele uma bebida (cerveja ou chá) da mão; depois do resumo final, passar para o próximo dia.

## Dias, cardápio, despensa e melhorias

O progresso passa de um dia para o outro e fica salvo em `user://save_1.json` (para recomeçar do zero, apague esse arquivo). Rodando pelo editor do Godot (`F5` ou `F6`), cada execução começa um jogo novo em `user://save_editor.json`, sem tocar nesse save. Cada dia começa com o salão fechado: o garçom anda pela taverna, e o relógio só corre quando você aperta `Enter` (a dica fica no alto da tela). Até lá ninguém chega, e dá para encher canecas no barril.

- **Lousa do cardápio**, na parede esquerda: chegue perto e aperte `E`. Escolha até três pratos para o turno (cada um mostra quantas porções a despensa dá). Ao lado fica a despensa: quanto há de cada ingrediente, o que estraga hoje e quem o vende. Ingrediente se compra só dos vendedores da vila, ou se busca na floresta, no rio e na masmorra.
- **Primeiros dias** (`scripts/progression/first_days.gd`): o jogo novo abre uma coisa por dia, com uma carta e um objetivo curto que paga moedas: servir (dia 1), as lojas (2), a construção (3), a floresta, o rio e a bancada (4) e a masmorra (5). O que ainda está fechado diz em que dia abre. O botão "Pular os primeiros dias", no menu do `Esc`, abre tudo; o `F1` também. Quem já tinha um save não passa por isso.
- **Comida que estraga**: a carne e a feijoada duram três dias, contando o da compra; os peixes do rio, dois; as outras, de três a seis (`keeps` em `data/ingredients/`). Arroz, especiarias, mel e ervas não estragam. A cozinha gasta primeiro o mais velho, o bilhete do dia avisa o que estraga e o resumo do turno conta o que se perdeu. Quem fica sem comida e sem moedas ganha uma cesta de Dona Rosa ao tentar abrir o salão.
- **Fama** (`Reputation.FAME`): a soma das estrelas de todos os dias. Com 15, 32 e 60 estrelas os clientes chegam com 7%, 13% e 20% menos paciência e deixam 10%, 20% e 35% mais gorjeta. A partir de 32 eles esperam dois pratos na lousa, e de 60, três; com menos do que isso ao abrir, cada nota perde um ponto.
- **Mesas, fogão e o resto** se compram no modo de construir (`B`, veja abaixo). O **Fogão a lenha** ($120, a partir de 8 estrelas) deixa todos os pratos 25% mais rápidos.
- Cada pessoa do grupo come uma porção e gasta os ingredientes dela ao fazer o pedido. A pílula do bloquinho, no topo, mostra quantas porções restam de cada prato; o que esgota sai da escolha, e um grupo que não tem nada que dê para todos vai embora, com um aviso de que faltam ingredientes, e conta como perdido.
- No fim do turno o caixa e as gorjetas vão para o cofre, as estrelas viram reputação (a soma das estrelas de todos os turnos) e o jogo salva. `R` passa para o próximo dia.
- **Reputação** (`scripts/progression/reputation.gd`): cada grupo sai com uma nota de 1 a 5, e um rostinho feliz, neutro ou bravo sobe da mesa. A nota vem da paciência que sobrou em cada etapa (fila, pedido e comida), com um ponto a mais pela cerveja pedida e servida e um a menos por sujeira perto da mesa. Quem desiste dá nota 1 e quem é mandado para casa no fechamento, nota 2. As estrelas do dia (0 a 5) são a média das notas. A **avaliação** da taverna é a média das estrelas dos últimos três dias, com o mais recente pesando mais (taverna nova começa com 3). A avaliação mexe na gorjeta (cada estrela acima de 3 dá 10% a mais, e cada estrela abaixo, 10% a menos) e no movimento do dia. A lousa da taverna e o resumo do turno mostram a avaliação.

### Plano do dia

Cada dia traz um plano (`scripts/progression/day_plan.gd`), sorteado com a semente do save e guardado nele. Antes de abrir o salão, um bilhete no canto da tela o mostra.

- **Prato em alta**: "Hoje o prato X está em alta". O dia todo a chance de cada grupo pedir esse prato é bem maior (peso 4 vezes maior), e ele vale mais: o dobro se leva ingrediente da masmorra, 50% a mais se a vila vende tudo. Não há quantidade a cumprir nem castigo: quanto mais você tiver, mais vende. Só fica em alta uma receita que você já conhece, com ingredientes da vila ou de um nível da masmorra já liberado. O bilhete mostra quanto você tem de cada ingrediente e de onde ele vem, a escolha do nível da masmorra marca onde buscar, e lá embaixo um bilhete menor já conta a mochila. No turno, o prato fica dourado no topo.
- **Eventos** (o terceiro dia sempre tem o primeiro; depois, em 60% dos dias): **Festa dos bárbaros** (grupos maiores, barulhentos e com sede), **Crítico gastronômico** (um mago sozinho, com uma estrela no balão, no meio do rush; a nota dele vale por três) e **Dia de feira** (30% mais grupos).
- **Chance de cada pedido** (`scripts/dining_room/order_odds.gd`): cada prato do cardápio tem um peso, que passa por uma lista de regras: a despensa (sem porções para o grupo, peso zero), o gosto do cliente (o apressado prefere o rápido, o tranquilo prefere o demorado) e o prato em alta. A chance é o peso dividido pela soma, e a lousa a mostra em cada prato escolhido. Uma regra nova entra na lista `rules()`.
- **Movimento** (`scripts/progression/traffic.gd`, também em regras: avaliação, reputação, mesas e evento): uma taverna nova atrai 10 grupos por turno. Cada estrela de avaliação acima de 3 traz 15% a mais (abaixo, a menos), e cada 12 estrelas somadas, mais um grupo, até o limite de 3 grupos por mesa: com as duas mesas do começo vêm 6, e pôr mais mesas, dentro ou no quintal, abre espaço para mais gente. Vêm no mínimo 5.
- **Hora do rush**: em 30% do turno, mais ou menos no meio, os grupos chegam de 1,4 (primeiro dia) a 1,8 vez mais depressa; no resto do tempo há calmaria. Quem encontra a fila cheia espera 6 segundos por uma vaga antes de ir embora.

## As lojas do vilarejo

Antes de abrir o salão, dez moradores ficam parados na frente dos seus lugares, e `E` perto de um deles abre a banca (`data/shops/`, `ShopData`). Cada um tem um estoque por dia, que volta no dia seguinte.

| Quem | Onde | O que vende |
| --- | --- | --- |
| Dona Rosa | barraca de feira | arroz, feijoada e legumes |
| Seu Tonico | horta | legumes, ervas do mato, amora e mel |
| Joana | celeiro | carne, coelho e carne de caça |
| Irineu | casa da ponte | lambari, truta e bagre |
| Nina | casa do beco | cogumelo, ervas raras, ovo de aranha e trufa, coisas da masmorra |
| Elias | armazém | especiarias, tochas e vara de pesca |
| Mestre Bento | ferraria | pedra, carvão, minérios e flechas |
| Tomé | ao lado do terreno | madeira e pedra |
| Dona Celeste | hospedaria | receitas |
| Barão Valdemar | mansão | ferro, granito e prata |

As cartas (`scripts/progression/story.gd`) abrem sozinhas no começo do jogo e quando o terreno inteiro é do jogador. O bilhete do dia mostra o objetivo.

## O terreno e construir com peças

O terreno tem 24 por 24 metros, em nove pedaços de 8 por 8. O jogador começa com um, onde fica a casinha; o resto é mato, separado por cordas. Compra-se um pedaço vizinho de cada vez, e cada um custa mais: $150, $260, $420, $620, $880, $1200, $1600 e $2100.

Antes de abrir o salão, `B` sobe a vista: o telhado some, as paredes baixam e as peças ficam numa barra embaixo da tela (`data/pieces/`, `PieceData`). Cada peça custa moedas e às vezes madeira, pedra ou minério, e o preço do que se vai fazer aparece ao lado do mouse.

- **Paredes**: escolha uma e arraste para levantar uma fileira; com `Shift`, o arrasto fecha uma sala inteira. Quando as paredes fecham uma volta, o forro e o telhado aparecem sozinhos, em qualquer formato.
- **Trocar**: clique com uma porta, janela ou outra parede em cima de uma que já existe. O que ela valia é descontado.
- **Chão**: arraste para pintar.
- **Móveis**: clique num deles para mudar de lugar, de graça, e `R` gira.
- **Marreta** (`G` ou o botão): derruba, também arrastando, e devolve o material e metade das moedas.
- **Terreno**: com a mão vazia, clique num pedaço à venda.
- `Ctrl+Z` desfaz. `X`, `Esc` ou o botão direito largam a peça. `W` `A` `S` `D` andam com a vista, as setas a giram e a rodinha aproxima. `B` volta a andar.

O balcão, a pia, o barril, a chaleira, o manequim e a lousa vêm com o restaurante: mudam de lugar, mas não se vendem. A porta da rua fica onde está (a fila espera do lado de fora) e pode virar outra porta. Para abrir, o salão precisa estar fechado por paredes, com o balcão, a pia, o barril e as mesas ao alcance da porta; se falta algo, o jogo diz o quê.

- **Quintal**: as mesas de fora custam a metade das de dentro e só ficam ao ar livre. Há também cerca, passagem, lajes, lampião e arbusto.
- Uma parede inteira entre as mesas segura o **barulho**, e os enfeites somam **conforto**: até 20% a mais de gorjeta, com a mesma peça contando até três vezes.

Um save de antes do restaurante de peças recomeça na casinha, com o que tinha sido gasto em melhorias, mesas, construções e propriedades de volta no cofre, menos a dívida.

## Floresta e rio

A leste do vilarejo, seguindo a trilha depois da placa, fica o lado de fora (`scripts/wilds/`). Vai-se até lá antes de abrir o salão, quantas vezes quiser, sem relógio; apertar `Enter` lá longe já começa o turno dentro da taverna. Nada aparece sozinho na mão: escolha a ferramenta na barra de `1` a `9` (a dica na tela diz qual número apertar, ou o que falta fabricar). O que se pega vai direto para a despensa e o baú de casa.

- **Lenha**: `E` (ou o clique) dá machadadas, e segurando elas saem em sequência. O primeiro machado, o **de pedra**, leva só 5 pedras na bancada. A árvore cai com 4 golpes dele, 3 do **de bronze** e 2 do **de ferro**, vira toras que voam para a mão, dá 2 ou 3 madeiras e volta em 4 dias. A madeira é o que amplia o restaurante (20 para **Ampliar o salão**, 45 para o **Salão grande**, além das moedas) e fabrica o arco (8), a vara (5) e os machados na bancada.
- **Colheita**: amoras, mel e ervas do mato, que voltam em 2 dias.
- **Caça**: com qualquer arco, segure o clique para puxar a corda (o anel da mira fecha) e solte. As magias e as armas de perto também servem. O coelho cai com uma flecha; o veado, com uma bem puxada ou duas fracas. Os bichos fogem de quem chega perto, e de bem mais longe de quem corre. Vá até o bicho e aperte `E` para recolher.
- **Pesca**: com a vara, `E` de frente para o rio (o trapiche é o melhor lugar) lança a linha. Quando a boia afundar, aperte de novo para fisgar, segure para puxar e solte antes de a barra da linha chegar ao fim. Todo dia há lambari e mais dois ou três peixes, sorteados com a semente do save (o dourado é o mais raro e o mais bravo), e se pega até 8 por dia.

A primeira vez que se pega um ingrediente novo ensina a receita dele. Se um prato desses está em alta, os peixes dele estão no rio naquele dia.

## Masmorra

Antes de abrir o salão, quantas vezes quiser, dá para descer à masmorra pela boca de caverna no morro do vilarejo, bem em frente à porta da fila: saia pela porta, chegue perto da caverna e aperte `E`. Cada descida tem um andar novo, gerado a partir de uma semente do save, num bloco de **rocha maciça** de 120 × 80 m. A escada de volta fica na sala de entrada (sempre no lado esquerdo do bloco).

Da sala de entrada sai uma rede de **cavernas naturais**: de seis a oito salões tortos, de teto alto e com colunas de rocha, ligados por galerias com voltas e becos sem saída. Dá para explorar tudo isso sem cavar. Cada salão tem um tema (`scripts/dungeon/cave_halls.gd`): **cristais**, com um filão do minério mais novo do nível na parede; **lago**, que atrasa quem pisa; **cogumelos gigantes**; e **acampamento** abandonado. Neles há mobs e coisas soltas para pegar.

As nove a onze **salas de tijolo**, com o baú na mais longe, continuam fechadas dentro da rocha, e para chegar nelas é preciso **cavar**: cada golpe abre uma cratera só onde acerta, como no Stonewards (`scripts/dungeon/rock_mass.gd`, um campo de voxels de 0,4 m). Mire para onde quer cavar: a picareta tira mais rocha e mais longe que a espada, o minério duro sai mais devagar e a rocha em volta racha. A parede de tijolo da sala cai quando a rocha de trás sai. Para saber para onde cavar há a **bússola** reta no alto da tela (N, L, S e O): as três salas escondidas mais perto aparecem como um **?** na direção delas, com a distância embaixo; o da sala do baú está sempre lá, é dourado e vira **!** quando a sala é aberta, até o baú ser aberto. A escada de volta também aparece. Ao abrir uma sala, aparece um aviso, o ? dela some e os esqueletos dela vêm. Em algumas partes vazias há **bolsões escondidos**, caverninhas com um baú pequeno (ingredientes raros e, às vezes, uma peça de armadura). Fora do bloco do andar a rocha não quebra. A tocha dura 240 s.

Todo andar tem também uma **câmara selada** (o cadeado na bússola), cercada de rocha dura: granito nos níveis 1 e 2 (pede a picareta de bronze), basalto no 3 e no 4 (a de ferro) e obsidiana no 5 e no 6 (a de prata). O baú dela tem 6 minérios da era do nível, ingredientes raros e uma peça de armadura.

A rocha tirada vira **pedra** (uma a cada 1,5 m³). A rocha tem **veios** em bolos de 2 a 5 blocos, com pintas da cor do minério, e cada minério só aparece a partir de um nível: **carvão** e **cobre** desde a Cripta, **estanho** desde as Catacumbas, **ferro** desde o Covil e **prata** desde a Biblioteca. O que cai vai para a mochila e, na volta, para o baú de casa (aba Despensa do inventário; desmaiando, volta a metade, como os ingredientes). Cada rocha tem uma **dureza** (pedra 4, carvão 5, cobre e estanho 7, ferro 11, granito 14, prata 16, basalto 22, obsidiana 34), e tudo endurece 15% por nível da masmorra. Quanto mais força a ferramenta tem, menos golpes: na Cripta, a espada leva mais de 10 para abrir um bloco de pedra, a picareta de pedra uns 4 ou 5 e a de prata um ou dois. A dica na tela diz se a rocha é mole, média, dura ou muito dura para o que está na mão. Os minerais ficam em `data/minerals/` (`MineralData`: dureza, quanto dá, cor do veio, chance e a ferramenta mínima).

**Eras.** O progresso é por eras (`scripts/progression/era.gd`), como em Valheim: a picareta de cada era quebra o minério da seguinte. Com a de pedra se tira cobre e estanho, que fazem as coisas de bronze; a de bronze quebra ferro; a de ferro, prata. Fabricar a picareta de uma era começa essa era.

**Barra, mochila e craft.** Embaixo da tela fica a barra de 1 a 9, com o que vai na mão. Ela e a mochila são as mesmas na taverna, na floresta e na masmorra (no turno, a barra dá lugar às mãos do garçom). Começa só com a **espada velha** (1 de dano, cava 1 por golpe). Na **bancada de trabalho**, do lado de fora da taverna entre a porta e a caverna (`E` perto dela, antes de abrir o salão), se fabricam ferramentas e armaduras com os minerais do baú de casa, numa aba por era. A ferramenta entra no primeiro espaço vazio da barra (com ela cheia, no lugar da mais antiga do mesmo tipo, que vai para a mochila) e fica no save. Na aba Mochila do `Tab` se arruma a barra: clique numa ferramenta e depois no lugar dela.

| Ferramenta | Receita | Faz |
| --- | --- | --- |
| Picareta de pedra | 5 pedras | cava 4 por golpe e quebra cobre e estanho |
| Espada de pedra | 4 pedras | 2 de dano |
| Tocha (3 por vez) | 1 carvão | clique para fincar no chão e iluminar o túnel |
| Picareta de bronze | 4 cobres, 2 estanhos e 2 pedras | cava 7 por golpe e quebra ferro e granito |
| Espada de bronze | 4 cobres e 2 estanhos | 3 de dano |
| Picareta de ferro | 5 ferros e 2 pedras | cava 11 por golpe e quebra prata e basalto |
| Espada de ferro | 5 ferros e 2 carvões | 4 de dano |
| Picareta de prata | 5 pratas e 2 ferros | cava 17 por golpe e quebra obsidiana |
| Espada de prata | 5 pratas e 2 ferros | 5 de dano |
| Bastão de madeira | 6 madeiras | 2 de dano em tudo à frente e dos lados, empurra longe, mais lento |
| Bastão de ferro | 4 madeiras e 4 ferros | 5 de dano, igual |
| Arco de caça | 8 madeiras | 2 de dano mais o da flecha; vem com 10 flechas de pedra |
| Arco reforçado | 10 madeiras, 3 cobres e 1 estanho | 3 de dano |
| Arco de guerra | 12 madeiras e 4 ferros | 4 de dano |
| Arco da lua | 12 madeiras e 5 pratas | 6 de dano |
| Cajado de fogo | 8 madeiras e 4 carvões | bola que explode (3), pega quem está em volta e deixa queimando |
| Cajado de gelo | 8 madeiras, 3 cobres e 3 estanhos | três estilhaços (2 cada) que deixam o alvo lento |
| Cajado do trovão | 8 madeiras, 5 ferros e 3 carvões | raio (5) que pula em até quatro inimigos |
| Cajado da lua | 10 madeiras e 6 pratas | três luas (4 cada) que perseguem os inimigos e devolvem um quarto de coração por acerto |

As **flechas** saem de 1 madeira e 1 material: pedra (8 por vez), carvão (6, **de fogo**, deixa queimando), cobre (8, +1 de dano), ferro (8, +2) e prata (10, +3 e atravessa). Sem puxar a corda toda, a flecha tira metade. A que erra fica fincada, e a que acerta às vezes cai inteira: passe por perto para recolher (menos a de fogo). As **magias** gastam a mana da barra azul, que enche sozinha (`scripts/weapons/magic.gd` tem o gasto e a força de cada uma). O gelo quase não segura o Rei Esqueleto.

As ferramentas ficam em `data/tools/` (`ToolData`); a armadura soma o dano dela por cima.

A masmorra tem níveis (`scripts/dungeon/dungeon_levels.gd`). Com mais de um liberado, `E` na caverna abre a escolha do nível; com um só, desce direto. Cada nível tem uma dificuldade base, que multiplica a vida e o dano dos esqueletos (a tocha de reserva soma 0,5 por cima), e é liberado pelo pergaminho do baú do fundo do nível anterior.

1. **Cripta rasa** (dificuldade 2): minion, rogue e guerreiro; cogumelo das cavernas e o pergaminho do ensopado.
2. **Catacumbas alagadas** (2,5; liberada pelo pergaminho do ensopado): luz azul-esverdeada, tochas de chama fria e poças grandes que deixam o explorador 20% mais lento. Só há **magos esqueletos** (2 de vida antes da dificuldade), que fica longe, recua se o explorador chega perto e a cada 2,5 s lança uma bola de gelo lenta (1 de dano antes da dificuldade; o dash desvia e o escudo segura). Eles deixam cair peixe cego e musgo luminoso, e o baú do fundo, guardado por dois magos, tem o pergaminho do **Peixe cego na brasa**.
3. **Covil dos saqueadores** (3, 50% acima da Cripta; liberado pelo pergaminho do peixe na brasa): sem esqueletos, só **ranger** (arqueiro, com a vida e o dano do rogue: de roupa verde-musgo, espera atrás de uma pedra, fica longe, recua se o explorador chega perto e solta uma flecha rápida a cada 2 s, até 9 m; o dash desvia e o escudo segura) e **bárbaro** (com os do guerreiro; perto da entrada só há rangers, e nas salas fundas cada mob tem 35% de chance de ser bárbaro). São os aventureiros Ranger e Bárbaro do KayKit. Eles deixam cair **carne de caça**, e o baú do fundo, guardado por dois bárbaros e três rangers, tem o pergaminho do **Assado de caça**.
4. **Ninho das aranhas** (3,5; liberado pelo pergaminho do assado): luz fria, meio violeta, teias penduradas nos cantos e teias no chão que deixam o explorador 35% mais lento. Só há **aranhas**, rápidas, de olhos vermelhos que brilham, e o baú do fundo é guardado por duas **aranhas-mãe** (o mesmo bicho, 1,8 vez maior) e mais duas aranhas. Elas deixam cair **ovo de aranha**, e o baú tem o pergaminho da **Omelete do ninho**.
5. **Biblioteca afundada** (4; liberada pelo pergaminho da omelete): luz dourada fraca, velas, estantes nas paredes e livros pelo chão. As estantes caídas seguram os tiros e tapam a visão, e as poças, com livros boiando, deixam o explorador 20% mais lento. Há **cultistas** (o Ladino de capuz e o Mago do KayKit, de roupa vinho quase preta e olhos que brilham): o ladino corre e golpeia, e o mago lança uma magia vermelha de longe. Nas salas fundas aparece no máximo um **mago invocador** por sala, que além de lançar gelo faz um esqueleto surgir do chão a cada 5 s, até 3 vivos e 6 no total por sala; um golpe durante o gesto interrompe, os invocados não deixam saque e somem quando ele morre. O baú do fundo é guardado por dois cultistas ladinos, dois magos e um invocador. Os mobs deixam cair **ervas raras**, e o baú tem os pergaminhos da **Torta de ervas**, e do **Chá de ervas**.
6. **Salão do Rei Esqueleto** (5; liberado pelo pergaminho do chá): luz vermelha, braseiros e estandartes rasgados. Nas salas fica a **guarda do rei**, guerreiros e magos esqueletos de capa e chapéu vermelhos, que deixam cair **trufa negra**. A sala do baú é a do trono, com teto de 4,6 m, e nela só há o **Rei Esqueleto** (`scripts/dungeon/skeleton_king.gd`), de 2,8 m, o dobro dos guardas. Ele se levanta do trono quando o explorador entra, e a vida dele aparece numa barra embaixo da bússola. Golpeia com a espada (8) e, a cada 8 s, bate no chão (10): um círculo vermelho de 3 m avisa 1 s antes. Com metade da vida grita, os braseiros ardem mais forte, ele anda 30% mais rápido e o golpe no chão vem a cada 4,5 s. Golpes não o empurram nem interrompem, e ele não sai da sala. A tocha não gasta durante a luta. O baú, atrás do trono, só abre depois que ele cai, e tem quatro trufas e o pergaminho do **Banquete do Rei**. Cada vitória sobre o rei dá uma das **Relíquias do Rei** que ainda faltam.

Os esqueletos (vida, dano e velocidade ficam todos em `scripts/dungeon/enemy_stats.gd`; mude lá, e o jogo e os testes acompanham). A tabela mostra os valores do código, antes da dificuldade, e entre parênteses o que se sente na Cripta rasa (dificuldade 2):

| Esqueleto | Vida | Dano | Pelas costas | Velocidade | Jeito |
| --- | --- | --- | --- | --- | --- |
| Minion | 3 (6) | 1 (2) | igual | 2,7 m/s | corre atrás e golpeia de perto |
| Rogue | 2 (4) | 1,5 (3) | 2 (4) | 3,5 m/s | invisível, chega pelas costas |
| Guerreiro | 5 (10) | 2 (4) | igual | 2,3 m/s | só longe da entrada; guarda o baú |
| Mago | 2 (5 nas Catacumbas) | 1 (2 nas Catacumbas) | igual | 2,4 m/s | só nas Catacumbas; lança bolas de gelo de longe |
| Ranger | 2 (6 no Covil) | 1,5 (4 no Covil) | igual | 3,5 m/s | só no Covil; atira flechas de longe |
| Bárbaro | 5 (15 no Covil) | 2 (6 no Covil) | igual | 2,3 m/s | só no Covil, longe da entrada; guarda o baú |
| Aranha | 3 (11 no Ninho) | 1,5 (5 no Ninho) | igual | 4,0 m/s | só no Ninho; corre quase como o explorador |
| Aranha-mãe | 9 (32 no Ninho) | 3 (10 no Ninho) | igual | 2,8 m/s | só no Ninho; guarda o baú |
| Cultista ladino | 3 (12 na Biblioteca) | 1,5 (6 na Biblioteca) | igual | 3,5 m/s | só na Biblioteca; corre e golpeia, à vista |
| Cultista mago | 2 (8 na Biblioteca) | 1 (4 na Biblioteca) | igual | 2,4 m/s | só na Biblioteca; lança magia de longe |
| Mago invocador | 4 (16 na Biblioteca) | 1 (4 na Biblioteca) | igual | 2,2 m/s | só na Biblioteca, longe da entrada; invoca esqueletos |
| Guerreiro da guarda | 4 (20 no Salão) | 1,4 (7 no Salão) | igual | 2,5 m/s | só no Salão do Rei |
| Mago da guarda | 3 (15 no Salão) | 1 (5 no Salão) | igual | 2,4 m/s | só no Salão do Rei; atira de longe |
| Rei Esqueleto | 20 (100 no Salão) | 1,6 (8 no Salão); em área, 2 (10 no Salão) | igual | 2,4 m/s | o chefe; 3,1 m/s na segunda fase |
| Esqueleto invocado | 1 (4 na Biblioteca) | 0,75 (3 na Biblioteca) | igual | 2,7 m/s | surge do chão; não deixa saque |

- Todo **rogue** é **invisível** e espera atrás de uma pedra grande, no lado da sala longe da porta. Ele nota o explorador quando este chega a metade da sala (metade do lado maior dela, de 4 a 6 m) ou quando leva um golpe. Aí contorna o explorador, sem passar pela frente dele, até ficar às costas, e só aparece, numa nuvenzinha de poeira, quando começa o primeiro golpe: meio segundo antes do dano, o que dá tempo para o dash. Se não chegar às costas em 4 s, golpeia de onde estiver. Uma espadada também o faz aparecer. Depois de aparecer, fica visível. Pelas costas ele tira o dano de backstab, que o escudo não segura (o escudo só bloqueia golpes de frente).
- Alguns mobs **esquivam**: quando o explorador começa um golpe com eles no alcance, pulam para o lado (ou para trás, se há parede dos dois lados) numa nuvenzinha de poeira, e a espada passa sem pegar. A chance é de 35% no rogue e no cultista ladino, 30% no ranger, 25% na aranha, 15% no mago, no cultista mago e no mago da guarda e 10% no bárbaro; minion, guerreiro e aranha-mãe não esquivam. Ninguém esquiva no meio do próprio golpe nem logo depois de levar um, então o contra-ataque, logo depois de ele bater, sempre pega. Depois de esquivar, o mob fica 2,5 s sem esquivar de novo. O rogue invisível esquiva sem levantar poeira.
- As pedras grandes (do tamanho do personagem ou maiores), nas salas da masmorra e no morro da caverna, têm colisão: não dá para atravessá-las, e elas tapam a visão dos esqueletos.
- O explorador tem 6 corações e uma espada: o clique (ou segurá-lo) golpeia em arco à frente, e o dash (`Espaço`) desvia e deixa intocável por um instante.
- Esqueletos ficam parados até ver o explorador, correm atrás e golpeiam de perto. No golpe final, o esqueleto some numa nuvenzinha de poeira, como os clientes que perdem a paciência, e dela saltam ingredientes para o chão, quase sempre cogumelo das cavernas; basta passar por cima para pôr na mochila. O baú do fundo tem cogumelos, especiarias e, enquanto o ensopado não é conhecido, o pergaminho da receita.
- A tocha dura 240 segundos. Em cada descida, um esqueleto sorteado carrega uma **tocha de reserva**, que salta do saque quando ele vira poeira (uma por descida). Com ela, um ícone de tocha aparece no HUD, e `T` a acende: a luz volta ao máximo, mas a dificuldade da descida sobe 0,5 na hora, também para os esqueletos de pé (vida multiplicada pela dificuldade, arredondada para cima, e dano multiplicado, arredondado para baixo). A dificuldade aparece ao lado da tocha e volta à base do nível na descida seguinte; uma tocha não acesa se perde na volta. Subir a escada (`E` perto dela) ou deixar a tocha apagar leva a mochila inteira para a despensa. Se os corações acabam, o explorador desmaia e volta só com metade (arredondada para baixo); um pergaminho achado nunca se perde.
- Depois da volta, a caverna fica fechada até o dia seguinte.

### Armadura

As peças de armadura vêm da masmorra ou da bancada: os esqueletos guerreiros às vezes deixam cair uma (os outros quase nunca) e o baú do fundo sempre tem uma peça que ainda falta. Na bancada se fazem os sets de bronze e de prata, que só saem de lá, e também o Ferro da Guarda. Uma vez achada, a peça é sua para sempre, mesmo desmaiando.

- São quatro espaços: elmo (corações a mais), peitoral (menos dano), escudo (segure `K` ou o botão direito para bloquear os golpes de frente; o explorador anda mais devagar) e botas (o dash recarrega mais rápido).
- Seis sets de quatro peças, cada um com um bônus quando está completo: **Couro do Batedor** (a tocha dura 30 s a mais), **Ferro da Guarda** (+2 corações), **Bronze do Mineiro** (cada golpe cava mais), **Prata da Lua** (+1 coração e a tocha dura 60 s a mais), **Pele do Bárbaro** (o golpe de espada tira o dobro) e **Relíquias do Rei** (+1 coração e +1 de dano; as peças só caem do Rei Esqueleto).
- Para vestir, use o **manequim** dentro do restaurante (`E` perto dele, antes de abrir o salão). O painel mostra o boneco com o que está vestido, o total na masmorra e as peças de cada set (as que faltam aparecem como "???"). O garçom também usa a armadura no salão, e os corações a mais aparecem azulados no HUD da masmorra.
- A tela de **personagem e inventário** (`Tab`) mostra o boneco vestido, os espaços (elmo, peitoral, escudo, botas e o que está na mão), o que a armadura dá e o bônus de set, ou quantas peças faltam para ele. Nas abas: a mochila (a barra de 1 a 9, as armas e ferramentas fora dela, as flechas e o que se pegou na descida), as peças achadas (um clique veste ou tira, também no meio da masmorra; os corações não passam do novo máximo), a despensa e as receitas. Passe o mouse sobre um item para ver a dica. O jogo fica pausado com a tela aberta.
- Com o `F1` ligado, todas as peças ficam disponíveis no manequim para testar.
- As peças são arquivos `.tres` em `data/armor/`.

As receitas, os ingredientes, as peças e as lojas são arquivos `.tres` em `data/`, editáveis no inspetor do Godot; `scripts/progression/catalog.gd` lista quais entram no jogo.

## Ciclo do turno

**Fechar o dia.** Com os dois minutos esgotados, ninguém mais entra, e o dia termina quando as mesas estão livres e limpas, a louça lavada e o chão sem sujeira. A faixa no alto diz o que falta, e um balão de esfregão mostra cada sujeira, mesmo fora da tela. `Enter` fecha assim mesmo: quem ainda não comeu vai para casa (nota 2), e cada coisa que ficou por arrumar custa $3.

**Prato errado.** Oferecer a uma mesa a comida ou a bebida que ela não pediu irrita: ela recusa e perde um quarto da paciência, o prato fica na mão e o combo acaba. O mesmo prato feito para outra mesa serve, e a outra continua esperando o seu.

1. Grupos de uma a quatro pessoas esperam na fila no vilarejo, do lado de fora da porta, que dá para a rua do lado da masmorra; o primeiro da fila é o que está mais perto da porta. A porta tem 2 m de largura, abre para fora quando o dia começa e fecha no resumo do fim do turno. O garçom pode sair por ela e andar pelo vilarejo, pela floresta e pelo rio, até a mata fechada que cerca o mapa; as casas, o poço, a barraca, as cercas e as árvores soltas têm colisão. Metade dos grupos é **barulhenta e com pressa** (Bárbaro e Ranger) e metade é **silenciosa e tranquila** (Mago e Ladino, com ou sem capuz); o grupo todo é do mesmo perfil, e cada cliente mantém o mesmo boneco da fila até a mesa. Os perfis têm paciência diferente. O Knight é só o garçom.
2. Acomode um grupo numa mesa livre que comporte o grupo. As duas mesas do começo têm dois lugares, e nunca vem um grupo maior do que a maior mesa. Na porta, `E` tira o grupo da fila e ele passa a andar atrás do garçom, com o balão de paciência em cima (a paciência da fila continua gastando e, se acabar no caminho, o grupo some em poeira). As mesas livres em que ele cabe mostram um bonequinho; `E` perto de uma delas senta o grupo ali, e `E` de volta na porta o devolve ao começo da fila. **Barulho:** um grupo silencioso perde paciência 50% mais rápido para cada mesa vizinha (a menos de 4,5 m e sem uma parede inteira no meio) com um grupo barulhento; os barulhentos não se incomodam. Por isso vale escolher onde sentar cada um. Sobre cada grupo da fila aparece um balão com sua posição, um bonequinho por pessoa e uma barra de paciência que vai do verde ao vermelho; um X vermelho marca quem não cabe em nenhuma mesa livre. Escolha com `Q` ou `1`-`3` qual grupo levar: o escolhido ganha contorno amarelo e é o que `E` chama. Sem escolha, `E` chama o primeiro grupo que cabe numa mesa livre.
3. Anote o pedido na mesa. Cada grupo escolhe um prato do cardápio, e a cozinha prepara automaticamente no tempo do prato.
4. Retire o pedido no balcão com a animação de pegar; o prato acompanha a mão do atendente. Ele tem duas mãos e cada uma carrega uma coisa: um pedido para entregar ou a louça suja de uma mesa. Dá para levar dois pedidos, ou um pedido e uma louça ao mesmo tempo; os dois quadros embaixo da tela mostram o ícone do que cada mão carrega.
5. Leve à mesa e interaja para usar a animação de serviço; o prato vai da mão para a mesa.
6. Os clientes sentam, fazem gestos de interação durante a refeição, saem e deixam a mesa suja. Recolher a louça libera a mesa, mas ocupa uma mão até você lavá-la na pia, a tina de água: com `E` o garçom fica lavando por 1,4 segundo para cada mão com louça (um anel sobre ele mostra quanto falta) e não pode andar enquanto lava. Com as duas mãos cheias, não dá para recolher louça nem retirar pedido.
7. Cerveja: no barril, ao lado do balcão, `E` enche uma caneca (1 s parado, com uma mão livre). As canecas cheias ficam na ponta do balcão perto do barril, até quatro contando as que estão na mão, então dá para deixar o chope pronto nos momentos calmos. Ao anotar o pedido, mais ou menos metade dos grupos pede também uma rodada de cerveja: um balão com a caneca aparece ao lado do balão da mesa. Pegue uma caneca na ponta do balcão (ocupa uma mão) e leve à mesa, antes ou depois da comida: a rodada paga $3 por pessoa e, se o grupo ainda espera a comida, devolve 40% da paciência. Se o grupo termina de comer e a cerveja ainda não chegou, ele espera mais 3 segundos antes de ir embora. Perto do balcão, `R` devolve uma caneca da mão a uma das quatro vagas. Dar dash com cerveja na mão derrama: a caneca se perde e fica uma poça no chão. A caneca vazia, sem espuma, volta junto com a louça.
   **Chá de ervas:** com a receita da Biblioteca afundada, a chaleira passa a servir. `E` nela faz uma xícara (3 s), que gasta 1 erva rara e serve o grupo todo. No resto é como a cerveja, com as mesmas quatro vagas no balcão somando as duas, e a rodada paga $6 por pessoa. Das rodadas pedidas, os grupos tranquilos querem chá em 70% das vezes e os com pressa em 30%; sem erva na despensa, todos pedem cerveja. A mesa só aceita a bebida que pediu, e `E` no balcão pega primeiro a que alguma mesa espera.
8. Sujeira: ao sair, metade dos grupos deixa migalhas no chão perto da mesa, e a cerveja derramada deixa uma poça. Cada mancha perto de uma mesa faz o grupo perder paciência 50% mais rápido e corta 30% da gorjeta; andar na poça deixa o garçom mais lento. Para limpar, pare em cima da mancha e aperte `E`: ele esfrega por 0,8 segundo (precisa de uma mão livre).
9. Depois de dois minutos o salão fecha: não entra mais ninguém e quem está na fila vai para casa (sem contar como perdido). O garçom termina as mesas ocupadas, serve os pratos, recolhe a louça, leva tudo à pia e limpa o chão. Quando todas as mesas estão livres, as mãos sem pedido nem louça (uma cerveja que sobrou não impede) e o chão limpo, o turno termina num cartão com até cinco estrelas (a média das notas dos grupos), quantos grupos saíram felizes, neutros e bravos, caixa, gorjetas, grupos atendidos, clientes perdidos, grupos mandados para casa, mesas limpas, rodadas de cerveja servidas, manchas limpas do chão e quanto tempo levou para fechar o salão.

### Interface

A interface usa ícones em vez de texto. A tela não lista os atalhos: no canto de cima fica só a dica `Esc` Menu, e as teclas ficam na aba **Controles** do menu; o balão de ação sobre o garçom mostra a tecla atual de interagir. No topo ficam o relógio do turno, o caixa, as gorjetas e os grupos atendidos e perdidos; os números dão um pulinho quando mudam. Sobre cada mesa que precisa de algo aparece um balão: o bloquinho quando o grupo quer pedir, o ícone do prato com um anel azul enquanto a cozinha prepara, um ✓ quando o prato está pronto no balcão, uma mão quando ele já está com o atendente e a louça suja depois que o grupo sai. O balão da mesa em que `E` vai agir fica com contorno amarelo. Ao servir, sobem da mesa o valor da conta e a gorjeta. Mesas e grupos fora da tela continuam com o balão, preso na borda do lado em que estão. O código fica em `scripts/ui/`, e os ícones, em `assets/ui_icons/`.

### Cardápio

| Prato | Preparo | Preço por pessoa | Ingredientes por porção |
| --- | --- | --- | --- |
| Prato executivo | 7 s | $16 | arroz, feijoada, carne |
| Ensopado de cogumelo das cavernas (receita da masmorra, ainda trancada) | 8 s | $30 | 2 cogumelos das cavernas, legumes |
| Peixe cego na brasa (receita das Catacumbas alagadas, trancada) | 9 s | $40 | 2 peixes cegos, musgo luminoso |
| Assado de caça (receita do Covil dos saqueadores, trancada) | 10 s | $50 | 2 carnes de caça, especiarias |
| Omelete do ninho (receita do Ninho das aranhas, trancada) | 10 s | $60 | 2 ovos de aranha, legumes |
| Torta de ervas (receita da Biblioteca afundada, trancada) | 11 s | $70 | 2 ervas raras, especiarias |
| Banquete do Rei (receita do Salão do Rei Esqueleto, trancada) | 13 s | $90 | 2 trufas negras, carne de caça, especiarias |

Na vila, em pacotes de cinco e com um limite por dia: arroz $4, feijoada $12, carne $12, legumes $7 ou $8; as especiarias saem por $10 o pacote de três.

| Lambari frito (aprende-se pescando um lambari) | 6 s | $24 | lambari, especiarias |
| Ensopado de coelho (caçando um coelho) | 9 s | $36 | coelho, legumes, ervas do mato |
| Truta com ervas (pescando uma truta) | 9 s | $38 | truta, ervas do mato |
| Torta de amora (primeira amora) | 10 s | $44 | 2 amoras, mel |
| Moqueca do rio (primeiro tucunaré) | 11 s | $58 | bagre, tucunaré, legumes |
| Dourado na brasa (pescando um dourado) | 11 s | $80 | dourado, ervas do mato |

| Rodada de cerveja (opcional) | o garçom enche no barril | $3 |
| Rodada de chá de ervas (opcional, receita da Biblioteca afundada) | o garçom faz na chaleira, 3 s | $6 | 1 erva rara para o grupo todo |

A conta é o preço vezes o número de pessoas do grupo. O restaurante só tem o prato executivo e os pratos que vêm da masmorra, da floresta e do rio. Com mais de um prato na lousa, grupos com pressa preferem os pratos rápidos; grupos tranquilos preferem os mais caros. O cardápio do turno é montado por `scripts/dining_room/menu.gd` a partir da lousa do cardápio.

### Paciência e gorjeta

A paciência do grupo enche ao sentar e enche de novo ao fazer o pedido, com um tempo extra igual ao preparo do prato. Ela gasta enquanto o grupo espera o pedido ser anotado e enquanto espera a comida; a barra do balão da mesa mostra quanto resta, fica vermelha e o balão pulsa quando está acabando. Se acabar, cada cliente do grupo some numa nuvenzinha de poeira, sem pagar, e o pedido é descartado, mesmo que já esteja na mão do atendente.

Ao servir, o grupo paga a conta mais uma gorjeta de até 30% dela, proporcional à paciência que sobrou: servir logo rende a gorjeta cheia, servir no limite não rende nada.

**Combo** (`scripts/dining_room/serving_streak.gd`): cada prato servido com o grupo ainda com 60% da paciência ou mais soma um ao combo. A partir do segundo, a gorjeta cresce 10% por prato seguido, até 50%, e uma placa com a estrela, ao lado das mãos, mostra o combo e o bônus. Um prato demorado ou um grupo que desiste zera. O resumo do turno mostra o melhor combo do dia.

### Aperto na hora certa

Lavar a louça, encher a caneca e esfregar o chão mostram um anel com um trecho verde. Apertar `E` quando o anel passa pelo verde termina a tarefa na hora. Só há uma chance por tarefa: fora do verde ela segue até o fim, e o `E` fica guardado e faz a próxima ação assim que ela acabar.

### Sons

Os sons ficam em `assets/audio/` e são todos sintetizados por `tools/gerar_sons.js` (`node tools/gerar_sons.js` refaz a pasta). Para trocar um, basta pôr outro `.wav` com o mesmo nome. A música da taverna fica mais baixa antes de abrir e acelera nos últimos 30 segundos do turno; o burburinho cresce com as mesas ocupadas.

O atendente é o Knight do KayKit Adventurers sem elmo e capa, com animações de espera, caminhada, pegar e interagir. Os clientes usam personagens KayKit com animações de sentar, levantar e interagir; a comida e o prato aparecem na mesa. A cozinha é representada por um temporizador, sem minijogo de preparo; a cerveja é o garçom quem prepara, no barril. As canecas são montadas com formas simples em `scripts/dining_room/beer_mug.gd`, e a sujeira do chão fica em `scripts/dining_room/floor_mess.gd`.

## Cenário e câmera

O restaurante é montado peça por peça por `scripts/building/build_site.gd`, com os modelos de `piece_models.gd` e o telhado de `roof_shape.gd` quando a planta não é um retângulo do kit. Em volta, `scripts/world/village.gd` monta o vilarejo no fim da tarde, todo com malhas simples feitas no código: grama e caminhos de terra, casas de enxaimel com janelas acesas e lampião na porta, a praça com o poço, bancos e uma barraca de feira, a horta cercada com espantalho, o celeiro com feno, postes de lampião, o morro de rocha com a boca de caverna e a floresta (MultiMesh) que fecha o mapa e some na névoa, com o sol baixo atrás do morro. Na masmorra, um teto de pedra baixo, com a mesma rocha das paredes que se cavam, cobre salas e túneis (a escada de volta some num buraco escuro nele, só de vista), e a rocha maciça em volta é desenhada só nas faces que dão para o que está aberto. A câmera em primeira pessoa fica em `scripts/world/follow_camera.gd`: ela vai presa aos olhos do garçom (ou do explorador, na masmorra), esconde o corpo dele e mostra o que ele segura no canto de baixo da tela.

## Assets e licença

O cenário, as mesas, as cadeiras, os barris e a decoração vêm do KayKit Dungeon Remastered (CC0, licença em `assets/kaykit_dungeon/License.txt`). A comida e os pratos vêm do KayKit Restaurant Bits (CC0, licença em `assets/kaykit_restaurant/License.txt`); os GLTF e os `.bin` ficam juntos para o Godot importar as referências.

O vilarejo em volta da taverna usa os kits CC0 da Quaternius (Medieval Village MegaKit para as casas, Stylized Nature MegaKit para as árvores, plantas e pedras, em `assets/quaternius_village/` e `assets/quaternius_nature/`) e texturas CC0 da Poly Haven para o chão e a rocha (`assets/polyhaven/`).

Os clientes são aventureiros do KayKit Adventurers e esqueletos do KayKit Character Pack Skeletons, animados com o KayKit Character Animations, todos CC0. As licenças estão em `assets/kaykit_customers/` e `assets/kaykit_skeletons/`.

O atendente usa o mesmo pacote dos clientes (`assets/kaykit_customers/characters/Knight.glb`, CC0), então todos os modelos do jogo estão no repositório. Consulte `ASSET_CREDITS.md`.
