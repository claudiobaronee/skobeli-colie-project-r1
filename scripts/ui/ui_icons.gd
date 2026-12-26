class_name UiIcons
extends RefCounted
## Os ícones da interface, desenhados para este projeto (assets/ui_icons).

const RICE := preload("res://assets/ui_icons/rice.svg")
const FEIJOADA := preload("res://assets/ui_icons/feijoada.svg")
const PLATE := preload("res://assets/ui_icons/plate.svg")
const SPECIAL := preload("res://assets/ui_icons/special.svg")
const CHECK := preload("res://assets/ui_icons/check.svg")
const LOST := preload("res://assets/ui_icons/lost.svg")
const CLOCK := preload("res://assets/ui_icons/clock.svg")
const COIN := preload("res://assets/ui_icons/coin.svg")
const TIP := preload("res://assets/ui_icons/tip.svg")
const PERSON := preload("res://assets/ui_icons/person.svg")
const NOTEPAD := preload("res://assets/ui_icons/notepad.svg")
const DIRTY := preload("res://assets/ui_icons/dirty.svg")
const HAND := preload("res://assets/ui_icons/hand.svg")
const SINK := preload("res://assets/ui_icons/sink.svg")
const STAR := preload("res://assets/ui_icons/star.svg")
const RUN := preload("res://assets/ui_icons/run.svg")
const DASH := preload("res://assets/ui_icons/dash.svg")
const BEER := preload("res://assets/ui_icons/beer.svg")
const TEA := preload("res://assets/ui_icons/tea.svg")
const KETTLE := preload("res://assets/ui_icons/kettle.svg")
const KEG := preload("res://assets/ui_icons/keg.svg")
const MOP := preload("res://assets/ui_icons/mop.svg")
const HAMMER := preload("res://assets/ui_icons/hammer.svg")
## A nota de quem sai da mesa.
const FACE_HAPPY := preload("res://assets/ui_icons/face_happy.svg")
const FACE_NEUTRAL := preload("res://assets/ui_icons/face_neutral.svg")
const FACE_ANGRY := preload("res://assets/ui_icons/face_angry.svg")
## A masmorra.
const SWORD := preload("res://assets/ui_icons/sword.svg")
const MUSHROOM := preload("res://assets/ui_icons/mushroom.svg")
const FISH := preload("res://assets/ui_icons/fish.svg")
const MOSS := preload("res://assets/ui_icons/moss.svg")
const GAME_MEAT := preload("res://assets/ui_icons/game_meat.svg")
const EGG := preload("res://assets/ui_icons/egg.svg")
const HERB := preload("res://assets/ui_icons/herb.svg")
const TRUFFLE := preload("res://assets/ui_icons/truffle.svg")
const BACKPACK := preload("res://assets/ui_icons/backpack.svg")
const TORCH := preload("res://assets/ui_icons/torch.svg")
const STAIRS := preload("res://assets/ui_icons/stairs.svg")
const SCROLL := preload("res://assets/ui_icons/scroll.svg")
const MEAT := preload("res://assets/ui_icons/meat.svg")
const VEGGIE := preload("res://assets/ui_icons/veggie.svg")
const SPICE := preload("res://assets/ui_icons/spice.svg")
const STONE := preload("res://assets/ui_icons/stone.svg")
## A floresta, o rio e as ruínas.
const WOOD := preload("res://assets/ui_icons/wood.svg")
const AXE := preload("res://assets/ui_icons/axe_old.svg")
const BOW := preload("res://assets/ui_icons/bow.svg")
const ROD := preload("res://assets/ui_icons/rod.svg")
const BERRY := preload("res://assets/ui_icons/berry.svg")
const HONEY := preload("res://assets/ui_icons/honey.svg")
const WILD_HERB := preload("res://assets/ui_icons/wild_herb.svg")
const RABBIT := preload("res://assets/ui_icons/rabbit.svg")
const FISH_LAMBARI := preload("res://assets/ui_icons/fish_lambari.svg")
const FISH_TROUT := preload("res://assets/ui_icons/fish_trout.svg")
const FISH_CATFISH := preload("res://assets/ui_icons/fish_catfish.svg")
const FISH_PEACOCK := preload("res://assets/ui_icons/fish_peacock.svg")
const FISH_GOLD := preload("res://assets/ui_icons/fish_gold.svg")
const RUNES: Array[Texture2D] = [
	preload("res://assets/ui_icons/rune_sun.svg"), preload("res://assets/ui_icons/rune_moon.svg"),
	preload("res://assets/ui_icons/rune_star.svg"), preload("res://assets/ui_icons/rune_wave.svg"),
]
## A armadura e o manequim da taverna.
const HELMET := preload("res://assets/ui_icons/helmet.svg")
const CHESTPLATE := preload("res://assets/ui_icons/chestplate.svg")
const SHIELD := preload("res://assets/ui_icons/shield.svg")
const BOOTS := preload("res://assets/ui_icons/boots.svg")
const MANNEQUIN := preload("res://assets/ui_icons/mannequin.svg")

## Cores da interface (as da taverna, veja UiTheme): tinta, pergaminho, madeira e latão.
const INK := Color("3b2516")
const CREAM := Color("f6e6c4")
const PANEL := Color(0.2, 0.12, 0.07, 0.94)
const ACCENT := Color("f4c95d")
const PROGRESS := Color("e3a83b")


## O ícone de um espaço de armadura (ArmorData.Slot).
static func armor_slot(slot: int) -> Texture2D:
	return [HELMET, CHESTPLATE, SHIELD, BOOTS][clampi(slot, 0, 3)]


## O ícone de um ingrediente da despensa ou de um mineral (o que a mochila
## da masmorra mostra).
static func ingredient(ingredient_id: String) -> Texture2D:
	match ingredient_id:
		"cogumelo_das_cavernas":
			return MUSHROOM
		"carne":
			return MEAT
		"legumes":
			return VEGGIE
		"especiarias":
			return SPICE
		"arroz":
			return RICE
		"feijoada":
			return FEIJOADA
		"peixe_cego":
			return FISH
		"musgo_luminoso":
			return MOSS
		"carne_de_caca":
			return GAME_MEAT
		"ovo_de_aranha":
			return EGG
		"ervas_raras":
			return HERB
		"trufa_negra":
			return TRUFFLE
		"amora":
			return BERRY
		"mel":
			return HONEY
		"ervas_do_mato":
			return WILD_HERB
		"coelho":
			return RABBIT
		"lambari":
			return FISH_LAMBARI
		"truta":
			return FISH_TROUT
		"bagre":
			return FISH_CATFISH
		"tucunare":
			return FISH_PEACOCK
		"dourado":
			return FISH_GOLD
	var mineral := Catalog.mineral(ingredient_id)
	if mineral != null and mineral.icon != null:
		return mineral.icon
	return BACKPACK
