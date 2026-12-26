class_name GameFeelConfig
extends Resource
## Os números do "game feel": quanto os botões perdoam, quanto a vista treme,
## quanto o tempo para. Nenhum deles muda velocidade, alcance, dano ou colisão.
## Para ajustar, abra data/game_feel.tres com dois cliques no painel de
## arquivos do Godot, mude no inspetor, salve e rode de novo. Zero desliga.

@export_group("Botões que perdoam")
## Apertou o dash ou o golpe um pouco antes de ele poder sair: o jogo guarda o
## botão por este tempo e o solta assim que der (o "jump buffering").
@export_range(0.0, 0.4, 0.01, "suffix:s") var input_buffer := 0.15
## O inimigo saiu do alcance há menos que isto quando a espada desce: ainda
## conta (o "coyote time" do golpe). Esquiva continua escapando.
@export_range(0.0, 0.3, 0.01, "suffix:s") var hit_grace := 0.1

@export_group("Hitstop")
## Quanto o tempo para num golpe crítico.
@export_range(0.0, 0.2, 0.005, "suffix:s") var hitstop_critical := 0.065
## Quanto para no golpe que mata um inimigo forte ou o chefe.
@export_range(0.0, 0.25, 0.005, "suffix:s") var hitstop_heavy := 0.11
## A velocidade do jogo durante a parada (0 congela de vez).
@export_range(0.0, 1.0, 0.01) var hitstop_speed := 0.05
## Descanso mínimo entre duas paradas, para muitos golpes seguidos não travarem.
@export_range(0.0, 1.0, 0.01, "suffix:s") var hitstop_rest := 0.2
## É crítico o golpe que mata ou que tira pelo menos esta parte da vida cheia.
@export_range(0.05, 1.0, 0.05) var critical_fraction := 0.5
## O mesmo para um golpe que o jogador leva.
@export_range(0.05, 1.0, 0.05) var hurt_critical_fraction := 0.3

@export_group("Tremor da câmera")
## Multiplica todo tremor (o jogador também tem o dele no menu do Esc).
@export_range(0.0, 2.0, 0.05) var shake_strength := 1.0
## O maior giro da vista, com o tremor no máximo.
@export_range(0.0, 8.0, 0.1, "suffix:°") var shake_angle := 2.0
## Quanto do tremor some por segundo.
@export_range(0.5, 10.0, 0.1) var shake_decay := 3.2
## O tremor do golpe mais fraco e do mais forte que o jogador dá.
@export_range(0.0, 1.0, 0.01) var shake_hit_min := 0.28
@export_range(0.0, 1.0, 0.01) var shake_hit_max := 0.65
## A força (dano, mais um pouco pelo empurrão) que já treme no máximo.
@export_range(1.0, 20.0, 0.5) var shake_full_force := 8.0
## O tremor do golpe mais fraco e do mais forte que o jogador leva.
@export_range(0.0, 1.0, 0.01) var shake_hurt_min := 0.35
@export_range(0.0, 1.0, 0.01) var shake_hurt_max := 0.9
## A picareta na rocha, e na rocha que não quebra.
@export_range(0.0, 1.0, 0.01) var shake_rock := 0.3
@export_range(0.0, 1.0, 0.01) var shake_hard_rock := 0.45

@export_group("Squash e stretch")
## Quanto o inimigo achata no golpe mais forte (0,25: um quarto da altura).
@export_range(0.0, 0.6, 0.01) var squash_enemy := 0.26
## Quanto a ferramenta na mão se deforma ao acertar.
@export_range(0.0, 0.6, 0.01) var squash_tool := 0.16
## Quanto tempo leva para voltar à forma.
@export_range(0.05, 0.8, 0.01, "suffix:s") var squash_time := 0.28
## Quanto a vista desce quando o dash pousa.
@export_range(0.0, 0.2, 0.005, "suffix:m") var landing_dip := 0.05

@export_group("Partículas")
## Poeira na saída e no pouso do dash e da esquiva.
@export_range(0, 40) var dust_amount := 12
## Faíscas e lascas no golpe mais fraco e no mais forte.
@export_range(0, 60) var hit_particles_min := 6
@export_range(0, 60) var hit_particles_max := 22
