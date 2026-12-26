class_name AmbienceStyle
extends Resource
## A direção de arte do que foi feito por mãos e do que fica debaixo da terra: as
## casas do vilarejo, o salão e a masmorra. A mata, o campo e o vento ficam em
## data/world_style.tres. Tudo é só visual.
## Para ajustar, abra data/ambience_style.tres com dois cliques no painel de
## arquivos do Godot, mude no inspetor, salve e rode de novo.

@export_group("Casas")
## Os telhados das casas, sorteados por casa; o do restaurante é sempre o primeiro.
@export var roof_colors: Array[Color] = [Color("e0633f"), Color("4f8f98"), Color("b05c62"), Color("d9903c")]
## Portas e venezianas pintadas, na mesma ordem dos telhados.
@export var door_colors: Array[Color] = [Color("8a5a3c"), Color("b5563c"), Color("3f7f86"), Color("4f7a4a")]
## Quanto a cor cobre a da textura.
@export_range(0.0, 1.0, 0.05) var roof_paint := 0.8
@export_range(0.0, 1.0, 0.05) var door_paint := 0.7
## O musgo dos telhados e do pé das paredes.
@export var moss := Color("7f9a4a")
@export_range(0.0, 1.0, 0.05) var roof_moss := 0.45
## As manchas de outro tom nas pedras, no reboco e na madeira.
@export_range(0.0, 1.0, 0.05) var patches := 0.6
## A quina clara, como pincelada de luz.
@export_range(0.0, 1.0, 0.05) var edge_light := 0.4
@export var window_light := Color("ffb257")
@export_range(0.0, 4.0, 0.05) var window_glow := 1.5

@export_group("Fumaça das chaminés")
## Baforadas por chaminé (0 desliga).
@export_range(0, 40, 1) var smoke_puffs := 16
@export var smoke_color := Color("e9dcea")
@export_range(0.0, 1.0, 0.05) var smoke_opacity := 0.34
@export_range(1.0, 12.0, 0.5, "suffix:m") var smoke_height := 6.5
@export_range(10.0, 120.0, 5.0, "suffix:m") var smoke_distance := 70.0

@export_group("Enfeites")
## Placas, vasos, floreiras, bandeirolas, cortinas e ervas penduradas.
@export var trinkets := true
@export_range(5.0, 80.0, 1.0, "suffix:m") var trinket_distance := 45.0
@export var bunting_colors: Array[Color] = [Color("e8604c"), Color("f4c04e"), Color("4fa39a"), Color("f3ead2"), Color("9a6fc0")]
@export var curtain_color := Color("3f7580")

@export_group("Interiores")
@export var lamp_light := Color("ffa95a")
@export_range(0.0, 4.0, 0.05) var lamp_energy := 1.9
## O lampião do teto desenha sombra (só de perto).
@export var lamp_shadows := true
## Quanto as peças do salão e das salas são repintadas (0 = a cor do modelo).
@export_range(0.0, 1.0, 0.05) var furniture_paint := 0.6

@export_group("Rocha das cavernas")
@export var rock_shade := Color("4d4474")
@export var rock_light := Color("b7a2b4")
## O tom das manchas largas.
@export var rock_accent := Color("5593a3")
@export var cave_moss := Color("4f9a78")
@export_range(0.0, 1.0, 0.05) var cave_moss_amount := 0.5
## Quanto a pintura cobre a foto da rocha.
@export_range(0.0, 1.0, 0.05) var rock_paint := 0.75
## O que cada tipo de nível multiplica na rocha: cripta, água, teias, biblioteca e trono.
@export var level_tints: Dictionary[String, Color] = {
	"": Color("ffffff"), "water": Color("c4f4ee"), "webs": Color("e8d4ff"), "library": Color("ffe2b4"), "throne": Color("ffc9c2"),
}

@export_group("Luz das cavernas")
## A luz de ambiente, por cima da que cada nível já tinha.
@export_range(0.5, 8.0, 0.05) var cave_ambient := 3.4
## As cores dos cristais e pontos de luz: azul, violeta, turquesa e âmbar.
@export var glow_colors: Array[Color] = [Color("3f7dff"), Color("8d4dff"), Color("1fd6b8"), Color("ff9a2e")]
@export_range(0.0, 4.0, 0.05) var crystal_glow := 0.8
@export_range(0.0, 1.0, 0.05) var crystal_pulse := 0.25
@export_range(0.0, 4.0, 0.05) var accent_energy := 2.8
@export_range(1.0, 12.0, 0.5, "suffix:m") var accent_reach := 8.0
## A neblina baixa de cada caverna (0 desliga).
@export_range(0.0, 1.0, 0.01) var cave_mist := 0.12

@export_group("Vida das cavernas")
## Partículas por caverna (0 desliga) e até onde aparecem.
@export_range(0, 200, 5) var cave_motes := 60
@export_range(5.0, 40.0, 1.0, "suffix:m") var mote_distance := 22.0
## Fios de luz pendurados do teto, por caverna.
@export_range(0, 40, 1) var glow_strands := 9
## Moitas de cristal a mais, por caverna.
@export_range(0, 10, 1) var accent_crystals := 3
