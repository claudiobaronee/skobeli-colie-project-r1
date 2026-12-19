class_name CeilingGroup
extends Node3D
## Um teto que some quando a câmera sobe acima dele, para nunca tapar a vista
## do garçom em terceira pessoa. Em primeira pessoa (e com a câmera baixa)
## ele aparece. Os filhos somem e voltam juntos; as luzes penduradas ficam
## fora daqui, para a iluminação não mudar quando a câmera mexe.

## Acima desta altura (em metros, no mundo) o teto some.
var hide_above := 4.0
## Uma folga para ele não piscar com a câmera bem na altura do limite.
const MARGIN := 0.15


func _init(p_hide_above := 4.0) -> void:
	hide_above = p_hide_above
	name = "Ceiling"


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var height := camera.global_position.y
	if visible and height > hide_above + MARGIN:
		visible = false
	elif not visible and height < hide_above - MARGIN:
		visible = true
