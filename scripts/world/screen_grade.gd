class_name ScreenGrade
extends CanvasLayer
## A camada do acabamento de tela (screen_grade.gdshader), por cima do 3D e
## por baixo da interface.

const SHADER := preload("res://scripts/world/screen_grade.gdshader")

## O tom das sombras e das luzes; null deixa o do shader (frio nas sombras,
## quente nas luzes). As Catacumbas puxam tudo para o azul-esverdeado.
var shadow_tint: Variant = null
var light_tint: Variant = null


func _ready() -> void:
	name = "ScreenGrade"
	layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = SHADER
	if shadow_tint != null:
		material.set_shader_parameter("shadow_tint", shadow_tint)
	if light_tint != null:
		material.set_shader_parameter("light_tint", light_tint)
	rect.material = material
	add_child(rect)
