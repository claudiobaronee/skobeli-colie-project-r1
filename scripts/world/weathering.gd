class_name Weathering
extends RefCounted
## Tira o ar de "plástico liso" das peças KayKit sem mudar o estilo: as
## superfícies ficam ásperas e ganham uma sujeira suave por cima da textura,
## projetada no espaço do mundo (triplanar), para não esticar nas peças
## escaladas nem repetir igual em cada ladrilho.
##
## Os materiais trocados ficam num cache: cada material original vira um só
## material gasto, por mais peças que o usem.

const ROUGHNESS := 0.95
const SPECULAR := 0.22
## Tamanho da mancha de sujeira, em metros (maior = manchas maiores).
const GRIME_SCALE := 0.4

static var _cache: Dictionary = {}
static var _grime: NoiseTexture2D


## Gasta todos os materiais debaixo de `root` (só cenário: nos bonecos a
## sujeira fica estranha na pele). `painted` repinta os que têm textura com
## PaintedMaterials.prop; os pratos e a comida ficam com a sujeira simples.
static func apply(root: Node, painted := true) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		apply_mesh(node as MeshInstance3D, painted)
	if root is MeshInstance3D:
		apply_mesh(root as MeshInstance3D, painted)


static func apply_mesh(mesh_instance: MeshInstance3D, painted := true) -> void:
	# Bonecos (malhas com pele) ficam como estão.
	if mesh_instance.mesh == null or mesh_instance.skin != null or mesh_instance.get_parent() is Skeleton3D:
		return
	if mesh_instance.has_meta("weathered") or mesh_instance.material_override != null:
		return
	mesh_instance.set_meta("weathered", true)
	for surface in range(mesh_instance.mesh.get_surface_count()):
		var material := mesh_instance.get_active_material(surface) as StandardMaterial3D
		if material == null or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var paint: bool = painted and material.albedo_texture != null and not material.emission_enabled
		mesh_instance.set_surface_override_material(surface, PaintedMaterials.prop(material) if paint else worn(material))


static func worn(material: StandardMaterial3D) -> StandardMaterial3D:
	var key := material.get_instance_id()
	if _cache.has(key):
		return _cache[key]
	var copy := material.duplicate() as StandardMaterial3D
	copy.roughness = maxf(copy.roughness, ROUGHNESS)
	copy.metallic_specular = SPECULAR
	copy.detail_enabled = true
	copy.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	copy.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	copy.detail_albedo = grime()
	copy.uv2_triplanar = true
	copy.uv2_world_triplanar = true
	copy.uv2_scale = Vector3.ONE * GRIME_SCALE
	copy.uv2_triplanar_sharpness = 4.0
	_cache[key] = copy
	return copy


## Ruído claro (perto de branco) que, multiplicado, escurece de leve a cor em
## manchas irregulares.
static func grime() -> NoiseTexture2D:
	if _grime != null:
		return _grime
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.03
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.55
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.8, 0.77, 0.74))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	ramp.add_point(0.45, Color(0.97, 0.96, 0.95))
	_grime = NoiseTexture2D.new()
	_grime.width = 512
	_grime.height = 512
	_grime.seamless = true
	_grime.noise = noise
	_grime.color_ramp = ramp
	return _grime
