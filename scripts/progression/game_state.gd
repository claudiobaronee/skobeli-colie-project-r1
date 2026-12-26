class_name GameState
extends RefCounted
## O progresso que passa de um dia para o outro: o cofre, a reputação, a
## despensa, as receitas conhecidas, o quadro do cardápio e as melhorias. Tudo é estático
## (GameState.coins, GameState.buy_pack(...)), então qualquer cena lê e muda
## o mesmo estado sem precisar de autoload, e nenhuma cena guarda progresso
## sozinha. O save é lido no primeiro uso da classe. Rodando pelo editor (F5 ou
## F6) é sempre um jogo novo, num arquivo à parte (EDITOR_SAVE_PATH).
##
## Fica salvo em user://save_1.json. SAVE_VERSION sobe quando o formato muda,
## e _migrate() leva saves antigos para o formato novo.

const SAVE_PATH := "user://save_1.json"
## O save de quem testa pelo editor: recomeça do zero a cada execução e não
## toca no save do jogo.
const EDITOR_SAVE_PATH := "user://save_editor.json"
## Onde o jogo salva. Os testes trocam por outro arquivo para não mexer no
## save de quem joga.
static var save_path := SAVE_PATH
const SAVE_VERSION := 5
## Quantos pratos cabem no quadro do cardápio de um turno.
const BOARD_SLOTS := 3
## O fornecedor vende em pacotes.
const SUPPLIER_PACK := 5

const START_COINS := 40
const START_PANTRY := {
	"arroz": 12,
	"feijoada": 12,
	"carne": 12,
	"legumes": 8,
	"especiarias": 3,
}
const START_RECIPES: Array[String] = ["prato_executivo"]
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

## O aluguel da taverna, enquanto ela é do Barão: começa no dia RENT_FIRST_DAY,
## e sobe RENT_STEP a cada RENT_STEP_DAYS dias, até RENT_MAX.
const RENT_FIRST_DAY := 3
const RENT_BASE := 60
const RENT_STEP := 10
const RENT_STEP_DAYS := 3
const RENT_MAX := 180
## Os juros por dia sobre a dívida que sobrou da véspera.
const DEBT_INTEREST := 0.1
## O que a cobrança nunca leva do cofre, para dar para comprar ingredientes.
const RENT_SPARES := 35
## Quanto cada compra encarece as propriedades que faltam.
const PRICE_GROWTH := 1.1
const TAVERN := "taverna"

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
## Quantas vezes o garçom já desceu à masmorra: cada descida tem o seu andar.
static var dungeon_trips := 0
## Sorteada no jogo novo; com o dia, dá a semente do andar da masmorra.
static var world_seed := 0
## O que o dia de hoje traz: o prato em alta, o evento e o rush.
static var day_plan := DayPlan.new()
## As peças de armadura achadas na masmorra (ids de ArmorData), na ordem em
## que vieram.
static var armor_owned: Array[String] = []
## O que o garçom veste: espaço ("head", "chest", "shield", "feet") -> id.
static var armor_equipped: Dictionary = {}
## As ferramentas fabricadas (ToolData): id -> unidades (as tochas se
## empilham; espada e picareta ficam em 1). A espada velha sempre está aqui.
static var tools: Dictionary = {}
## A barra de 1 a 9, a mesma em todo lugar: o id da ferramenta em cada espaço, ""
## vazio. O que ele tem e não está aqui está na mochila (bag_tools).
static var hotbar: Array[String] = []
## O espaço da barra que está na mão (-1: mãos livres). Vai da taverna para a
## masmorra e volta; não vai para o save.
static var hand_slot := -1
## A flecha que o arco usa (id), se ainda houver; senão, qualquer outra.
static var arrow_id := ""
const HOTBAR_SIZE := 9
## O que já foi tirado da floresta e do rio (WildsMap): a chave
## da árvore, planta, bicho ou peixe -> o dia. Cada coisa volta depois de uns
## dias (wild_ready).
static var wilds_taken: Dictionary = {}
## O que a última expedição trouxe, para a taverna avisar ao voltar. Não
## vai para o save.
static var expedition_note := ""
## Modo debug (F1), só para testar: dinheiro, ingredientes, minerais e
## ferramentas sem limite, todas as receitas e armaduras, e melhorias sem pedir
## reputação nem ordem. Não vai para o save e desliga ao fechar o jogo; ao
## desligar, volta o que o jogador tinha.
static var debug_mode := false
## No modo debug, se os mobs da masmorra tiram vida (F2). Volta a false sempre
## que o F1 liga ou desliga.
static var debug_damage := false
## As propriedades compradas (ids de PropertyData), na ordem da compra.
static var properties: Array[String] = []
## O que se deve ao Barão.
static var debt := 0
## O primeiro dia em que se cobra aluguel.
static var rent_from_day := RENT_FIRST_DAY
## O que o jogador construiu: id do lugar (BuildSite) -> lista de peças, cada uma
## {"piece", "x", "z", "turn"} no espaço do lote (BuildRules).
static var buildings: Dictionary = {}
## As cartas da história já lidas (ids de Story).
static var letters_read: Array[String] = []
## Quanto o modo debug mostra de cada ingrediente, mineral e tocha.
const DEBUG_STOCK := 99
## A barra no modo debug; o resto está na mochila.
const DEBUG_HOTBAR: Array[String] = ["espada_velha", "espada_de_prata", "picareta_de_prata", "arco_de_prata",
	"cajado_de_fogo", "cajado_de_gelo", "cajado_do_trovao", "cajado_da_lua", "tocha_de_carvao"]
## A barra de antes do modo debug, para devolver ao desligar.
static var _hotbar_before_debug: Array[String] = []


static func _static_init() -> void:
	if OS.has_feature("editor"):
		save_path = EDITOR_SAVE_PATH
		new_game()
	elif not load_game():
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
	properties.clear()
	debt = 0
	rent_from_day = RENT_FIRST_DAY
	letters_read.clear()
	buildings = {}
	dungeon_trips = 0
	hand_slot = -1
	arrow_id = ""
	wilds_taken = {}
	world_seed = randi()
	armor_owned.clear()
	armor_equipped.clear()
	tools = {}
	hotbar.clear()
	_ensure_tools()
	_put_on_hotbar(Catalog.STARTER_TOOL)
	day_plan = DayPlan.make(day, world_seed, known_recipes)
	save_game()


# --- Despensa e cardápio ------------------------------------------------------

static func stock(ingredient_id: String) -> int:
	return DEBUG_STOCK if debug_mode else int(pantry.get(ingredient_id, 0))


## A despensa que vale agora: a de verdade ou, no modo debug, a cheia.
static func usable_pantry() -> Dictionary:
	if not debug_mode:
		return pantry
	var full := {}
	for ingredient in Catalog.ingredients():
		full[ingredient.id] = DEBUG_STOCK
	return full


## Quanto do mineral (pedra, minérios) está guardado.
static func mineral_stock(mineral_id: String) -> int:
	return DEBUG_STOCK if debug_mode else int(minerals.get(mineral_id, 0))


## No modo debug toda receita conta como conhecida.
static func knows(recipe_id: String) -> bool:
	return known_recipes.has(recipe_id) or (debug_mode and Catalog.recipe(recipe_id) != null)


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
## ou se a receita ainda não é conhecida (as bebidas não vão para o quadro).
static func toggle_on_board(recipe_id: String) -> bool:
	var recipe := Catalog.recipe(recipe_id)
	if recipe != null and recipe.drink:
		return false
	if menu_board.has(recipe_id):
		menu_board.erase(recipe_id)
	elif not knows(recipe_id) or menu_board.size() >= BOARD_SLOTS:
		return false
	else:
		menu_board.append(recipe_id)
	save_game()
	return true


static func portions_available(recipe: RecipeData) -> int:
	return DEBUG_STOCK if debug_mode else recipe.portions_in(pantry)


## Gasta da despensa os ingredientes de `portions` porções. Devolve false
## (sem gastar nada) se não há o bastante. No modo debug nada sai.
static func consume(recipe: RecipeData, portions: int) -> bool:
	if debug_mode:
		return true
	if portions_available(recipe) < portions:
		return false
	for ingredient_id in recipe.ingredients:
		pantry[ingredient_id] = stock(ingredient_id) - recipe.ingredients[ingredient_id] * portions
	return true


static func pack_price(ingredient: IngredientData) -> int:
	var full := ingredient.supplier_price * SUPPLIER_PACK
	var discount := 0.0
	for item in owned_properties():
		discount = maxf(discount, item.supplier_discount)
	return ceili(float(full) * (1.0 - discount))


## Compra um pacote do fornecedor com as moedas do cofre. No modo debug a
## despensa já é sem limite, e a de verdade não muda.
static func buy_pack(ingredient: IngredientData) -> bool:
	if not ingredient.sold_by_supplier() or not can_afford(pack_price(ingredient)):
		return false
	if debug_mode:
		return true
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


## Liga ou desliga o modo debug. Ligado, a barra recebe todas as ferramentas;
## ao desligar, a barra volta, e o que só o debug liberava sai do quadro do
## cardápio e do corpo.
static func toggle_debug() -> bool:
	debug_mode = not debug_mode
	debug_damage = false
	if debug_mode:
		_hotbar_before_debug = hotbar.duplicate()
		hotbar.assign(DEBUG_HOTBAR)
		return true
	hotbar = _hotbar_before_debug.duplicate()
	for recipe_id in menu_board.duplicate():
		if not knows(recipe_id):
			menu_board.erase(recipe_id)
	for slot_key in armor_equipped.keys():
		if not owns_armor(String(armor_equipped[slot_key])):
			armor_equipped.erase(slot_key)
	save_game()
	return false


## Liga ou desliga o dano dos mobs no modo debug. Devolve se eles tiram vida.
static func toggle_debug_damage() -> bool:
	debug_damage = not debug_damage
	return debug_damage


## O explorador está imune: modo debug com o dano desligado.
static func is_invincible() -> bool:
	return debug_mode and not debug_damage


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
	if upgrade.requires != "" and not owns(upgrade.requires) and not debug_mode:
		var before := Catalog.upgrade(upgrade.requires)
		return "Antes: %s" % (before.name if before != null else upgrade.requires)
	if reputation < upgrade.min_reputation and not debug_mode:
		return "Precisa de %d estrelas" % upgrade.min_reputation
	if debt > 0 and not debug_mode:
		return "Pague a dívida antes"
	if not can_afford(upgrade.cost):
		return "Faltam $%d" % (upgrade.cost - coins)
	return _missing_materials(upgrade.materials, {}).trim_suffix(".")


static func can_buy(upgrade: UpgradeData) -> bool:
	return why_not_buy(upgrade) == ""


## Compra uma melhoria única (as mesas usam buy_table).
static func buy_upgrade(upgrade: UpgradeData) -> bool:
	if upgrade.kind == UpgradeData.Kind.TABLE or not can_buy(upgrade):
		return false
	_spend(upgrade.cost)
	if not debug_mode:
		_spend_materials(upgrade.materials, {})
	var old_width := room_width()
	upgrades.append(upgrade.id)
	for entry: Dictionary in building(TAVERN):
		# O que estava pendurado na parede da direita vai junto com ela.
		if is_equal_approx(float(entry["x"]), old_width):
			entry["x"] = room_width()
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
## reputação e entram na avaliação, as propriedades rendem, o Barão cobra e o
## jogo salva. Devolve as contas do dia (veja _settle_day).
static func finish_day(earned: int, stars: int) -> Dictionary:
	coins += earned
	var report := _settle_day()
	reputation += stars
	star_history.append(stars)
	while star_history.size() > STAR_HISTORY_DAYS:
		star_history.remove_at(0)
	day += 1
	day_plan = DayPlan.make(day, world_seed, known_recipes, day_plan)
	save_game()
	return report


## A avaliação da taverna agora (0 a 5), pelas estrelas dos últimos dias.
static func rating() -> float:
	return Reputation.rating(star_history)


# --- Propriedades, aluguel e dívida ---------------------------------------------

static func owns_property(id: String) -> bool:
	return properties.has(id)


static func owned_properties() -> Array[PropertyData]:
	var list: Array[PropertyData] = []
	for id in properties:
		var item := Catalog.property(id)
		if item != null:
			list.append(item)
	return list


## A cidade inteira já é do jogador.
static func owns_city() -> bool:
	return owned_properties().size() == Catalog.properties().size()


## O preço de hoje: cada propriedade já comprada encarece as que faltam.
static func property_price(item: PropertyData) -> int:
	return roundi(float(item.price) * pow(PRICE_GROWTH, properties.size()) / 10.0) * 10


## Por que o dono não vende agora, ou "" se vende.
static func why_not_buy_property(item: PropertyData) -> String:
	if owns_property(item.id):
		return "É sua"
	# A ordem da história vale também no modo debug.
	if item.last and properties.size() < Catalog.properties().size() - 1:
		return "Só depois de todas as outras"
	if item.needs_tavern and not owns_property(TAVERN):
		return "Compre a taverna antes"
	if not debug_mode:
		if debt > 0:
			return "Pague a dívida antes"
		if reputation < item.min_reputation:
			return "Precisa de %d estrelas" % item.min_reputation
	if not can_afford(property_price(item)):
		return "Faltam $%d" % (property_price(item) - coins)
	return ""


static func buy_property(item: PropertyData) -> bool:
	if why_not_buy_property(item) != "":
		return false
	_spend(property_price(item))
	properties.append(item.id)
	save_game()
	return true


## O aluguel cobrado no fim do dia `on_day`; 0 antes da carência acabar ou com a
## taverna comprada.
static func rent_on(on_day: int) -> int:
	if owns_property(TAVERN) or on_day < rent_from_day:
		return 0
	return mini(RENT_BASE + RENT_STEP * ((on_day - rent_from_day) / RENT_STEP_DAYS), RENT_MAX)


## Paga da dívida o que o cofre der. Devolve quanto pagou.
static func pay_debt() -> int:
	var paid := mini(coins, debt)
	coins -= paid
	debt -= paid
	save_game()
	return paid


## Os grupos a mais que as propriedades mandam para a taverna.
static func extra_groups() -> int:
	var count := 0
	for item in owned_properties():
		count += item.extra_groups
	return count


## Fecha as contas do dia: as propriedades rendem, a dívida da véspera cresce, o
## aluguel entra na conta e o cofre paga o que der, menos RENT_SPARES. Devolve
## "income", "goods", "interest", "rent", "paid" e "debt" (o que ficou devendo).
## No modo debug ninguém cobra.
static func _settle_day() -> Dictionary:
	var report := {"income": 0, "goods": {}, "interest": 0, "rent": 0, "paid": 0, "debt": debt}
	for item in owned_properties():
		report["income"] += item.daily_coins
		for good_id: String in item.daily_goods:
			var amount := int(item.daily_goods[good_id])
			report["goods"][good_id] = int(report["goods"].get(good_id, 0)) + amount
			var shelf := minerals if Catalog.mineral(good_id) != null else pantry
			shelf[good_id] = int(shelf.get(good_id, 0)) + amount
	coins += int(report["income"])
	if debug_mode:
		return report
	report["interest"] = ceili(float(debt) * DEBT_INTEREST)
	report["rent"] = rent_on(day)
	debt += int(report["interest"]) + int(report["rent"])
	report["paid"] = mini(debt, maxi(coins - RENT_SPARES, 0))
	coins -= int(report["paid"])
	debt -= int(report["paid"])
	report["debt"] = debt
	return report


# --- Construção -----------------------------------------------------------------

## Quanto do preço volta ao desmontar (o material volta todo).
const DISMANTLE_REFUND := 0.5
## A mesma peça só conta para o conforto até este número de vezes.
const COMFORT_REPEATS := 3
## O máximo de gorjeta que o conforto dá.
const COMFORT_MAX := 0.2


## As peças postas num lugar (a própria lista, para mudar no lugar).
static func building(site: String) -> Array:
	if not buildings.has(site):
		buildings[site] = []
	return buildings[site]


## Por que não dá para fazer a peça agora, ou "" se dá.
static func why_not_build(piece: PieceData) -> String:
	if debt > 0 and not debug_mode:
		return "Pague a dívida antes"
	if not can_afford(piece.cost):
		return "Faltam $%d" % (piece.cost - coins)
	return _missing_materials(piece.materials, {}).trim_suffix(".")


## Compra a peça e a põe em `entry`. O encaixe quem confere é o BuildMode.
static func build_piece(site: String, entry: Dictionary) -> bool:
	var piece := Catalog.piece(String(entry["piece"]))
	if piece == null or why_not_build(piece) != "":
		return false
	_spend(piece.cost)
	if not debug_mode:
		_spend_materials(piece.materials, {})
	building(site).append(entry)
	save_game()
	return true


## As moedas que voltam ao desmontar.
static func refund(piece: PieceData) -> int:
	return floori(float(piece.cost) * DISMANTLE_REFUND)


static func dismantle(site: String, index: int) -> void:
	var entry: Dictionary = building(site)[index]
	building(site).remove_at(index)
	if not debug_mode:
		var piece := Catalog.piece(String(entry["piece"]))
		coins += refund(piece)
		for mineral_id: String in piece.materials:
			minerals[mineral_id] = int(minerals.get(mineral_id, 0)) + int(piece.materials[mineral_id])
	save_game()


## Quanto a gorjeta sobe com os enfeites de um lugar (0,1 = 10%).
static func comfort(site: String) -> float:
	var counted := {}
	var points := 0
	for entry: Dictionary in building(site):
		var piece := Catalog.piece(String(entry["piece"]))
		counted[piece.id] = int(counted.get(piece.id, 0)) + 1
		if int(counted[piece.id]) <= COMFORT_REPEATS:
			points += piece.comfort
	return minf(float(points) * 0.01, COMFORT_MAX)


# --- Masmorra -----------------------------------------------------------------

## A semente do andar da próxima descida: desce-se quantas vezes quiser antes de
## abrir o salão, e cada vez é um andar novo.
static func dungeon_seed() -> int:
	return hash([world_seed, day, dungeon_trips])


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
			minerals[item_id] = int(minerals.get(item_id, 0)) + amount
		else:
			pantry[item_id] = int(pantry.get(item_id, 0)) + amount
	for recipe_id in recipes:
		if Catalog.recipe(recipe_id) != null and not known_recipes.has(recipe_id):
			known_recipes.append(recipe_id)
	for armor_id in armor:
		if Catalog.armor(armor_id) != null and not armor_owned.has(armor_id):
			armor_owned.append(armor_id)
	dungeon_trips += 1
	save_game()
	return kept


# --- Floresta e rio -----------------------------------------------------

## Se dá para tirar a coisa `key` hoje: nunca foi tirada, ou já se passaram
## `rest_days` dias.
static func wild_ready(key: String, rest_days: int) -> bool:
	return not wilds_taken.has(key) or day - int(wilds_taken[key]) >= rest_days


## Tira a coisa `key` e guarda o que ela deu: a madeira junto com os minerais, o
## resto na despensa. Devolve as receitas aprendidas agora, por achar pela
## primeira vez o ingrediente que as ensina.
static func take_wild(key: String, items: Dictionary) -> Array[RecipeData]:
	wilds_taken[key] = day
	var learned: Array[RecipeData] = []
	for item_id in items:
		if Catalog.mineral(item_id) != null:
			minerals[item_id] = int(minerals.get(item_id, 0)) + int(items[item_id])
			continue
		pantry[item_id] = int(pantry.get(item_id, 0)) + int(items[item_id])
		for recipe in Catalog.recipes():
			if recipe.learned_from == String(item_id) and not known_recipes.has(recipe.id):
				known_recipes.append(recipe.id)
				learned.append(recipe)
	save_game()
	return learned



## A melhor ferramenta de um tipo que ele tem (a que mais corta, ou a única), ou
## null.
static func best_tool(kind: ToolData.Kind) -> ToolData:
	var best: ToolData = null
	for item in Catalog.tools():
		if item.kind == kind and tool_count(item.id) > 0 and (best == null or item.chop_power > best.chop_power):
			best = item
	return best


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
## corações), reduction, block, dash_cooldown, torch (segundos a mais),
## damage (dano a mais do golpe) e mining (força a mais para cavar).
static func armor_stats() -> Dictionary:
	var stats := {"hearts": BASE_HEARTS, "reduction": 0.0, "block": 0.0, "dash_cooldown": 0.0, "torch": 0.0, "damage": 0, "mining": 0, "set": ""}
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
		stats["mining"] += int(bonus.get("mining", 0))
	return stats


## Peças que ainda não foram achadas, para os baús e os esqueletos sortearem.
## As dos sets "boss" só saem com `from_boss`: o rei as deixa cair. As dos sets
## "crafted" só se fabricam.
static func missing_armor(from_boss := false) -> Array[ArmorData]:
	var list: Array[ArmorData] = []
	for piece in Catalog.armors():
		var piece_set: Dictionary = Catalog.ARMOR_SETS[piece.set_id]
		if bool(piece_set.get("crafted", false)):
			continue
		if not armor_owned.has(piece.id) and bool(piece_set.get("boss", false)) == from_boss:
			list.append(piece)
	return list


# --- Ferramentas e craft ------------------------------------------------------

## Ele sempre tem a espada velha, e a barra tem os 9 espaços.
static func _ensure_tools() -> void:
	tools[Catalog.STARTER_TOOL] = maxi(int(tools.get(Catalog.STARTER_TOOL, 0)), 1)
	hotbar.resize(HOTBAR_SIZE)
	for i in range(HOTBAR_SIZE):
		if hotbar[i] != "" and tool_count(hotbar[i]) <= 0:
			hotbar[i] = ""


## No modo debug ele tem todas, e as tochas não acabam.
static func tool_count(tool_id: String) -> int:
	if debug_mode:
		var item := Catalog.tool(tool_id)
		if item != null:
			return DEBUG_STOCK if item.stacks() else 1
	return int(tools.get(tool_id, 0))


static func hotbar_tool(slot: int) -> ToolData:
	if slot < 0 or slot >= hotbar.size() or hotbar[slot] == "":
		return null
	return Catalog.tool(hotbar[slot])


## O que ele tem e não está na barra (as flechas ficam em arrows()).
static func bag_tools() -> Array[ToolData]:
	var list: Array[ToolData] = []
	for item in Catalog.tools():
		if item.on_bar() and tool_count(item.id) > 0 and not hotbar.has(item.id):
			list.append(item)
	return list


## Põe a ferramenta no espaço `slot` da barra. Se ela já estava em outro, os
## dois trocam; o que estava ali volta para a mochila.
static func place_on_bar(tool_id: String, slot: int) -> bool:
	var item := Catalog.tool(tool_id)
	if item == null or not item.on_bar() or tool_count(tool_id) <= 0 or slot < 0 or slot >= HOTBAR_SIZE:
		return false
	var from := hotbar.find(tool_id)
	if from >= 0:
		hotbar[from] = hotbar[slot]
	hotbar[slot] = tool_id
	save_game()
	return true


## Mais uma unidade na mochila (a flecha recolhida do chão).
static func add_tool(tool_id: String, amount := 1) -> void:
	if not debug_mode:
		tools[tool_id] = tool_count(tool_id) + amount


## Tira da barra; vai para a mochila.
static func take_off_bar(slot: int) -> void:
	if slot >= 0 and slot < hotbar.size():
		hotbar[slot] = ""
		save_game()


## As flechas que ele tem.
static func arrows() -> Array[ToolData]:
	return Catalog.tools().filter(func(item: ToolData) -> bool: return item.kind == ToolData.Kind.ARROW and tool_count(item.id) > 0)


## A flecha que o próximo tiro usa, ou null sem nenhuma.
static func arrow() -> ToolData:
	var list := arrows()
	for item in list:
		if item.id == arrow_id:
			return item
	return list[0] if not list.is_empty() else null


## Passa para a flecha seguinte e a devolve.
static func next_arrow() -> ToolData:
	var list := arrows()
	if list.is_empty():
		return null
	arrow_id = list[(list.find(arrow()) + 1) % list.size()].id
	return arrow()


## No primeiro espaço vazio da barra (se ela ainda não tem a ferramenta). Com a
## barra cheia, fica no lugar da mais antiga do mesmo tipo.
static func _put_on_hotbar(tool_id: String) -> void:
	if hotbar.has(tool_id) or not Catalog.tool(tool_id).on_bar():
		return
	var free := hotbar.find("")
	if free < 0:
		var item := Catalog.tool(tool_id)
		for slot in range(hotbar.size()):
			var other := Catalog.tool(hotbar[slot])
			if item == null or other == null or other.id == Catalog.STARTER_TOOL or other.kind != item.kind or other.era >= item.era:
				continue
			if free < 0 or other.era < Catalog.tool(hotbar[free]).era:
				free = slot
	if free >= 0:
		hotbar[free] = tool_id


## Quanto do mineral há para fabricar: o da mochila da expedição (se houver)
## mais o guardado em casa.
static func craft_stock(mineral_id: String, backpack: Dictionary = {}) -> int:
	return int(backpack.get(mineral_id, 0)) + mineral_stock(mineral_id)


## Por que não dá para fabricar ("" se dá): falta material, ou é uma espada
## ou picareta que ele já tem.
static func why_not_craft(item: ToolData, backpack: Dictionary = {}) -> String:
	if item == null or not item.is_craftable():
		return "Não se fabrica."
	if debug_mode or (not item.stacks() and tool_count(item.id) > 0):
		return "Você já tem."
	return _missing_materials(item.recipe, backpack)


## O mesmo para uma peça de armadura.
static func why_not_craft_armor(piece: ArmorData) -> String:
	if piece == null or not piece.is_craftable():
		return "Não se fabrica."
	if owns_armor(piece.id):
		return "Você já tem."
	return _missing_materials(piece.recipe, {})


static func _missing_materials(recipe: Dictionary, backpack: Dictionary) -> String:
	var missing := {}
	for mineral_id in recipe:
		var lacking := int(recipe[mineral_id]) - craft_stock(String(mineral_id), backpack)
		if lacking > 0:
			missing[mineral_id] = lacking
	return "Falta " + Catalog.recipe_text(missing) + "." if not missing.is_empty() else ""


## Fabrica: gasta primeiro o que está na mochila (que muda no lugar) e
## depois o de casa, e põe a ferramenta na barra. Devolve se deu.
static func craft(item: ToolData, backpack: Dictionary = {}) -> bool:
	if why_not_craft(item, backpack) != "":
		return false
	_spend_materials(item.recipe, backpack)
	tools[item.id] = tool_count(item.id) + item.makes
	for extra: String in item.gives:
		tools[extra] = tool_count(extra) + int(item.gives[extra])
	_put_on_hotbar(item.id)
	save_game()
	return true


## Fabrica uma peça de armadura com os minerais de casa; ela vai para o
## manequim, e já vestida se o espaço dela estava vazio.
static func craft_armor(piece: ArmorData) -> bool:
	if why_not_craft_armor(piece) != "":
		return false
	_spend_materials(piece.recipe, {})
	armor_owned.append(piece.id)
	if equipped_piece(piece.slot_key()) == null:
		armor_equipped[piece.slot_key()] = piece.id
	save_game()
	return true


static func _spend_materials(recipe: Dictionary, backpack: Dictionary) -> void:
	for mineral_id in recipe:
		var needed := int(recipe[mineral_id])
		var from_bag := mini(needed, int(backpack.get(mineral_id, 0)))
		if from_bag > 0:
			backpack[mineral_id] = int(backpack[mineral_id]) - from_bag
			if int(backpack[mineral_id]) <= 0:
				backpack.erase(mineral_id)
		if needed > from_bag:
			minerals[mineral_id] = mineral_stock(String(mineral_id)) - (needed - from_bag)
			if int(minerals[mineral_id]) <= 0:
				minerals.erase(mineral_id)


## Gasta uma unidade (uma tocha fincada). A que acaba sai da barra. No modo
## debug nada se gasta.
static func use_tool(tool_id: String) -> bool:
	if tool_count(tool_id) <= 0:
		return false
	if debug_mode:
		return true
	tools[tool_id] = tool_count(tool_id) - 1
	if int(tools[tool_id]) <= 0:
		tools.erase(tool_id)
		var slot := hotbar.find(tool_id)
		if slot >= 0:
			hotbar[slot] = ""
	return true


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
		"dungeon_trips": dungeon_trips,
		"properties": properties,
		"debt": debt,
		"rent_from_day": rent_from_day,
		"letters_read": letters_read,
		"buildings": buildings,
		"arrow_id": arrow_id,
		"wilds_taken": wilds_taken,
		"world_seed": world_seed,
		"day_plan": day_plan.to_dict(),
		"armor_owned": armor_owned,
		"armor_equipped": armor_equipped,
		"tools": tools,
		"hotbar": _hotbar_before_debug if debug_mode else hotbar,
	}


static func from_dict(data: Dictionary) -> void:
	data = _migrate(data)
	day = int(data.get("day", 1))
	dungeon_trips = int(data.get("dungeon_trips", 0))
	arrow_id = String(data.get("arrow_id", ""))
	hand_slot = -1
	properties.clear()
	for property_id in data.get("properties", []):
		if Catalog.property(String(property_id)) != null and not properties.has(String(property_id)):
			properties.append(String(property_id))
	debt = maxi(int(data.get("debt", 0)), 0)
	rent_from_day = int(data.get("rent_from_day", RENT_FIRST_DAY))
	letters_read.clear()
	for letter_id in data.get("letters_read", []):
		letters_read.append(String(letter_id))
	buildings = {}
	var saved_buildings: Dictionary = data.get("buildings", {})
	for site: String in saved_buildings:
		building(site)
		for entry: Dictionary in saved_buildings[site]:
			if Catalog.piece(String(entry.get("piece", ""))) != null:
				building(site).append({"piece": String(entry["piece"]), "x": float(entry["x"]), "z": float(entry["z"]), "turn": int(entry["turn"])})
	world_seed = int(data.get("world_seed", 0))
	wilds_taken = {}
	var saved_wilds: Dictionary = data.get("wilds_taken", {})
	for key in saved_wilds:
		wilds_taken[String(key)] = int(saved_wilds[key])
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
	tools = {}
	var saved_tools: Dictionary = data.get("tools", {})
	for tool_id in saved_tools:
		if Catalog.tool(String(tool_id)) != null and int(saved_tools[tool_id]) > 0:
			tools[String(tool_id)] = int(saved_tools[tool_id])
	hotbar.clear()
	for tool_id in data.get("hotbar", []):
		var id_text := "" if tool_id == null else String(tool_id)
		hotbar.append(id_text if Catalog.tool(id_text) != null and not hotbar.has(id_text) else "")
	hotbar.resize(mini(hotbar.size(), HOTBAR_SIZE))
	_ensure_tools()
	if not data.has("arrow_id"):
		# Saves de antes da barra única: o arco e a vara não estavam nela, e as
		# flechas não se contavam.
		if tool_count("arco_de_caca") > 0 and arrows().is_empty():
			tools["flecha_de_pedra"] = 20
		for item in Catalog.tools():
			if tool_count(item.id) > 0:
				_put_on_hotbar(item.id)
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
		if known_recipes.has(String(recipe_id)) and menu_board.size() < BOARD_SLOTS:
			menu_board.append(String(recipe_id))
	# Saves de antes do plano do dia ganham o plano de hoje agora.
	var saved_plan: Variant = data.get("day_plan")
	day_plan = DayPlan.from_dict(saved_plan) if saved_plan is Dictionary else DayPlan.make(day, world_seed, known_recipes)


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
	if version < 4:
		# Até a versão 3 havia hambúrguer e jantar especial, e pão no lugar do
		# arroz. O executivo passou a gastar feijoada, que ninguém tinha.
		var old_pantry: Dictionary = data.get("pantry", {}).duplicate()
		old_pantry["arroz"] = int(old_pantry.get("arroz", 0)) + int(old_pantry.get("pao", 0))
		old_pantry.erase("pao")
		old_pantry["feijoada"] = int(old_pantry.get("feijoada", 0)) + int(START_PANTRY["feijoada"])
		data["pantry"] = old_pantry
		for key in ["known_recipes", "menu_board"]:
			var kept: Array = data.get(key, []).duplicate()
			kept.erase("hamburguer")
			kept.erase("jantar_especial")
			if not kept.has("prato_executivo") and (key == "known_recipes" or kept.size() < BOARD_SLOTS):
				kept.push_front("prato_executivo")
			data[key] = kept
	if version < 5:
		# Até a versão 4 não havia aluguel: quem já jogava ganha a mesma carência.
		data["rent_from_day"] = int(data.get("day", 1)) + RENT_FIRST_DAY - 1
	return data
