class_name GameState
extends RefCounted
## O progresso que passa de um dia para o outro: o cofre, a reputação, a
## despensa, as receitas conhecidas, o quadro do cardápio e as melhorias. Tudo é estático
## (GameState.coins, GameState.buy_pack(...)), então qualquer cena lê e muda
## o mesmo estado sem precisar de autoload, e nenhuma cena guarda progresso
## sozinha. O save é lido no primeiro uso da classe.
##
## Fica salvo em user://save_1.json. SAVE_VERSION sobe quando o formato muda,
## e _migrate() leva saves antigos para o formato novo.

const SAVE_PATH := "user://save_1.json"
## Onde o jogo salva. Os testes trocam por outro arquivo para não mexer no
## save de quem joga.
static var save_path := SAVE_PATH
const SAVE_VERSION := 3
## Quantos pratos cabem no quadro do cardápio de um turno.
const BOARD_SLOTS := 3
## O fornecedor vende em pacotes.
const SUPPLIER_PACK := 5

const START_COINS := 40
const START_PANTRY := {
	"pao": 8,
	"carne": 12,
	"legumes": 8,
	"especiarias": 3,
}
const START_RECIPES: Array[String] = ["hamburguer", "prato_executivo", "jantar_especial"]
## As mesas do salão no primeiro dia: (x, z) e lugares. A fileira da frente
## tem mesas de dois lugares e a do fundo, de quatro.
const START_TABLES: Array[Dictionary] = [
	{"x": 4.0, "z": 3.3, "capacity": 2},
	{"x": 8.0, "z": 3.3, "capacity": 2},
	{"x": 12.0, "z": 3.3, "capacity": 2},
	{"x": 4.0, "z": 8.8, "capacity": 4},
	{"x": 8.0, "z": 8.8, "capacity": 4},
	{"x": 12.0, "z": 8.8, "capacity": 4},
]
## Quantas mesas cabem no salão sem ampliação, contando as compradas.
const MAX_TABLES := 10
## O salão sem ampliação é um quadrado de ROOM_DEPTH metros; as ampliações
## o alargam para a direita (veja room_width()).
const ROOM_DEPTH := 16.0

static var day := 1
static var coins := START_COINS
## Soma das estrelas de todos os turnos (libera as melhorias).
static var reputation := 0
## As estrelas (0 a 5) dos últimos dias, do mais antigo ao mais recente; dão a
## avaliação da taverna (veja Reputation.rating).
static var star_history: Array[int] = []
## Quantos dias star_history guarda.
const STAR_HISTORY_DAYS := 5
## id do ingrediente -> unidades na despensa.
static var pantry: Dictionary = {}
## id do mineral (MineralData) -> unidades guardadas: o que vem das paredes
## mineradas da masmorra. Por enquanto só a pedra.
static var minerals: Dictionary = {}
static var known_recipes: Array[String] = []
## As receitas escolhidas para o próximo turno, na ordem do quadro.
static var menu_board: Array[String] = []
## As melhorias únicas compradas (como o fogão), na ordem da compra. As mesas
## compradas entram em table_layout.
static var upgrades: Array[String] = []
## Onde está cada mesa do salão: {"x", "z", "capacity"}. O jogador move as
## mesas e posiciona as compradas antes de abrir o salão.
static var table_layout: Array[Dictionary] = []
## O último dia em que o garçom desceu à masmorra (uma ida por dia).
static var dungeon_day := 0
## Sorteada no jogo novo; com o dia, dá a semente do andar da masmorra.
static var world_seed := 0
## As peças de armadura achadas na masmorra (ids de ArmorData), na ordem em
## que vieram.
static var armor_owned: Array[String] = []
## O que o garçom veste: espaço ("head", "chest", "shield", "feet") -> id.
static var armor_equipped: Dictionary = {}
## O que a última expedição trouxe, para a taverna avisar ao voltar. Não
## vai para o save.
static var expedition_note := ""
## Modo debug (F1), só para testar: dinheiro infinito e melhorias sem pedir
## reputação. Não vai para o save e desliga ao fechar o jogo.
static var debug_mode := false


static func _static_init() -> void:
	if not load_game():
		new_game()


static func new_game() -> void:
	day = 1
	coins = START_COINS
	reputation = 0
	star_history.clear()
	pantry = START_PANTRY.duplicate()
	minerals = {}
	known_recipes = START_RECIPES.duplicate()
	menu_board = START_RECIPES.duplicate()
	menu_board.resize(mini(menu_board.size(), BOARD_SLOTS))
	upgrades.clear()
	table_layout = START_TABLES.duplicate(true)
	dungeon_day = 0
	world_seed = randi()
	armor_owned.clear()
	armor_equipped.clear()
	save_game()


# --- Despensa e cardápio ------------------------------------------------------

static func stock(ingredient_id: String) -> int:
	return int(pantry.get(ingredient_id, 0))


## Quanto do mineral (pedra, minérios) está guardado.
static func mineral_stock(mineral_id: String) -> int:
	return int(minerals.get(mineral_id, 0))


static func knows(recipe_id: String) -> bool:
	return known_recipes.has(recipe_id)


## As receitas do quadro, prontas para o Menu.
static func board_recipes() -> Array[RecipeData]:
	var list: Array[RecipeData] = []
	for recipe_id in menu_board:
		var recipe := Catalog.recipe(recipe_id)
		if recipe != null:
			list.append(recipe)
	return list


static func is_on_board(recipe_id: String) -> bool:
	return menu_board.has(recipe_id)


## Põe ou tira uma receita do quadro. Devolve false se o quadro está cheio
## ou se a receita ainda não é conhecida.
static func toggle_on_board(recipe_id: String) -> bool:
	if menu_board.has(recipe_id):
		menu_board.erase(recipe_id)
	elif not knows(recipe_id) or menu_board.size() >= BOARD_SLOTS:
		return false
	else:
		menu_board.append(recipe_id)
	save_game()
	return true


static func portions_available(recipe: RecipeData) -> int:
	return recipe.portions_in(pantry)


## Gasta da despensa os ingredientes de `portions` porções. Devolve false
## (sem gastar nada) se não há o bastante.
static func consume(recipe: RecipeData, portions: int) -> bool:
	if portions_available(recipe) < portions:
		return false
	for ingredient_id in recipe.ingredients:
		pantry[ingredient_id] = stock(ingredient_id) - recipe.ingredients[ingredient_id] * portions
	return true


static func pack_price(ingredient: IngredientData) -> int:
	return ingredient.supplier_price * SUPPLIER_PACK


## Compra um pacote do fornecedor com as moedas do cofre.
static func buy_pack(ingredient: IngredientData) -> bool:
	if not ingredient.sold_by_supplier() or not can_afford(pack_price(ingredient)):
		return false
	_spend(pack_price(ingredient))
	pantry[ingredient.id] = stock(ingredient.id) + SUPPLIER_PACK
	save_game()
	return true


# --- Moedas -------------------------------------------------------------------

static func can_afford(amount: int) -> bool:
	return debug_mode or coins >= amount


## Tira do cofre; no modo debug o dinheiro é infinito e nada sai.
static func _spend(amount: int) -> void:
	if not debug_mode:
		coins -= amount


static func toggle_debug() -> bool:
	debug_mode = not debug_mode
	return debug_mode


## O cofre como texto para os painéis.
static func coins_text() -> String:
	return "∞ (debug)" if debug_mode else "$%d" % coins


# --- Melhorias ----------------------------------------------------------------

static func owns(upgrade_id: String) -> bool:
	return upgrades.has(upgrade_id)


## Por que a melhoria não pode ser comprada agora, ou "" se pode.
static func why_not_buy(upgrade: UpgradeData) -> String:
	if upgrade.kind != UpgradeData.Kind.TABLE and owns(upgrade.id):
		return "Comprada"
	if upgrade.kind == UpgradeData.Kind.TABLE and table_layout.size() >= max_tables():
		return "Salão cheio"
	if upgrade.requires != "" and not owns(upgrade.requires):
		var before := Catalog.upgrade(upgrade.requires)
		return "Antes: %s" % (before.name if before != null else upgrade.requires)
	if reputation < upgrade.min_reputation and not debug_mode:
		return "Precisa de %d estrelas" % upgrade.min_reputation
	if not can_afford(upgrade.cost):
		return "Faltam $%d" % (upgrade.cost - coins)
	return ""


static func can_buy(upgrade: UpgradeData) -> bool:
	return why_not_buy(upgrade) == ""


## Compra uma melhoria única (as mesas usam buy_table).
static func buy_upgrade(upgrade: UpgradeData) -> bool:
	if upgrade.kind == UpgradeData.Kind.TABLE or not can_buy(upgrade):
		return false
	_spend(upgrade.cost)
	upgrades.append(upgrade.id)
	save_game()
	return true


## Compra uma mesa e a põe no salão em `spot` (x, z).
static func buy_table(upgrade: UpgradeData, spot: Vector2) -> bool:
	if upgrade.kind != UpgradeData.Kind.TABLE or not can_buy(upgrade):
		return false
	_spend(upgrade.cost)
	table_layout.append({"x": spot.x, "z": spot.y, "capacity": upgrade.table_capacity})
	save_game()
	return true


## A largura do salão (x), contando as ampliações compradas. A profundidade
## (z) não muda: a cozinha e o balcão ficam sempre no fundo.
static func room_width() -> float:
	var width := ROOM_DEPTH
	for upgrade in owned(UpgradeData.Kind.EXPANSION):
		width += upgrade.room_extra
	return width


## Quantas mesas cabem no salão, contando as ampliações.
static func max_tables() -> int:
	var count := MAX_TABLES
	for upgrade in owned(UpgradeData.Kind.EXPANSION):
		count += upgrade.extra_tables
	return count


static func move_table(index: int, spot: Vector2) -> void:
	if index < 0 or index >= table_layout.size():
		return
	table_layout[index]["x"] = spot.x
	table_layout[index]["z"] = spot.y
	save_game()


## As melhorias compradas de um tipo, na ordem da compra.
static func owned(kind: UpgradeData.Kind) -> Array[UpgradeData]:
	var list: Array[UpgradeData] = []
	for upgrade_id in upgrades:
		var upgrade := Catalog.upgrade(upgrade_id)
		if upgrade != null and upgrade.kind == kind:
			list.append(upgrade)
	return list


## Quanto do tempo normal a cozinha leva para preparar um prato.
static func prep_multiplier() -> float:
	var multiplier := 1.0
	for upgrade in owned(UpgradeData.Kind.KITCHEN):
		multiplier *= upgrade.prep_multiplier
	return multiplier


## Fecha o dia: o que o turno rendeu vai para o cofre, as estrelas viram
## reputação e entram na avaliação, e o jogo salva.
static func finish_day(earned: int, stars: int) -> void:
	coins += earned
	reputation += stars
	star_history.append(stars)
	while star_history.size() > STAR_HISTORY_DAYS:
		star_history.remove_at(0)
	day += 1
	save_game()


## A avaliação da taverna agora (0 a 5), pelas estrelas dos últimos dias.
static func rating() -> float:
	return Reputation.rating(star_history)


# --- Masmorra -----------------------------------------------------------------

## Uma ida à masmorra por dia, antes de abrir o salão.
static func dungeon_done_today() -> bool:
	return dungeon_day >= day


## A semente do andar de hoje: o mesmo dia do mesmo jogo dá o mesmo andar.
static func dungeon_seed() -> int:
	return hash([world_seed, day])


## A expedição acabou: o que veio na mochila entra na despensa. Quem desmaiou
## (a vida acabou) perde metade de cada ingrediente, arredondando para baixo
## o que fica. Os pergaminhos de receita não se perdem (a receita já foi lida),
## nem as peças de armadura, que ele está vestindo ou carregando nas costas.
## A pedra (e os minérios, no futuro) da mochila vai para `minerals`, com a
## mesma regra da metade. Devolve o que entrou na despensa e nos minerais.
static func bring_home(backpack: Dictionary, fainted: bool, recipes: Array[String] = [], armor: Array[String] = []) -> Dictionary:
	var kept := {}
	for item_id in backpack:
		var amount := int(backpack[item_id])
		if fainted:
			amount /= 2
		if amount <= 0:
			continue
		kept[item_id] = amount
		if Catalog.mineral(item_id) != null:
			minerals[item_id] = mineral_stock(item_id) + amount
		else:
			pantry[item_id] = stock(item_id) + amount
	for recipe_id in recipes:
		if Catalog.recipe(recipe_id) != null and not known_recipes.has(recipe_id):
			known_recipes.append(recipe_id)
	for armor_id in armor:
		if Catalog.armor(armor_id) != null and not armor_owned.has(armor_id):
			armor_owned.append(armor_id)
	dungeon_day = day
	save_game()
	return kept


# --- Armadura -----------------------------------------------------------------

## Corações do explorador sem armadura.
const BASE_HEARTS := 6
## A soma das reduções de dano não passa disto.
const MAX_REDUCTION := 0.6


## No modo debug toda peça conta como achada (para testar o manequim).
static func owns_armor(armor_id: String) -> bool:
	return armor_owned.has(armor_id) or (debug_mode and Catalog.armor(armor_id) != null)


static func is_equipped(armor_id: String) -> bool:
	return armor_equipped.values().has(armor_id)


## Veste a peça no espaço dela, no lugar do que estava lá.
static func equip_armor(armor_id: String) -> bool:
	var piece := Catalog.armor(armor_id)
	if piece == null or not owns_armor(armor_id):
		return false
	armor_equipped[piece.slot_key()] = armor_id
	save_game()
	return true


static func unequip_armor(slot_key: String) -> void:
	armor_equipped.erase(slot_key)
	save_game()


static func equipped_piece(slot_key: String) -> ArmorData:
	return Catalog.armor(String(armor_equipped.get(slot_key, "")))


## As peças vestidas, na ordem dos espaços.
static func equipped_armor() -> Array[ArmorData]:
	var list: Array[ArmorData] = []
	for slot_key in ArmorData.SLOT_KEYS:
		var piece := equipped_piece(slot_key)
		if piece != null:
			list.append(piece)
	return list


## O set de que as quatro peças vestidas fazem parte ("" se não é um set
## inteiro).
static func full_set() -> String:
	var pieces := equipped_armor()
	if pieces.size() < ArmorData.SLOT_KEYS.size():
		return ""
	for piece in pieces:
		if piece.set_id != pieces[0].set_id:
			return ""
	return pieces[0].set_id


## Tudo o que a armadura vestida dá, peças e set somados: hearts (total de
## corações), reduction, block, dash_cooldown, torch (segundos a mais) e
## damage (dano a mais do golpe).
static func armor_stats() -> Dictionary:
	var stats := {"hearts": BASE_HEARTS, "reduction": 0.0, "block": 0.0, "dash_cooldown": 0.0, "torch": 0.0, "damage": 0, "set": ""}
	for piece in equipped_armor():
		stats["hearts"] += piece.hearts
		stats["reduction"] += piece.reduction
		stats["block"] = maxf(stats["block"], piece.block)
		stats["dash_cooldown"] += piece.dash_cooldown
	stats["reduction"] = minf(stats["reduction"], MAX_REDUCTION)
	var set_id := full_set()
	if set_id != "":
		var bonus: Dictionary = Catalog.ARMOR_SETS.get(set_id, {})
		stats["set"] = set_id
		stats["hearts"] += int(bonus.get("hearts", 0))
		stats["torch"] += float(bonus.get("torch", 0.0))
		stats["damage"] += int(bonus.get("damage", 0))
	return stats


## Peças que ainda não foram achadas, para os baús e os esqueletos sortearem.
static func missing_armor() -> Array[ArmorData]:
	var list: Array[ArmorData] = []
	for piece in Catalog.armors():
		if not armor_owned.has(piece.id):
			list.append(piece)
	return list


# --- Save ---------------------------------------------------------------------

static func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"day": day,
		"coins": coins,
		"reputation": reputation,
		"star_history": star_history,
		"pantry": pantry,
		"minerals": minerals,
		"known_recipes": known_recipes,
		"menu_board": menu_board,
		"upgrades": upgrades,
		"table_layout": table_layout,
		"dungeon_day": dungeon_day,
		"world_seed": world_seed,
		"armor_owned": armor_owned,
		"armor_equipped": armor_equipped,
	}


static func from_dict(data: Dictionary) -> void:
	data = _migrate(data)
	day = int(data.get("day", 1))
	dungeon_day = int(data.get("dungeon_day", 0))
	world_seed = int(data.get("world_seed", 0))
	armor_owned.clear()
	for armor_id in data.get("armor_owned", []):
		if Catalog.armor(String(armor_id)) != null and not armor_owned.has(String(armor_id)):
			armor_owned.append(String(armor_id))
	armor_equipped = {}
	var saved_equipped: Dictionary = data.get("armor_equipped", {})
	for slot_key in saved_equipped:
		var piece := Catalog.armor(String(saved_equipped[slot_key]))
		if piece != null and armor_owned.has(piece.id) and piece.slot_key() == String(slot_key):
			armor_equipped[piece.slot_key()] = piece.id
	coins = int(data.get("coins", START_COINS))
	reputation = int(data.get("reputation", 0))
	star_history.clear()
	for stars in data.get("star_history", []):
		star_history.append(clampi(int(stars), 0, Reputation.MAX_STARS))
	pantry = {}
	var saved_pantry: Dictionary = data.get("pantry", {})
	for ingredient_id in saved_pantry:
		pantry[String(ingredient_id)] = int(saved_pantry[ingredient_id])
	minerals = {}
	var saved_minerals: Dictionary = data.get("minerals", {})
	for mineral_id in saved_minerals:
		if Catalog.mineral(String(mineral_id)) != null:
			minerals[String(mineral_id)] = int(saved_minerals[mineral_id])
	known_recipes.clear()
	for recipe_id in data.get("known_recipes", START_RECIPES):
		if Catalog.recipe(String(recipe_id)) != null:
			known_recipes.append(String(recipe_id))
	upgrades.clear()
	for upgrade_id in data.get("upgrades", []):
		var upgrade := Catalog.upgrade(String(upgrade_id))
		if upgrade != null and upgrade.kind != UpgradeData.Kind.TABLE and not upgrades.has(upgrade.id):
			upgrades.append(upgrade.id)
	table_layout.clear()
	for entry in data.get("table_layout", START_TABLES):
		if entry is Dictionary and table_layout.size() < max_tables():
			table_layout.append({
				"x": float(entry.get("x", 0.0)),
				"z": float(entry.get("z", 0.0)),
				"capacity": int(entry.get("capacity", 2)),
			})
	menu_board.clear()
	for recipe_id in data.get("menu_board", []):
		if knows(String(recipe_id)) and menu_board.size() < BOARD_SLOTS:
			menu_board.append(String(recipe_id))


## Grava num arquivo temporário e só então troca pelo save de verdade, para
## que um jogo fechado no meio da gravação não estrague o save.
static func save_game() -> bool:
	var temp_path := save_path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_error("Não deu para salvar o jogo: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	file.close()
	var error := DirAccess.rename_absolute(temp_path, save_path)
	if error != OK:
		push_error("Não deu para salvar o jogo: %s" % error_string(error))
		return false
	return true


static func load_game() -> bool:
	if not FileAccess.file_exists(save_path):
		return false
	var text := FileAccess.get_file_as_string(save_path)
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		push_warning("Save ilegível em %s; começando um jogo novo." % save_path)
		return false
	from_dict(data)
	return true


## Leva um save de uma versão antiga para a atual.
static func _migrate(data: Dictionary) -> Dictionary:
	var version := int(data.get("version", 1))
	if version > SAVE_VERSION:
		push_warning("Save de uma versão mais nova do jogo (%d)." % version)
	if version < 2:
		# Na versão 1 as mesas compradas eram melhorias com lugar fixo.
		var layout: Array = START_TABLES.duplicate(true)
		var fixed_spots := {"mesa_parede_direita": Vector2(14.6, 3.3), "mesa_canto_direito": Vector2(14.6, 9.8)}
		for upgrade_id in data.get("upgrades", []):
			if fixed_spots.has(upgrade_id):
				layout.append({"x": fixed_spots[upgrade_id].x, "z": fixed_spots[upgrade_id].y, "capacity": 2})
		data["table_layout"] = layout
	if version < 3:
		# Até a versão 2 cada dia dava de 0 a 3 estrelas; agora dá de 0 a 5.
		data["reputation"] = roundi(float(data.get("reputation", 0)) * 5.0 / 3.0)
	return data
