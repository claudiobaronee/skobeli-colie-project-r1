class_name PaintedMaterials
extends RefCounted
## A biblioteca de materiais pintados do jogo. Cada função devolve um material
## pronto, guardado e dividido por tudo o que o usa; as cores e forças vêm de
## data/ambience_style.tres (AmbienceStyle), e o vento e as pinceladas, de
## data/world_style.tres. Os shaders ficam em shaders/stylized/.
##
## Madeira, pedra, tijolo, reboco e telha das peças feitas em código (sem UV boa)
## continuam em VillageKit.surface_material; terra e caminhos, em
## VillageKit.terrain_material.

const LOOK: AmbienceStyle = preload("res://data/ambience_style.tres")
const KIT := preload("res://shaders/stylized/painted_kit.gdshader")
const CLOTH := preload("res://shaders/stylized/painted_cloth.gdshader")
const CRYSTAL := preload("res://shaders/stylized/crystal.gdshader")
const MUSHROOM := preload("res://shaders/stylized/glow_mushroom.gdshader")
const FLAME := preload("res://shaders/stylized/painted_flame.gdshader")
const GLASS := preload("res://shaders/stylized/window_glow.gdshader")
const SMOKE := preload("res://shaders/stylized/chimney_smoke.gdshader")
const MOTES := preload("res://shaders/stylized/floating_motes.gdshader")
const CAVE_ROCK := preload("res://scripts/world/rock_mass.gdshader")

static var _made := {}


## O material `key`, feito uma vez com `shader` e os `values` (nome -> valor).
static func _make(key: String, shader: Shader, values: Dictionary) -> ShaderMaterial:
	if not _made.has(key):
		var material := ShaderMaterial.new()
		material.shader = shader
		VillageKit.STYLE.apply(material)
		for value: String in values:
			material.set_shader_parameter(value, values[value])
		material.resource_name = key
		_made[key] = material
	return _made[key]


# --- Casas -------------------------------------------------------------------------

## O material pintado de uma superfície do kit das casas, ou null se ela fica como está
## (o vidro, que glow_windows acende, e as trepadeiras).
static func house_part(source: StandardMaterial3D) -> ShaderMaterial:
	var kind := source.resource_name
	if kind == "MI_RoundTiles":
		return roof(0)
	if kind == "MI_WoodTrim_Wear":
		return _house_part(source, {"detail": 0.85, "patch_color": Color("d9b894"), "edge_light": LOOK.edge_light})
	if kind == "MI_WoodTrim":
		return _house_part(source, {"detail": 0.8, "patch_color": Color("c9a183"), "edge_light": LOOK.edge_light, "foot": 0.5})
	if kind == "MI_Plaster":
		return _house_part(source, {"detail": 0.5, "albedo_color": Color("fff3e0"), "patch_color": Color("f5d3a8"), "patch_size": 1.6, "foot": 0.7, "strokes": 0.3, "gain": 1.3})
	if kind in ["MI_Brick", "MI_UnevenBrick", "MI_RockTrim"]:
		return _house_part(source, {"detail": 0.75, "patch_color": Color("cdb4c6"), "patch_size": 0.5, "edge_light": LOOK.edge_light * 0.6, "moss": 0.35, "foot": 0.6})
	if kind == "MI_MetalOrnaments":
		return _house_part(source, {"detail": 0.9, "edge_light": LOOK.edge_light, "metallic": 0.35, "roughness": 0.45, "specular": 0.6})
	return null


static func _house_part(source: StandardMaterial3D, values: Dictionary) -> ShaderMaterial:
	var all := {
		"albedo_texture": source.albedo_texture, "albedo_color": source.albedo_color, "patches": LOOK.patches, "moss_color": LOOK.moss,
	}
	if source.normal_texture != null:
		all["normal_texture"] = source.normal_texture
		all["relief"] = VillageKit.SURFACE_RELIEF
	all.merge(values, true)
	return _make("house_" + source.resource_name, KIT, all)


## O telhado de telhas, numa das cores de AmbienceStyle.roof_colors.
static func roof(index: int, two_sided := false) -> ShaderMaterial:
	var pick := posmod(index, LOOK.roof_colors.size())
	var material := _make("roof_%d_%s" % [pick, two_sided], _two_sided() if two_sided else KIT, {
		"albedo_texture": load(VillageKit.VILLAGE_DIR + "T_RoundTiles_BaseColor.png"),
		"normal_texture": load(VillageKit.VILLAGE_DIR + "T_RoundTiles_Normal.png"),
		"relief": 0.7, "detail": 0.8, "paint_color": LOOK.roof_colors[pick], "paint": LOOK.roof_paint,
		"patch_color": Color("d8a9c4"), "patch_size": 0.35, "patches": LOOK.patches, "edge_light": LOOK.edge_light,
		"moss_color": LOOK.moss, "moss": LOOK.roof_moss,
	})
	return material


static func _two_sided() -> Shader:
	if not _made.has("kit_two_sided"):
		var shader := Shader.new()
		shader.code = KIT.code.replace("render_mode diffuse_lambert_wrap;", "render_mode diffuse_lambert_wrap, cull_disabled;")
		_made["kit_two_sided"] = shader
	return _made["kit_two_sided"]


## Pinta o telhado, a porta e as venezianas de uma casa montada; `index` escolhe as cores.
static func paint_house(house: Node3D, index: int) -> void:
	for node in house.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		for surface in range(instance.mesh.get_surface_count() if instance.mesh != null else 0):
			var material := instance.mesh.surface_get_material(surface) as ShaderMaterial
			if material == null:
				continue
			if material == roof(0):
				instance.set_surface_override_material(surface, roof(index))
			elif material.resource_name == "house_MI_WoodTrim_Wear":
				instance.set_surface_override_material(surface, _door(material, index))


static func _door(base: ShaderMaterial, index: int) -> ShaderMaterial:
	var pick := posmod(index, LOOK.door_colors.size())
	var key := "door_%d" % pick
	if not _made.has(key):
		var material := base.duplicate() as ShaderMaterial
		material.set_shader_parameter("paint_color", LOOK.door_colors[pick])
		material.set_shader_parameter("paint", LOOK.door_paint)
		_made[key] = material
	return _made[key]


static func window() -> ShaderMaterial:
	return _make("window", GLASS, {"light_color": LOOK.window_light, "energy": LOOK.window_glow})


## O cômodo que se vê pelas treliças: a mesma luz das janelas, bem mais fraca.
static func inside() -> ShaderMaterial:
	return _make("inside", GLASS, {"light_color": LOOK.window_light.lerp(Color("8a4a3a"), 0.45), "energy": LOOK.window_glow * 0.22})


static func smoke() -> ShaderMaterial:
	return _make("smoke", SMOKE, {"smoke_color": LOOK.smoke_color, "opacity": LOOK.smoke_opacity, "rise": LOOK.smoke_height, "reach": LOOK.smoke_distance})


# --- Móveis e enfeites --------------------------------------------------------------

## As peças KayKit (móveis, paredes da masmorra, barris), que dividem uma textura só.
static func prop(source: StandardMaterial3D) -> ShaderMaterial:
	return _make("prop_" + source.albedo_texture.resource_path + source.albedo_color.to_html(), KIT, {
		"albedo_texture": source.albedo_texture, "albedo_color": source.albedo_color,
		"patch_color": Color("dcc0ac"), "patch_size": 0.6, "patches": LOOK.patches * LOOK.furniture_paint, "honey": LOOK.furniture_paint, "strokes": 0.45,
		"edge_light": LOOK.edge_light * LOOK.furniture_paint * 1.5,
	})


## Madeira, ferro e vidro aceso na mesma malha (PropMesh): a cor vem do vértice.
static func trinket() -> ShaderMaterial:
	return _make("trinket", KIT, {
		"use_vertex_color": true, "patch_color": Color("d2b29c"), "patch_size": 0.4, "patches": LOOK.patches * 0.7, "edge_light": 0.0, "glow_energy": 1.7,
	})


static func metal(color: Color) -> ShaderMaterial:
	return _make("metal_" + color.to_html(), KIT, {
		"albedo_color": color, "patch_color": Color("c8b4c8"), "patch_size": 0.3, "patches": LOOK.patches, "edge_light": LOOK.edge_light,
		"metallic": 0.35, "roughness": 0.45, "specular": 0.6,
	})


## Pano liso ou listrado (`stripes` pares de listras na largura).
static func cloth(color: Color, stripe := Color.WHITE, stripes := 0.0, flutter := 0.0, folds := 0.0) -> ShaderMaterial:
	return _make("cloth_%s_%s_%s_%s_%s" % [color.to_html(), stripe.to_html(), stripes, flutter, folds], CLOTH, {
		"cloth_color": color, "stripe_color": stripe, "stripes": stripes, "flutter": flutter, "folds": folds,
	})


## O pano com a cor em cada vértice (as bandeirolas).
static func bunting() -> ShaderMaterial:
	return _make("bunting", CLOTH, {"use_vertex_color": true, "flutter": 0.09})


## Um tapete com desenho (`pattern`).
static func rug(pattern: Texture2D) -> ShaderMaterial:
	return _make("rug_%d" % pattern.get_instance_id(), CLOTH, {"pattern": pattern, "weave": 0.45})


static func flame() -> ShaderMaterial:
	return _make("flame", FLAME, {})


# --- Cavernas -----------------------------------------------------------------------

## A rocha pintada da masmorra. `level` é o chão especial do nível (AmbienceStyle.level_tints);
## `ores` liga o que vem dos vértices da RockMass: o veio e as rachaduras.
static func cave_rock(level := "", tint := Color.WHITE, ores := false) -> ShaderMaterial:
	var hue: Color = LOOK.level_tints.get(level, Color.WHITE)
	return _make("cave_%s_%s_%s" % [level, tint.to_html(), ores], CAVE_ROCK, {
		"rock_albedo": VillageKit.texture("rock_face_03_diff"), "rock_normal": VillageKit.texture("rock_face_03_nor_gl"),
		"rock_tint": Vector3(tint.r, tint.g, tint.b), "ores": ores, "paint": LOOK.rock_paint,
		"rock_shade": LOOK.rock_shade * hue, "rock_light": LOOK.rock_light * hue, "rock_accent": LOOK.rock_accent * hue,
		"moss_color": LOOK.cave_moss * hue, "moss": LOOK.cave_moss_amount,
	})


static func crystal(color: Color) -> ShaderMaterial:
	var rim := Color.from_hsv(fposmod(color.h + 0.12, 1.0), color.s * 0.75, 1.0)
	return _make("crystal_" + color.to_html(), CRYSTAL, {"crystal_color": color, "rim_color": rim, "energy": LOOK.crystal_glow, "pulse": LOOK.crystal_pulse})


static func mushroom(cap: Color, glow: Color, energy := 1.0) -> ShaderMaterial:
	return _make("mushroom_%s_%s_%s" % [cap.to_html(), glow.to_html(), energy], MUSHROOM, {"cap_color": cap, "glow_color": glow, "energy": energy})


## Pontos de luz no ar da caverna (o mesmo shader dos vaga-lumes, num material próprio).
static func motes(color: Color) -> ShaderMaterial:
	return _make("motes_" + color.to_html(), MOTES, {
		"mote_color": color, "energy": 1.6, "size": 0.07, "wander": 0.7, "pace": 0.22, "blink": 0.5, "reach": LOOK.mote_distance,
	})
