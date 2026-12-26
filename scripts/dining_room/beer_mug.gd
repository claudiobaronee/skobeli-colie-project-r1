class_name BeerMug
extends RefCounted
## A caneca de cerveja: o corpo de madeira com aros de ferro e, em outra peça, a
## espuma, que some quando o grupo bebe. Os modelos vêm do Blender (Crafted).

const HEIGHT := 0.2
const RADIUS := 0.075


## Cria uma caneca com a base em position (local ao pai).
static func create(parent: Node3D, position: Vector3) -> Node3D:
	var mug := Crafted.dish("caneca")
	mug.name = "BeerMug"
	mug.position = position
	parent.add_child(mug)
	var foam := Crafted.dish("espuma")
	foam.name = "Foam"
	foam.position.y = HEIGHT - 0.02
	mug.add_child(foam)
	return mug


## O grupo bebeu: some a espuma e aparece o fundo da caneca.
static func empty(mug: Node3D) -> void:
	if mug == null or not is_instance_valid(mug):
		return
	var foam := mug.get_node_or_null("Foam")
	if foam != null:
		foam.free()
