# Skills open source deste projeto

Cópias sem alteração de skills públicas, para o Claude Code (e outros agentes que leem
`.claude/skills/`) usar neste repositório. Para atualizar, copie de novo da origem no
commit desejado e troque o commit nesta tabela.

| Skills | Origem | Commit | Licença |
| --- | --- | --- | --- |
| 16 de Godot 4: `godot-gdscript`, `godot-nodes-scenes`, `godot-signals-groups`, `godot-resources`, `godot-3d-essentials`, `godot-2d-movement`, `godot-physics`, `godot-animation`, `godot-ui-control`, `godot-shaders`, `godot-audio`, `godot-tilemap`, `godot-multiplayer`, `godot-export`, `godot-csharp`, `godot-gdscript-headless-testing` | [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) | `47ad654` | Apache-2.0 |
| 16 de design e sistemas de jogo: `game-feel`, `game-ui-ux`, `camera-systems`, `input-systems`, `level-design`, `game-ai`, `ai-behavior-trees-utility-ai`, `save-systems`, `audio-design`, `shader-programming`, `physics-tuning`, `procedural-gen`, `performance-optimization`, `dialogue-systems`, `game-visuals`, `create-game-assets` | mesma | `47ad654` | Apache-2.0 |
| Fluxos: `prototype-fast`, `game-jam`, `game-docs` | mesma | `47ad654` | Apache-2.0 |
| `prompt-engineering`: reescreve e melhora prompts | [PhAlves23/prompt-engineering-skill](https://github.com/PhAlves23/prompt-engineering-skill) | `01e1745` | MIT |
| `karpathy-guidelines`: regras para o agente pensar antes, fazer o mínimo e mudanças cirúrgicas | [multica-ai/andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills) | `2c60614` | MIT |
| `skill-creator`: cria e melhora skills novas | [anthropics/skills](https://github.com/anthropics/skills) | `c82f95b` | Apache-2.0 (`skill-creator/LICENSE.txt`) |

Os textos das licenças estão em `.claude/licenses/`.

O Godot ignora pastas que começam com ponto, então os `.gd` de exemplo dentro de
`.claude/skills/` não entram no projeto.

## O que os scripts fazem

- Os scripts das skills de Godot e de design (Python e `.gd` de exemplo) só leem
  arquivos do projeto; não acessam a rede nem rodam comandos externos.
- O `skill-creator` usa a rede de propósito: os scripts de avaliação chamam `claude -p`
  para testar quando uma skill dispara, e o visualizador sobe um servidor HTTP local e abre
  o navegador.
