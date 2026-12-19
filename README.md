# Restaurante Pequeno — MVP de salão

Protótipo em Godot 4 para testar um turno curto de atendimento numa taverna medieval no meio de uma masmorra: um salão de madeira com seis mesas, balcão e cozinha, cercado por um grande salão de pedra iluminado por tochas e velas. A câmera fica atrás do garçom, em terceira pessoa, ou nos olhos dele, em primeira pessoa.

## Como abrir

1. Extraia esta pasta se ela estiver compactada.
2. No Godot 4, escolha **Importar** e selecione `project.godot`.
3. Aguarde a importação dos modelos GLTF e execute o projeto.

## Controles

- `W` `A` `S` `D`: andar; o garçom vai para onde a câmera aponta e vira sozinho para o lado em que anda.
- Mouse ou setas `←` / `→`: girar a câmera (clique na janela para prender o mouse).
- `V`: alternar entre terceira pessoa (atrás do garçom) e primeira pessoa (nos olhos dele; o garçom olha para onde a câmera aponta e `A`/`D` andam de lado).
- `Esc`: pausa e abre o menu. Na aba **Controles**, clique na tecla de uma ação e aperte a nova (se ela já era de outra ação, as duas trocam). Na aba **Câmera**: modo (1ª ou 3ª pessoa), sensibilidade do mouse, campo de visão e eixo Y invertido. Tudo fica salvo e volta na próxima vez que o jogo abrir; **Restaurar padrões** desfaz a aba aberta.
- `E`: executar a ação mostrada sobre a cabeça do atendente (a tecla E com o ícone do que ela faz).
- `Shift` (segurando): correr.
- `Espaço`: dash, um impulso rápido para onde o garçom está andando (ou olhando, se estiver parado), com uma pausa curta antes do próximo.
- `Q`: escolher o próximo grupo da fila; `1`, `2` e `3` escolhem o grupo por posição.
- `Tab`: abrir e fechar a tela de personagem e inventário (pausa o jogo), na taverna e na masmorra.
- `Enter`: abrir o salão e começar o turno.
- `X`: desistir de posicionar uma mesa.
- `F1`: modo debug, só para testar: dinheiro infinito e melhorias sem pedir reputação, e o alçapão da masmorra abre de novo no mesmo dia; dentro da masmorra, sem dano e tocha infinita (não fica salvo).
- `J` ou clique do mouse: golpe de espada, só na masmorra.
- `K` ou botão direito (segurar): erguer o escudo, só na masmorra e com um escudo vestido.
- `R`: passar para o próximo dia depois do resumo final.

## Dias, cardápio, despensa e melhorias

O progresso passa de um dia para o outro e fica salvo em `user://save_1.json` (para recomeçar do zero, apague esse arquivo). Cada dia começa com o salão fechado: o garçom anda pela taverna, e o relógio só corre quando você aperta `Enter` (a dica fica no alto da tela). Até lá ninguém chega, e dá para encher canecas no barril.

- **Lousa do cardápio**, na parede esquerda: chegue perto e aperte `E`. Escolha até três pratos para o turno (cada um mostra quantas porções a despensa dá) e compre ingredientes do fornecedor em pacotes de cinco, com as moedas do cofre. O cogumelo das cavernas não se compra: ele e a receita do ensopado vêm da masmorra.
- **Baú de melhorias**, encostado na parede da frente: `E` abre os cartões, cada um com a imagem do que se compra, o preço e as estrelas que pede. Mesas de 2 lugares ($60) e de 4 lugares ($110, a partir de 3 estrelas) podem ser compradas várias vezes, até 10 mesas no salão; o **Fogão a lenha** ($120, a partir de 5 estrelas) deixa todos os pratos 25% mais rápidos. **Ampliar o salão** ($180, 4 estrelas) e depois **Salão grande** ($350, 10 estrelas) levam a parede da direita 4 metros mais longe cada um, com lugar para mais 3 mesas.
- **Posicionar e mover mesas**: a mesa comprada aparece à frente do garçom, e o chão embaixo dela fica verde onde ela cabe e vermelho onde não cabe, e o aviso no alto diz o porquê. A mesa (com as cadeiras) não pode atravessar paredes nem móveis, precisa deixar 70 cm para o garçom passar entre ela e as outras mesas e móveis (encostar na parede pode) e não pode tapar a porta, o corredor do balcão, a frente do baú nem a da lousa. Ela fica logo à frente do garçom, para o lado para onde ele está virado. `E` deixa a mesa e só então ela é paga; `X` desiste. Antes de abrir o salão, `E` perto de qualquer mesa a levanta para mudar de lugar.
- Cada pessoa do grupo come uma porção e gasta os ingredientes dela ao fazer o pedido. A pílula do bloquinho, no topo, mostra quantas porções restam de cada prato; o que esgota sai da escolha, e um grupo que não tem nada que dê para todos vai embora e conta como perdido.
- No fim do turno o caixa e as gorjetas vão para o cofre, as estrelas viram reputação (a soma das estrelas de todos os turnos) e o jogo salva. `R` passa para o próximo dia.

## Masmorra

Antes de abrir o salão, uma vez por dia, dá para descer à masmorra pelo alçapão no chão, perto da parede da frente (à direita do baú): chegue perto e aperte `E`. Cada dia tem um andar novo, gerado a partir de uma semente do save: seis a oito salas ligadas por corredores, com a escada de volta na sala de entrada e um baú na sala mais funda.

- O explorador tem 6 corações e uma espada: `J` ou o clique golpeia em arco à frente (em terceira pessoa ele mira sozinho no esqueleto mais perto), e o dash (`Espaço`) desvia e deixa intocável por um instante.
- Esqueletos ficam parados até ver o explorador, correm atrás e golpeiam de perto. Cada um que cai deixa ingredientes no chão, quase sempre cogumelo das cavernas; basta passar por cima para pôr na mochila. O baú do fundo tem cogumelos, especiarias e, enquanto o ensopado não é conhecido, o pergaminho da receita.
- A tocha dura 90 segundos. Subir a escada (`E` perto dela) ou deixar a tocha apagar leva a mochila inteira para a despensa. Se os corações acabam, o explorador desmaia e volta só com metade (arredondada para baixo); um pergaminho achado nunca se perde.
- Depois da volta, o alçapão fica fechado até o dia seguinte.

### Armadura

As peças de armadura só vêm da masmorra: os esqueletos guerreiros às vezes deixam cair uma (os outros quase nunca) e o baú do fundo sempre tem uma peça que ainda falta. Uma vez achada, a peça é sua para sempre, mesmo desmaiando.

- São quatro espaços: elmo (corações a mais), peitoral (menos dano), escudo (segure `K` ou o botão direito para bloquear os golpes de frente; o explorador anda mais devagar) e botas (o dash recarrega mais rápido).
- Três sets de quatro peças, cada um com um bônus quando está completo: **Couro do Batedor** (a tocha dura 30 s a mais), **Ferro da Guarda** (+2 corações) e **Pele do Bárbaro** (o golpe de espada tira o dobro).
- Para vestir, use o **manequim** na parede da frente, à direita do alçapão (`E` perto dele, antes de abrir o salão). O painel mostra o boneco com o que está vestido, o total na masmorra e as peças de cada set (as que faltam aparecem como "???"). O garçom também usa a armadura no salão, e os corações a mais aparecem azulados no HUD da masmorra.
- A tela de **personagem e inventário** (`Tab`) mostra o boneco vestido, os espaços (elmo, peitoral, escudo, botas e espada), o que a armadura dá e o bônus de set, ou quantas peças faltam para ele. Nas abas: as peças achadas (um clique veste ou tira, também no meio da masmorra; os corações não passam do novo máximo), a mochila da descida, a despensa e as receitas. Passe o mouse sobre um item para ver a dica. O jogo fica pausado com a tela aberta.
- Com o `F1` ligado, todas as peças ficam disponíveis no manequim para testar.
- As peças são arquivos `.tres` em `data/armor/`.

As receitas, os ingredientes e as melhorias são arquivos `.tres` em `data/`, editáveis no inspetor do Godot; `scripts/progression/catalog.gd` lista quais entram no jogo.

## Ciclo do turno

1. Grupos de uma a quatro pessoas esperam na fila no salão da masmorra, do lado de fora da porta, que fica na parede lateral perto da frente da taverna; o primeiro da fila é o que está mais perto da porta. Os perfis têm paciência diferente.
2. Acomode um grupo numa mesa livre que comporte o grupo. As três mesas da frente têm dois lugares e as três do fundo, quatro (as mesas não mostram o número de lugares); o jogo escolhe a menor mesa que serve. Sobre cada grupo da fila aparece um balão com sua posição, um bonequinho por pessoa e uma barra de paciência que vai do verde ao vermelho; um X vermelho marca quem não cabe em nenhuma mesa livre. Escolha com `Q` ou `1`-`3` qual grupo sentar: o escolhido ganha contorno amarelo e é o que `E` acomoda. Sem escolha, `E` acomoda o primeiro grupo que cabe numa mesa livre.
3. Anote o pedido na mesa. Cada grupo escolhe um prato do cardápio, e a cozinha prepara automaticamente no tempo do prato.
4. Retire o pedido no balcão com a animação de pegar; o prato acompanha a mão do atendente. Ele tem duas mãos e cada uma carrega uma coisa: um pedido para entregar ou a louça suja de uma mesa. Dá para levar dois pedidos, ou um pedido e uma louça ao mesmo tempo; os dois quadros embaixo da tela mostram o ícone do que cada mão carrega.
5. Leve à mesa e interaja para usar a animação de serviço; o prato vai da mão para a mesa.
6. Os clientes sentam, fazem gestos de interação durante a refeição, saem e deixam a mesa suja. Recolher a louça libera a mesa, mas ocupa uma mão até você lavá-la na pia, a tina de água na ponta da cozinha: com `E` o garçom fica lavando por 2 segundos para cada mão com louça (um anel sobre ele mostra quanto falta) e não pode andar enquanto lava. Com as duas mãos cheias, não dá para recolher louça nem retirar pedido.
7. Cerveja: no barril, à direita do balcão, `E` enche uma caneca (1,5 s parado, com uma mão livre). As canecas cheias ficam na ponta do balcão perto do barril, até quatro contando as que estão na mão, então dá para deixar o chope pronto nos momentos calmos. Ao anotar o pedido, mais ou menos metade dos grupos pede também uma rodada de cerveja: um balão com a caneca aparece ao lado do balão da mesa. Pegue uma caneca na ponta do balcão (ocupa uma mão) e leve à mesa, antes ou depois da comida: a rodada paga $3 por pessoa e, se o grupo ainda espera a comida, devolve 40% da paciência. Uma caneca que ninguém quer volta para o balcão com `E`. Dar dash com cerveja na mão derrama: a caneca se perde e fica uma poça no chão. A caneca vazia volta junto com a louça.
8. Sujeira: ao sair, metade dos grupos deixa migalhas no chão perto da mesa, e a cerveja derramada deixa uma poça. Cada mancha perto de uma mesa faz o grupo perder paciência 50% mais rápido e corta 30% da gorjeta; andar na poça deixa o garçom mais lento. Para limpar, pare em cima da mancha e aperte `E`: ele esfrega por 1 segundo (precisa de uma mão livre).
9. Depois de dois minutos o salão fecha: não entra mais ninguém e quem está na fila vai para casa (sem contar como perdido). O garçom termina as mesas ocupadas, serve os pratos, recolhe a louça, leva tudo à pia e limpa o chão. Quando todas as mesas estão livres, as mãos vazias e o chão limpo, o turno termina num cartão com até três estrelas (pela parte dos grupos atendida), caixa, gorjetas, grupos atendidos, clientes perdidos, grupos mandados para casa, mesas limpas, rodadas de cerveja servidas, manchas limpas do chão e quanto tempo levou para fechar o salão.

### Interface

A interface usa ícones em vez de texto. A tela não lista os atalhos: no canto de cima fica só a dica `Esc` Menu, e as teclas ficam na aba **Controles** do menu; o balão de ação sobre o garçom mostra a tecla atual de interagir. No topo ficam o relógio do turno, o caixa, as gorjetas e os grupos atendidos e perdidos; os números dão um pulinho quando mudam. Sobre cada mesa que precisa de algo aparece um balão: o bloquinho quando o grupo quer pedir, o ícone do prato com um anel azul enquanto a cozinha prepara, um ✓ quando o prato está pronto no balcão, uma mão quando ele já está com o atendente e a louça suja depois que o grupo sai. O balão da mesa em que `E` vai agir fica com contorno amarelo. Ao servir, sobem da mesa o valor da conta e a gorjeta. Como a câmera fica atrás do garçom, mesas e grupos fora da tela continuam com o balão, preso na borda do lado em que estão. O código fica em `scripts/ui/`, e os ícones, em `assets/ui_icons/`.

### Cardápio

| Prato | Preparo | Preço por pessoa | Ingredientes por porção |
| --- | --- | --- | --- |
| Hambúrguer | 4 s | $10 | pão, carne |
| Prato executivo | 7 s | $16 | carne, 2 legumes |
| Jantar especial | 11 s | $24 | 2 carnes, legumes, especiarias |
| Ensopado de cogumelo das cavernas (receita da masmorra, ainda trancada) | 8 s | $30 | 2 cogumelos das cavernas, legumes |

No fornecedor: pão $1, carne $3, legumes $2 e especiarias $4 a unidade.

| Rodada de cerveja (opcional) | o garçom enche no barril | $3 |

A conta é o preço vezes o número de pessoas do grupo. Grupos com pressa preferem os pratos rápidos; grupos tranquilos preferem os mais caros. O cardápio do turno é montado por `scripts/dining_room/menu.gd` a partir da lousa do cardápio.

### Paciência e gorjeta

A paciência do grupo enche ao sentar e enche de novo ao fazer o pedido, com um tempo extra igual ao preparo do prato. Ela gasta enquanto o grupo espera o pedido ser anotado e enquanto espera a comida; a barra do balão da mesa mostra quanto resta, fica vermelha e o balão pulsa quando está acabando. Se acabar, cada cliente do grupo some numa nuvenzinha de poeira, sem pagar, e o pedido é descartado, mesmo que já esteja na mão do atendente.

Ao servir, o grupo paga a conta mais uma gorjeta de até 30% dela, proporcional à paciência que sobrou: servir logo rende a gorjeta cheia, servir no limite não rende nada.

O atendente é o Knight do KayKit Adventurers sem elmo e capa, com animações de espera, caminhada, pegar e interagir. Os clientes usam personagens KayKit com animações de sentar, levantar e interagir; a comida e o prato aparecem na mesa. A cozinha é representada por um temporizador, sem minijogo de preparo; a cerveja é o garçom quem prepara, no barril. As canecas são montadas com formas simples em `scripts/dining_room/beer_mug.gd`, e a sujeira do chão fica em `scripts/dining_room/floor_mess.gd`.

## Cenário e câmera

A taverna e a masmorra em volta são montadas por `scripts/world/dungeon_tavern.gd`: piso de tábuas dentro, pedra fora, paredes com colisão, pilares com tochas, entulho, luz fria e fraca de cima, luzes quentes de tochas e velas, névoa escura e brilho nas chamas. Por cima do salão de madeira há um teto de vigas e tábuas com três lustres de velas; quando a câmera sobe acima das vigas, o teto some para não tapar o garçom. Em volta, o salão de pedra fica dentro de uma caverna: uma abóbada de rocha com estalactites, fachos de luz fraca que descem de fendas, poeira no ar e uma névoa azul-escura no fundo. Na masmorra, um teto de pedra baixo cobre corredores e salas (visto de cima ele some sozinho) e, por cima das paredes, há rocha bruta no lugar do vazio. Por cima do salão de madeira há um teto de vigas e tábuas com três lustres de velas; quando a câmera sobe acima das vigas, o teto some para não tapar o garçom. Em volta, o salão de pedra fica dentro de uma caverna: uma abóbada de rocha com estalactites, fachos de luz fraca que descem de fendas, poeira no ar e uma névoa azul-escura no fundo. Na masmorra, um teto de pedra baixo cobre corredores e salas (visto de cima ele some sozinho) e, por cima das paredes, há rocha bruta no lugar do vazio. A câmera em terceira pessoa fica em `scripts/world/follow_camera.gd`; ela segue o garçom com suavidade e chega mais perto quando uma parede ficaria no meio.

## Assets e licença

O cenário, as mesas, as cadeiras, os barris e a decoração vêm do KayKit Dungeon Remastered (CC0, licença em `assets/kaykit_dungeon/License.txt`). A comida e os pratos vêm do KayKit Restaurant Bits (CC0, licença em `assets/kaykit_restaurant/License.txt`); os GLTF e os `.bin` ficam juntos para o Godot importar as referências.

Os clientes são aventureiros do KayKit Adventurers e esqueletos do KayKit Character Pack Skeletons, animados com o KayKit Character Animations, todos CC0. As licenças estão em `assets/kaykit_customers/` e `assets/kaykit_skeletons/`.

O atendente usa o mesmo pacote dos clientes (`assets/kaykit_customers/characters/Knight.glb`, CC0), então todos os modelos do jogo estão no repositório. Consulte `ASSET_CREDITS.md`.
