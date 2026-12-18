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
- `Q` ou `Tab`: escolher o próximo grupo da fila; `1`, `2` e `3` escolhem o grupo por posição.
- `R`: começar outro turno depois do resumo final.

## Ciclo do turno

1. Grupos de uma a quatro pessoas esperam na fila no salão da masmorra, do lado de fora da porta, que fica na parede lateral perto da frente da taverna; o primeiro da fila é o que está mais perto da porta. Os perfis têm paciência diferente.
2. Acomode um grupo numa mesa livre que comporte o grupo. As três mesas da frente têm dois lugares e as três do fundo, quatro (as mesas não mostram o número de lugares); o jogo escolhe a menor mesa que serve. Sobre cada grupo da fila aparece um balão com sua posição, um bonequinho por pessoa e uma barra de paciência que vai do verde ao vermelho; um X vermelho marca quem não cabe em nenhuma mesa livre. Escolha com `Q`/`Tab` ou `1`-`3` qual grupo sentar: o escolhido ganha contorno amarelo e é o que `E` acomoda. Sem escolha, `E` acomoda o primeiro grupo que cabe numa mesa livre.
3. Anote o pedido na mesa. Cada grupo escolhe um prato do cardápio, e a cozinha prepara automaticamente no tempo do prato.
4. Retire o pedido no balcão com a animação de pegar; o prato acompanha a mão do atendente. Ele tem duas mãos e cada uma carrega uma coisa: um pedido para entregar ou a louça suja de uma mesa. Dá para levar dois pedidos, ou um pedido e uma louça ao mesmo tempo; os dois quadros embaixo da tela mostram o ícone do que cada mão carrega.
5. Leve à mesa e interaja para usar a animação de serviço; o prato vai da mão para a mesa.
6. Os clientes sentam, fazem gestos de interação durante a refeição, saem e deixam a mesa suja. Recolher a louça libera a mesa, mas ocupa uma mão até você lavá-la na pia, a tina de água na ponta da cozinha: com `E` o garçom fica lavando por 2 segundos para cada mão com louça (um anel sobre ele mostra quanto falta) e não pode andar enquanto lava. Com as duas mãos cheias, não dá para recolher louça nem retirar pedido.
7. Depois de dois minutos o salão fecha: não entra mais ninguém e quem está na fila vai para casa (sem contar como perdido). O garçom termina as mesas ocupadas, serve os pratos, recolhe a louça e leva tudo à pia. Quando todas as mesas estão livres e as mãos vazias, o turno termina num cartão com até três estrelas (pela parte dos grupos atendida), caixa, gorjetas, grupos atendidos, clientes perdidos, grupos mandados para casa, mesas limpas e quanto tempo levou para fechar o salão.

### Interface

A interface usa ícones em vez de texto. No topo ficam o relógio do turno, o caixa, as gorjetas e os grupos atendidos e perdidos; os números dão um pulinho quando mudam. Sobre cada mesa que precisa de algo aparece um balão: o bloquinho quando o grupo quer pedir, o ícone do prato com um anel azul enquanto a cozinha prepara, um ✓ quando o prato está pronto no balcão, uma mão quando ele já está com o atendente e a louça suja depois que o grupo sai. O balão da mesa em que `E` vai agir fica com contorno amarelo. Ao servir, sobem da mesa o valor da conta e a gorjeta. Como a câmera fica atrás do garçom, mesas e grupos fora da tela continuam com o balão, preso na borda do lado em que estão. O código fica em `scripts/ui/`, e os ícones, em `assets/ui_icons/`.

### Cardápio

| Prato | Preparo | Preço por pessoa |
| --- | --- | --- |
| Hambúrguer | 4 s | $10 |
| Prato executivo | 7 s | $16 |
| Jantar especial | 11 s | $24 |

A conta é o preço vezes o número de pessoas do grupo. Grupos com pressa preferem os pratos rápidos; grupos tranquilos preferem os mais caros. O cardápio fica em `scripts/dining_room/menu.gd`.

### Paciência e gorjeta

A paciência do grupo enche ao sentar e enche de novo ao fazer o pedido, com um tempo extra igual ao preparo do prato. Ela gasta enquanto o grupo espera o pedido ser anotado e enquanto espera a comida; a barra do balão da mesa mostra quanto resta, fica vermelha e o balão pulsa quando está acabando. Se acabar, cada cliente do grupo some numa nuvenzinha de poeira, sem pagar, e o pedido é descartado, mesmo que já esteja na mão do atendente.

Ao servir, o grupo paga a conta mais uma gorjeta de até 30% dela, proporcional à paciência que sobrou: servir logo rende a gorjeta cheia, servir no limite não rende nada.

O atendente é o Knight do KayKit Adventurers sem elmo e capa, com animações de espera, caminhada, pegar e interagir. Os clientes usam personagens KayKit com animações de sentar, levantar e interagir; a comida e o prato aparecem na mesa. A cozinha é representada por um temporizador, sem minijogo de preparo.

## Cenário e câmera

A taverna e a masmorra em volta são montadas por `scripts/world/dungeon_tavern.gd`: piso de tábuas dentro, pedra fora, paredes com colisão, pilares com tochas, entulho, luz fria e fraca de cima, luzes quentes de tochas e velas, névoa escura e brilho nas chamas. A câmera em terceira pessoa fica em `scripts/world/follow_camera.gd`; ela segue o garçom com suavidade e chega mais perto quando uma parede ficaria no meio.

## Assets e licença

O cenário, as mesas, as cadeiras, os barris e a decoração vêm do KayKit Dungeon Remastered (CC0, licença em `assets/kaykit_dungeon/License.txt`). A comida e os pratos vêm do KayKit Restaurant Bits (CC0, licença em `assets/kaykit_restaurant/License.txt`); os GLTF e os `.bin` ficam juntos para o Godot importar as referências.

Os clientes são aventureiros do KayKit Adventurers e esqueletos do KayKit Character Pack Skeletons, animados com o KayKit Character Animations, todos CC0. As licenças estão em `assets/kaykit_customers/` e `assets/kaykit_skeletons/`.

O atendente usa o mesmo pacote dos clientes (`assets/kaykit_customers/characters/Knight.glb`, CC0), então todos os modelos do jogo estão no repositório. Consulte `ASSET_CREDITS.md`.
