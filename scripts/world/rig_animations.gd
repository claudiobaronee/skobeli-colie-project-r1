class_name RigAnimations
extends RefCounted
## As animações do KayKit Character Animations (CC0) para os personagens de
## rig médio (aventureiros e esqueletos). Os pacotes são lidos uma vez e os
## clipes ficam guardados pelo nome curto ("Idle_A", "Melee_1H_Attack_Chop").

const DIR := "res://assets/kaykit_customers/animations/"
const PACKS: Array[String] = [
	"Rig_Medium_General.glb",
	"Rig_Medium_MovementBasic.glb",
	"Rig_Medium_MovementAdvanced.glb",
	"Rig_Medium_CombatMelee.glb",
	"Rig_Medium_CombatRanged.glb",
	"Rig_Medium_Special.glb",
	"Rig_Medium_Simulation.glb",
]

static var _clips: Dictionary = {}


static func clip(clip_name: String) -> Animation:
	if _clips.is_empty():
		_load_packs()
	return _clips.get(clip_name)


static func _load_packs() -> void:
	for file_name in PACKS:
		var scene := load(DIR + file_name) as PackedScene
		if scene == null:
			push_error("Pacote de animação não encontrado: " + file_name)
			continue
		var source := scene.instantiate()
		var players := source.find_children("*", "AnimationPlayer", true, false)
		if not players.is_empty():
			var player := players[0] as AnimationPlayer
			for full_name in player.get_animation_list():
				var short_name := String(full_name).get_slice("/", String(full_name).get_slice_count("/") - 1)
				if short_name != "RESET" and not _clips.has(short_name):
					_clips[short_name] = player.get_animation(full_name)
		source.free()


## Põe em `model` um AnimationPlayer com os clipes pedidos, pelo nome do jogo
## ({"idle": "Idle_A", ...}). Os nomes em `looping` repetem sem parar.
static func attach(model: Node3D, wanted: Dictionary, looping: Array[String] = []) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	player.root_node = NodePath("..")
	var library := AnimationLibrary.new()
	for key: String in wanted:
		var source := clip(String(wanted[key]))
		if source == null:
			push_warning("Animação não encontrada: " + String(wanted[key]))
			continue
		var animation := source
		if looping.has(key):
			animation = source.duplicate() as Animation
			animation.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(key, animation)
	player.add_animation_library("", library)
	model.add_child(player)
	return player
