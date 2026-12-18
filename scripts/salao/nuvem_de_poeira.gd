class_name NuvemDePoeira
extends Node3D
## Nuvenzinha de poeira de desenho animado: algumas bolinhas que crescem,
## sobem e somem. Marca o lugar de onde um cliente sumiu e se apaga sozinha.

const DURACAO := 0.6
const QUANTIDADE_DE_BOLINHAS := 7
const RAIO := 0.28
## Branca e quase opaca; a luz da cena dá volume às bolinhas.
const COR := Color(1.0, 1.0, 1.0, 1.0)
## Fração da animação em que a nuvem fica opaca antes de começar a sumir.
const PARTE_OPACA := 0.55


## Cria uma nuvem em posicao (coordenadas globais) como filha de pai.
static func soltar(pai: Node3D, posicao: Vector3) -> void:
	var nuvem := NuvemDePoeira.new()
	nuvem.name = "NuvemDePoeira"
	pai.add_child(nuvem)
	nuvem.global_position = posicao


func _ready() -> void:
	var malha := SphereMesh.new()
	malha.radius = RAIO
	malha.height = RAIO * 2.0
	malha.radial_segments = 12
	malha.rings = 6
	var tween := create_tween().set_parallel(true)
	for indice in range(QUANTIDADE_DE_BOLINHAS):
		var material := StandardMaterial3D.new()
		material.roughness = 1.0
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = COR
		var bolinha := MeshInstance3D.new()
		bolinha.mesh = malha
		bolinha.material_override = material
		bolinha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angulo := TAU * float(indice) / float(QUANTIDADE_DE_BOLINHAS) + randf_range(-0.3, 0.3)
		var direcao := Vector3(cos(angulo), 0.0, sin(angulo))
		bolinha.position = direcao * 0.15 + Vector3(0.0, randf_range(0.25, 0.6), 0.0)
		bolinha.scale = Vector3.ONE * 0.4
		add_child(bolinha)
		var destino := bolinha.position + direcao * randf_range(0.35, 0.55) + Vector3(0.0, randf_range(0.2, 0.45), 0.0)
		tween.tween_property(bolinha, "position", destino, DURACAO).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(bolinha, "scale", Vector3.ONE * randf_range(1.2, 1.6), DURACAO).set_ease(Tween.EASE_OUT)
		tween.tween_property(material, "albedo_color:a", 0.0, DURACAO * (1.0 - PARTE_OPACA)).set_delay(DURACAO * PARTE_OPACA)
	tween.chain().tween_callback(queue_free)
