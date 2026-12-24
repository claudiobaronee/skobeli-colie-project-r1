class_name Drink
extends RefCounted
## As bebidas do salão, que o grupo pede junto com o prato e o garçom leva à
## parte: a cerveja do barril e o chá de ervas da chaleira. Dividem as vagas
## do balcão, e no resto funcionam igual.

const NONE := ""
const BEER := "beer"
const TEA := "tea"
## A receita do chá: conhecê-la põe a chaleira no salão. Os ingredientes de
## uma porção fazem a rodada do grupo inteiro.
const TEA_RECIPE := "cha_de_ervas"
## Preço da cerveja por pessoa (o do chá é o da receita).
const BEER_PRICE := 3
## De cada rodada pedida, quantas são de chá, conforme o perfil do grupo.
const TEA_SHARE := {
	GuestGroup.PROFILE_RELAXED: 0.7,
	GuestGroup.PROFILE_HURRIED: 0.3,
}


static func price(kind: String) -> int:
	return tea().price if kind == TEA else BEER_PRICE


static func icon(kind: String) -> Texture2D:
	return UiIcons.TEA if kind == TEA else UiIcons.BEER


static func tea() -> RecipeData:
	return Catalog.recipe(TEA_RECIPE)


## Que bebida o grupo pede; roll vai de 0 a 1.
static func choose_for(profile: String, tea_available: bool, roll: float) -> String:
	return TEA if tea_available and roll < float(TEA_SHARE.get(profile, 0.5)) else BEER


## O copo cheio, com a base em position; o meta "drink" diz o que tem nele.
static func create(kind: String, parent: Node3D, position: Vector3) -> Node3D:
	var cup := TeaCup.create(parent, position) if kind == TEA else BeerMug.create(parent, position)
	cup.set_meta("drink", kind)
	return cup


static func kind_of(cup: Node3D) -> String:
	return String(cup.get_meta("drink", BEER))


## O grupo bebeu.
static func empty(cup: Node3D) -> void:
	if cup == null or not is_instance_valid(cup):
		return
	if kind_of(cup) == TEA:
		TeaCup.empty(cup)
	else:
		BeerMug.empty(cup)
