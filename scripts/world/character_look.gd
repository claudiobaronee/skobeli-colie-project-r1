class_name CharacterLook
extends RefCounted
## O acabamento dos bonecos KayKit fora da masmorra: menos plástico e com um
## contorno claro onde a luz pega de raspão, para se destacarem do cenário.

const ROUGHNESS := 0.8
const RIM := 0.3
## Quanto o contorno puxa a cor do próprio boneco (0 = a cor da luz).
const RIM_TINT := 0.55


## Os materiais são os do modelo importado, divididos por todos os bonecos
## iguais: mexer neles uma vez vale para todos e não custa material novo.
static func polish(model: Node) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null:
			continue
		for surface in range(mesh.mesh.get_surface_count()):
			var material := mesh.get_active_material(surface) as StandardMaterial3D
			if material == null or material.rim_enabled:
				continue
			material.roughness = ROUGHNESS
			material.rim_enabled = true
			material.rim = RIM
			material.rim_tint = RIM_TINT
