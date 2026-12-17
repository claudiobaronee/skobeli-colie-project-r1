# Restaurante Pequeno — MVP de salão

Protótipo em Godot 4 para testar um turno curto de atendimento num restaurante 3D amplo, com entrada, salão de seis mesas, balcão e área de cozinha.

## Como abrir

1. Extraia esta pasta se ela estiver compactada.
2. No Godot 4, escolha **Importar** e selecione `project.godot`.
3. Baixe o personagem Diner Waiter da Poly Molly e coloque `diner_waiter.glb` em `assets/` (o arquivo não é redistribuído neste repositório por causa da licença do modelo).
4. Aguarde a importação dos modelos GLTF e execute o projeto.

## Controles

- `W A S D`: andar pela sala.
- `E`: executar a ação indicada no HUD.
- `R`: começar outro turno depois do resumo final.

## Ciclo do turno

1. Clientes entram na fila; os perfis têm paciência diferente.
2. Acomode um grupo numa mesa livre.
3. Anote o pedido na mesa. A cozinha prepara automaticamente em cinco segundos.
4. Retire o pedido no balcão com a animação de pegar; o hambúrguer acompanha a mão do atendente.
5. Leve à mesa e interaja para usar a animação de serviço; o hambúrguer vai da mão para o prato.
6. Os clientes sentam, fazem gestos de interação durante a refeição, saem e deixam a mesa suja para limpeza.
7. O turno termina em dois minutos e mostra caixa, grupos atendidos, clientes perdidos e mesas limpas.

O personagem é o atendente low-poly com animações de espera e caminhada. Os clientes usam personagens KayKit com animações de sentar, levantar e interagir; a comida e o prato aparecem na mesa. A cozinha é representada por um temporizador, sem minijogo de preparo.

## Assets e licença

Os modelos do salão e da cozinha vêm do KayKit Restaurant Bits. A licença CC0 incluída no pacote está em `assets/kaykit_restaurant/License.txt`. Os GLTF e arquivos `.bin` associados foram mantidos juntos para que o Godot consiga importar as referências corretamente.

Plantas, luminárias e prateleira decorativa vêm do KayKit Furniture Bits, CC0. A licença está em `assets/kaykit_furniture/License.txt`.

Os clientes e as animações vêm do KayKit Adventurers e KayKit Character Animations, ambos CC0. As licenças estão em `assets/kaykit_customers/`.

O atendente `assets/diner_waiter.glb` é da Poly Molly. A licença permite uso comercial e inclusão no jogo, mas não a redistribuição do GLB como asset separado; por isso, esse arquivo deve ser baixado separadamente pelo desenvolvedor. Consulte `ASSET_CREDITS.md`.
