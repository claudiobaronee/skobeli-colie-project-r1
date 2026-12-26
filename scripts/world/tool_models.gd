class_name ToolModels
extends RefCounted
## O que se soma em código às ferramentas feitas no Blender (Crafted): a magia
## acesa na ponta do cajado. Todas ficam de pé, com o cabo na origem (onde a mão
## segura), em metros.

const LEATHER := Color("5e3823")


## O cajado de uma magia (Magic.SPELLS), com o que brilha na ponta.
static func staff(tool: ToolData) -> Node3D:
	var root := Crafted.tool(tool.id)
	var spell := tool.spell
	var gem := Node3D.new()
	gem.name = "Gem"
	gem.position = STAFF_TIP
	root.add_child(gem)
	match spell:
		"fogo":
			gem.add_child(SpellFx.orb(0.05, Color(1.0, 0.7, 0.16), Color(1.0, 0.3, 0.03), 1.1, 0.3))
			SpellFx.flames(gem, Vector3.ZERO, 0.02, 0.09, 12).local_coords = true
		"gelo":
			SpellFx.particles(gem, {"amount": 10, "life": 1.0, "size": 0.05, "look": SpellFx.Look.SPARK, "radius": 0.06, "speed": [0.02, 0.12], "colors": SpellFx.ICE, "gravity": Vector3(0.0, -0.1, 0.0)})
		"trovao":
			gem.add_child(SpellFx.orb(0.042, Color(0.95, 0.9, 0.6), Color(0.15, 0.22, 1.0), 1.0, 0.25))
			SpellFx.particles(gem, {"amount": 8, "life": 0.22, "size": 0.1, "look": SpellFx.Look.SPARK, "radius": 0.06, "speed": [0.0, 0.1], "colors": [Color(1.3, 1.25, 0.9), Color(0.5, 0.6, 1.6, 0.0)]})
		_:
			SpellFx.particles(gem, {"amount": 9, "life": 1.3, "size": 0.05, "look": SpellFx.Look.SPARK, "radius": 0.08, "speed": [0.02, 0.1], "colors": SpellFx.MOON})
	SpellFx.light(gem, Magic.color_of(spell), 0.5, 1.6, 0.0)
	return root


## Onde a magia brilha e de onde ela sai.
const STAFF_TIP := Vector3(0.0, 0.7, 0.0)
