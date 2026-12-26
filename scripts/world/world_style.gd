class_name WorldStyle
extends Resource
## A direção de arte do mundo lá fora: as cores pintadas, o vento, a grama, o
## tom do fundo e a vida no ar. Tudo é só visual.
## Para ajustar, abra data/world_style.tres com dois cliques no painel de
## arquivos do Godot, mude no inspetor, salve e rode de novo.

@export_group("Cores do campo")
## A grama vai de uma destas cores para a outra em manchas largas. O chão usa as
## mesmas, para a grama nascer dele.
@export var meadow_deep := Color("3d7d4c")
@export var meadow_fresh := Color("86b84a")
## As manchas de grama dourada.
@export var meadow_gold := Color("cdbb55")
## O musgo do chão da floresta.
@export var forest_floor := Color("3f7455")

@export_group("Copas e folhas")
@export var tree_shade := Color("2a6b4e")
@export var tree_light := Color("9acb55")
@export var pine_shade := Color("1f5c5a")
@export var pine_light := Color("6db074")
## A árvore retorcida e a amoreira.
@export var blossom_shade := Color("86305f")
@export var blossom_light := Color("f07f98")
## Algumas árvores ganham esta cor na copa, e esta é a chance de cada uma.
@export var accent_light := Color("f2b45c")
@export_range(0.0, 1.0, 0.01) var accent_chance := 0.14
## Quanto a cor pintada cobre a da textura do modelo.
@export_range(0.0, 1.0, 0.05) var leaf_paint := 0.85
## Quanto a copa é iluminada como um volume redondo, e não folha por folha.
@export_range(0.0, 1.0, 0.05) var leaf_puff := 0.75
## Até onde as copas têm a segunda camada de folhas, em metros (0 desliga).
@export_range(0.0, 80.0, 1.0, "suffix:m") var crown_distance := 45.0

@export_group("Vento")
@export_range(0.0, 3.0, 0.05) var wind_strength := 1.0
@export_range(0.0, 3.0, 0.05) var wind_speed := 1.0
@export var wind_direction := Vector2(1.0, 0.35)

@export_group("Grama e flores")
## Tufos por metro quadrado: o que mais pesa nesta lista.
@export_range(0.0, 20.0, 0.5) var grass_density := 9.0
@export_range(0.05, 0.6, 0.01, "suffix:m") var grass_height := 0.2
## Metade dos tufos some a esta distância; a outra metade, mais larga, segue até a segunda.
@export_range(5.0, 60.0, 1.0, "suffix:m") var grass_near := 20.0
@export_range(10.0, 90.0, 1.0, "suffix:m") var grass_far := 42.0
## Florzinhas por metro quadrado, dentro dos canteiros.
@export_range(0.0, 10.0, 0.25) var flower_density := 2.5
@export var flower_colors: Array[Color] = [Color("fff4e0"), Color("ffd05a"), Color("f58fb0"), Color("b592f0"), Color("7fb4f5")]

@export_group("Acabamento pintado")
## Quanto da foto original aparece no chão, na pedra e na madeira.
@export_range(0.0, 1.0, 0.05) var photo_detail := 0.3
## A força das pinceladas.
@export_range(0.0, 1.0, 0.05) var brush := 0.5

@export_group("Profundidade")
## A cor que as plantas, as pedras e o chão ganham longe.
@export var far_tint := Color("7577c4")
@export_range(0.0, 60.0, 1.0, "suffix:m") var far_start := 14.0
@export_range(10.0, 150.0, 1.0, "suffix:m") var far_end := 75.0
## Quanto puxa para a cor de longe e quanto a cor própria desbota.
@export_range(0.0, 1.0, 0.05) var far_amount := 0.55
@export_range(0.0, 1.0, 0.05) var far_desaturate := 0.4

@export_group("Vida no ar")
## Quantos há no mapa inteiro (0 desliga).
@export_range(0, 2000, 10) var fireflies := 700
@export_range(0, 4000, 10) var dust_motes := 1400
@export_range(0, 2000, 10) var falling_leaves := 420
@export var firefly_color := Color("ffe27a")
@export_range(0.0, 6.0, 0.1) var firefly_glow := 3.0


static var _noise: NoiseTexture2D


## Passa a um material dos shaders de shaders/stylized/ o que é de todos eles.
func apply(material: ShaderMaterial) -> ShaderMaterial:
	material.set_shader_parameter("style_noise", noise())
	var toward := wind_direction.normalized() if wind_direction.length() > 0.01 else Vector2.RIGHT
	for entry: Array in [
		["meadow_deep", meadow_deep], ["meadow_fresh", meadow_fresh], ["meadow_gold", meadow_gold], ["forest_floor", forest_floor],
		["wind_direction", toward], ["wind_strength", wind_strength], ["wind_speed", wind_speed], ["brush", brush],
		["far_tint", far_tint], ["far_start", far_start], ["far_end", maxf(far_end, far_start + 1.0)], ["far_amount", far_amount], ["far_desaturate", far_desaturate],
	]:
		material.set_shader_parameter(entry[0], entry[1])
	return material


## O ruído das manchas, das pinceladas e das rajadas, um só para tudo.
static func noise() -> Texture2D:
	if _noise == null:
		var shape := FastNoiseLite.new()
		shape.seed = 77
		shape.frequency = 0.012
		shape.fractal_octaves = 4
		_noise = NoiseTexture2D.new()
		_noise.width = 256
		_noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = shape
	return _noise
