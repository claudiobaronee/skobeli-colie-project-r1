# Restaurante Pequeno

Protótipo 3D em **Godot 4.7** (renderizador GL Compatibility) escrito em **GDScript**.
O jogador é um garçom num turno de 2 minutos: acomoda grupos da fila em 6 mesas, anota
pedidos, retira no balcão, serve e leva a louça para a pia. A cozinha é só um temporizador.

As regras do jogo, os controles e o cardápio estão no `README.md`. Ele descreve a
jogabilidade atual: toda mudança de jogabilidade atualiza o README no mesmo PR.

## Estrutura

- `main.tscn`: só um `Node3D` com `scripts/restaurant_demo.gd`. A cena inteira é montada
  por código; não há outras cenas `.tscn`.
- `scripts/restaurant_demo.gd`: monta sala, rua, móveis, garçom (Knight do KayKit), HUD,
  câmera, input e o ciclo do turno. É grande; regra de jogo nova vai para `scripts/salao/`.
- `scripts/salao/`: lógica do salão em classes `RefCounted` com `class_name`:
  `Fila`, `Mesa`, `GrupoDeClientes`, `Pedido`, `Prato`, `Cardapio`, `NuvemDePoeira`.
- `assets/`: modelos KayKit, todos CC0. Créditos em `ASSET_CREDITS.md`.

## Convenções

- Nomes do domínio em português (`Mesa`, `Pedido`, `esperar_comida`). Código e comentários
  novos em português.
- GDScript tipado: tipos em parâmetros, retornos, variáveis e arrays (`Array[Mesa]`).
- Documentação com `##` acima da classe, constante ou função.
- Estados como `enum Estado` + dicionário `TRANSICOES`, mudados só por `_mudar_estado`
  (veja `mesa.gd`).
- Componentes avisam o demo por `signal`; não guardam referência ao demo.
- Ações de input são registradas em código (`_add_key_action` em `restaurant_demo.gd`),
  não no `project.godot`.
- Números de balanceamento ficam em constantes nomeadas no topo do arquivo.
- Indentação com tabs.

## Como rodar e verificar

- Jogar: abrir `project.godot` no Godot 4.7 e apertar F5.
- Sem abrir o editor: skill `verificar-godot` (importa, checa a sintaxe de cada script e
  roda o jogo alguns segundos procurando `SCRIPT ERROR`).
- Ainda não há testes automatizados.

## Skills deste projeto (`.claude/skills/`)

- `escrever-pedido`: transforma uma ideia solta num pedido claro antes de codar.
- `verificar-godot`: checagem headless depois de editar `.gd` ou `.tscn`.
- `componente-do-salao`: padrão para criar ou alterar classes em `scripts/salao/`.
- `balancear-turno`: onde ficam os números do jogo e o que atualizar junto.
- `adicionar-asset`: trazer modelos novos sem quebrar GLTF nem licença.

O `.claude/settings.json` também habilita os pacotes `godot` e `disciplines` de
[awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills).
Quando uma skill de lá contradisser este arquivo, vale este arquivo.

Opcional, por máquina: o servidor MCP [godot-mcp](https://github.com/Coding-Solo/godot-mcp)
deixa o Claude abrir o editor, rodar o jogo e ler o log de debug. Ele precisa de Node 18+
e do caminho do Godot de cada pessoa, por isso não fica no repositório:

    # Windows (PowerShell ou cmd)
    claude mcp add godot -e GODOT_PATH="C:/caminho/Godot_v4.7.2-stable_win64.exe" -- cmd /c npx -y @coding-solo/godot-mcp@0.1.1
    # macOS / Linux
    claude mcp add godot -e GODOT_PATH="/caminho/godot" -- npx -y @coding-solo/godot-mcp@0.1.1

## Fluxo de trabalho

- Uma branch e um PR por mudança, com título e descrição em português.
- Assets novos só com licença CC0 e crédito em `ASSET_CREDITS.md`.
