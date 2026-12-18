---
name: adicionar-asset
description: Traz um modelo 3D, textura ou animação nova para o Restaurante Pequeno (pasta assets) sem quebrar a importação do Godot nem a licença. Use ao adicionar móveis, comidas, personagens ou animações, especialmente de pacotes KayKit.
---

# Adicionar um asset

## Licença primeiro

Todo asset do repositório é CC0. Antes de copiar qualquer arquivo:

- Confirme a licença na página ou no `License.txt` do pacote. Se não for CC0, pare e
  pergunte ao usuário; não adicione.
- Copie o arquivo de licença do pacote para a pasta dele, se ainda não estiver lá.
- Adicione ou atualize a linha do pacote em `ASSET_CREDITS.md`, e o parágrafo de assets
  no `README.md` se for um pacote novo.

## Onde colocar

| Tipo | Pasta |
| --- | --- |
| Restaurante (mesas, comida, cozinha, paredes) | `assets/kaykit_restaurant/` |
| Decoração (plantas, luminárias, prateleiras) | `assets/kaykit_furniture/` |
| Personagens e animações | `assets/kaykit_customers/characters/` e `animations/` |
| Pacote novo | `assets/<autor>_<pacote>/` |

## GLTF

- Um `.gltf` referencia seu `.bin` e a textura `.png` por nome relativo. Copie os três
  juntos e não renomeie um sem os outros.
- Os modelos KayKit do restaurante dividem `restaurantbits_texture.png`; não duplique.
- Prefira `.glb` (tudo num arquivo) quando o pacote oferecer.
- Copie só os modelos que vai usar, não o pacote inteiro.

## Usar no código

Os caminhos ficam em constantes no topo do `restaurant_demo.gd` (`ASSET_DIR`,
`FURNITURE_DIR`, `CUSTOMER_CHARACTER_DIR`, `CUSTOMER_ANIMATION_DIR`). Comidas do cardápio
usam o nome do modelo sem extensão em `Prato.modelo`.

Depois rode `verificar-godot`: o passo de importação acusa GLTF com `.bin` faltando.
