class_name BuildMode
extends Node3D
## O modo de construir, visto de cima: o telhado some, as paredes abaixam e o mouse
## faz tudo. Com uma peça escolhida na barra de baixo (BuildPanel), o clique a põe e o
## arrasto levanta uma fileira de paredes ou forra o chão; com as mãos livres, o clique
## pega um móvel para mudar de lugar ou compra um pedaço do terreno; com a marreta,
## derruba. Ctrl+Z desfaz. Quem abre e fecha é o restaurant_demo.gd.

signal said(text: String)
## O jogador voltou a andar.
signal stopped

const OK_COLOR := Color(0.35, 0.85, 0.4, 0.5)
const BAD_COLOR := Color(0.95, 0.3, 0.25, 0.5)
const AIM_COLOR := Color(0.96, 0.78, 0.3, 0.45)
## A câmera: a inclinação, a que distância fica e a velocidade de passear.
const PITCH := deg_to_rad(-58.0)
const DISTANCE := 17.0
const NEAREST := 7.0
const FARTHEST := 36.0
const PAN_SPEED := 0.9
const TURN_SPEED := 1.6
## Quão depressa a câmera chega aonde vai.
const EASE := 9.0
## Até onde se passeia para fora do terreno.
const PAN_MARGIN := 4.0
const UNDO_STEPS := 40
## A altura em que se procura um móvel sob o mouse, do tampo ao chão.
const PICK_HEIGHTS: Array[float] = [1.0, 0.55, 0.0]

var player: CharacterBody3D
var site: BuildSite
var panel: BuildPanel
## A peça escolhida, ou null com as mãos livres.
var piece: PieceData
## A marreta: cada clique derruba.
var demolishing := false
## O que o clique faria agora: cada peça do arrasto, com o que ela troca (índice em
## GameState.building, ou -1) e por que não cabe.
var plan: Array[Dictionary] = []
## O índice da peça sob o mouse, sem peça escolhida (-1: nenhuma).
var target := -1
## O pedaço de terreno à venda sob o mouse, ou -1.
var parcel := -1
var _active := false
## A peça que está mudando de lugar, como era antes (vazio: é nova).
var _moving: Dictionary = {}
var _turn := 0
var _flip := false
## O ponto do chão sob o mouse, e onde o arrasto começou.
var _point := Vector2.ZERO
var _from: Variant = null
var _box := false
## O que a marreta está derrubando neste arrasto (PieceData.Kind, ou -1).
var _smashing := -1
var _undo: Array[Dictionary] = []
var _camera: Camera3D
var _light: DirectionalLight3D
var _walk_camera: Camera3D
var _focus := Vector2.ZERO
var _yaw := 0.0
var _distance := DISTANCE
var _ghosts: Node3D
var _ghost_key := ""
var _marks: MeshInstance3D
var _grid: MeshInstance3D
var _signs: Node3D


func _init(p_player: CharacterBody3D, p_site: BuildSite) -> void:
	name = "BuildMode"
	player = p_player
	site = p_site


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	panel = BuildPanel.new()
	panel.name = "BuildPanel"
	add_child(panel)
	panel.piece_chosen.connect(take_piece)
	panel.hand_chosen.connect(let_go)
	panel.hammer_chosen.connect(take_hammer)
	panel.undo_chosen.connect(undo)
	panel.exit_chosen.connect(stop)
	_camera = Camera3D.new()
	_camera.name = "BuildCamera"
	_camera.fov = 50.0
	_camera.far = 160.0
	add_child(_camera)
	# De cima, a tarde fica escura demais para ver o que se faz.
	_light = DirectionalLight3D.new()
	_light.rotation = Vector3(deg_to_rad(-70.0), deg_to_rad(25.0), 0.0)
	_light.light_color = Color("ffe9cf")
	_light.light_energy = 0.55
	_light.visible = false
	add_child(_light)
	_ghosts = Node3D.new()
	add_child(_ghosts)
	_marks = MeshInstance3D.new()
	_marks.material_override = _flat(true)
	add_child(_marks)
	_signs = Node3D.new()
	add_child(_signs)


static func _flat(vertex_color: bool, color := Color.WHITE) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = vertex_color
	material.albedo_color = color
	return material


func is_active() -> bool:
	return _active


func start() -> void:
	if _active:
		return
	_active = true
	_undo.clear()
	_walk_camera = get_viewport().get_camera_3d()
	if _walk_camera != null:
		# A vista sobe a partir dos olhos dele.
		_camera.global_transform = _walk_camera.global_transform
	_camera.make_current()
	var area := Rect2()
	for part in BuildSite.land():
		area = part if area.size == Vector2.ZERO else area.merge(part)
	_focus = area.get_center()
	_distance = maxf(DISTANCE, area.size.length() * 1.3)
	_yaw = 0.0
	site.set_cut(true)
	_light.visible = true
	_show_grid()
	_show_signs()
	panel.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func stop() -> void:
	if not _active:
		return
	let_go()
	_active = false
	_undo.clear()
	target = -1
	parcel = -1
	_marks.mesh = null
	if _grid != null:
		_grid.queue_free()
		_grid = null
	_clear(_signs)
	panel.close()
	site.set_cut(false)
	_light.visible = false
	if is_instance_valid(_walk_camera):
		_walk_camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	stopped.emit()


static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


# --- A mão ------------------------------------------------------------------------

func take_piece(p_piece: PieceData) -> void:
	let_go()
	piece = p_piece
	_flip = false


func take_hammer() -> void:
	let_go()
	demolishing = true


## Solta a peça ou a marreta; o móvel que mudava de lugar volta para onde estava.
func let_go() -> void:
	if not _moving.is_empty():
		GameState.building.append(_moving)
		_moving = {}
		_undo.pop_back()
		_after_change()
	piece = null
	demolishing = false
	_from = null
	_smashing = -1
	plan.clear()
	_draw_plan()


# --- A cada quadro ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not _active:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		# O menu do Esc prende o mouse ao fechar.
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_move_camera(delta)
	var mouse := get_viewport().get_mouse_position()
	if panel.covers(mouse) and _from == null:
		target = -1
		parcel = -1
		plan.clear()
		_draw_plan()
		return
	aim(mouse)


func _move_camera(delta: float) -> void:
	var walk := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_yaw += Input.get_axis("camera_right", "camera_left") * TURN_SPEED * delta
	_focus += walk.rotated(-_yaw) * PAN_SPEED * _distance * delta
	_focus = _focus.clamp(Vector2.ONE * -PAN_MARGIN, BuildSite.PLOT + Vector2.ONE * PAN_MARGIN)
	var basis := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, PITCH)
	# A barra tapa a parte de baixo da tela: o meio do que se vê fica um pouco acima.
	var center := Vector3(_focus.x, 0.0, _focus.y) + Basis(Vector3.UP, _yaw) * Vector3(0.0, 0.0, _distance * 0.1)
	var goal := Transform3D(basis, center + basis.z * _distance)
	_camera.global_transform = _camera.global_transform.interpolate_with(goal, 1.0 - exp(-EASE * delta))


## O ponto do plano da altura `height` sob o mouse.
func _ground(mouse: Vector2, height := 0.0) -> Vector2:
	var from := _camera.project_ray_origin(mouse)
	var ray := _camera.project_ray_normal(mouse)
	if ray.y > -0.01:
		return Vector2.INF
	var hit := from + ray * ((height - from.y) / ray.y)
	return Vector2(hit.x, hit.z)


## Olha o que há sob o mouse e o que o clique faria ali.
func aim(mouse: Vector2) -> void:
	_point = _ground(mouse)
	aim_at(_point, [_ground(mouse, PICK_HEIGHTS[0]), _ground(mouse, PICK_HEIGHTS[1]), _point])


## O mesmo, num ponto do terreno; `picks` são os pontos em que se procura uma peça.
func aim_at(point: Vector2, picks: Array = [point]) -> void:
	_point = point
	if not point.is_finite():
		return
	plan.clear()
	target = -1
	parcel = -1
	if piece != null:
		plan = _plan_piece()
	else:
		for pick: Vector2 in picks:
			target = pick_piece(pick)
			if target >= 0:
				break
		var here := GameState.parcel_at(point)
		if target < 0 and here >= 0 and not demolishing and not GameState.owns_parcel(here):
			parcel = here
		if _smashing >= 0 and target >= 0 and _kind_of(target) == _smashing:
			_smash(target)
			target = -1
	_draw_plan()


static func _kind_of(index: int) -> int:
	return BuildRules.piece_of(GameState.building[index]).kind


## A peça já posta em `point`: o que se pendura, o móvel, a parede, o tapete e, por
## último, o chão (que só a marreta pega).
func pick_piece(point: Vector2) -> int:
	var best := -1
	var best_rank := 99
	for index in range(GameState.building.size()):
		var entry: Dictionary = GameState.building[index]
		var what := BuildRules.piece_of(entry)
		var area := BuildRules.footprint(what, entry)
		var rank := 1
		match what.kind:
			PieceData.Kind.HANG:
				area = _hang_area(entry)
				rank = 0
			PieceData.Kind.FURNITURE:
				rank = 1
			PieceData.Kind.RUG:
				rank = 3
			PieceData.Kind.FLOOR:
				rank = 4
			_:
				area = area.grow(0.12)
				rank = 2
		if rank == 4 and not demolishing:
			continue
		if rank < best_rank and area.has_point(point):
			best = index
			best_rank = rank
	return best


## O chão na frente da parede onde a coisa está pendurada.
func _hang_area(entry: Dictionary) -> Rect2:
	var normal := BuildRules.facing(int(entry["turn"]))
	var size := Vector2(1.2, 0.5) if absf(normal.x) < 0.5 else Vector2(0.5, 1.2)
	return Rect2(BuildRules.at(entry) + normal * (site.hang_offset(entry) + 0.2) - size * 0.5, size)


# --- O que o clique faria --------------------------------------------------------------

func _drags() -> bool:
	return _moving.is_empty() and piece != null and (piece.kind == PieceData.Kind.WALL or piece.kind == PieceData.Kind.FLOOR)


func _plan_piece() -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	var start: Vector2 = _from if _from != null else _point
	if piece.kind == PieceData.Kind.HANG:
		var spot := _hang_spot()
		if not spot.is_empty():
			spots.append(spot)
	elif piece.kind == PieceData.Kind.WALL and _from != null:
		spots = BuildRules.edge_run(BuildSite.PLOT, start, _point, _box, _flip)
	elif piece.is_edge():
		spots.append(BuildRules.snap_edge(BuildSite.PLOT, _point, _flip))
	elif piece.kind == PieceData.Kind.FLOOR:
		spots = BuildRules.floor_run(BuildSite.PLOT, start, _point)
	else:
		spots.append(BuildRules.snap_cells(BuildSite.PLOT, piece, _point, _turn))
	var list: Array[Dictionary] = []
	var land := BuildSite.land()
	for spot in spots:
		spot["piece"] = piece.id
		var swap := _swapped(spot)
		var step := {"entry": spot, "swap": swap, "problem": ""}
		if swap >= 0:
			var old: Dictionary = GameState.building[swap]
			if old["piece"] == piece.id:
				# Já é igual: só avisa quando era a única.
				if spots.size() > 1:
					continue
				step["problem"] = "Já há uma peça igual aqui."
			elif spots.size() > 1 and piece.kind == PieceData.Kind.WALL and _kind_of(swap) != PieceData.Kind.WALL:
				# Uma fileira de paredes não tapa portas nem janelas.
				continue
			else:
				step["problem"] = _swap_problem(old)
			spot["turn"] = old["turn"] if piece.is_edge() and not _flip else spot["turn"]
		if step["problem"] == "":
			var rest := GameState.building
			if swap >= 0:
				rest = rest.duplicate()
				rest.remove_at(swap)
			step["problem"] = BuildRules.problem(land, site.inside, rest, piece, spot)
		list.append(step)
	return list


## A peça que esta trocaria: outra parede na mesma borda, outro chão no mesmo quadrado.
func _swapped(spot: Dictionary) -> int:
	if not piece.is_edge() and piece.kind != PieceData.Kind.FLOOR:
		return -1
	for index in range(GameState.building.size()):
		var other: Dictionary = GameState.building[index]
		var what := BuildRules.piece_of(other)
		if BuildRules.at(other).is_equal_approx(BuildRules.at(spot)) and (what.is_edge() if piece.is_edge() else what.kind == PieceData.Kind.FLOOR):
			return index
	return -1


func _swap_problem(old: Dictionary) -> String:
	if BuildSite.is_entrance(old) and (piece.kind != PieceData.Kind.DOOR or piece.low):
		return "Aqui é a porta da rua: só dá para trocar por outra porta."
	if (piece.kind != PieceData.Kind.WALL or piece.low) and BuildRules.holds_something(GameState.building, old):
		return "Tire antes o que está pendurado nela."
	return ""


## O lado de parede mais perto do mouse.
func _hang_spot() -> Dictionary:
	var best := {}
	var nearest := 1.6
	for spot in BuildRules.hang_spots(GameState.building):
		var normal: Vector2 = spot["normal"]
		var distance := _point.distance_to(BuildRules.at(spot) + normal * (float(spot["out"]) + 0.3))
		if distance < nearest:
			nearest = distance
			best = {"x": spot["x"], "z": spot["z"], "turn": spot["turn"]}
	return best


## Quanto custa o plano, já descontado o que volta das peças trocadas:
## {"coins", "materials", "count"}.
func plan_cost() -> Dictionary:
	var total := {"coins": 0, "materials": {}, "count": 0}
	if piece == null or not _moving.is_empty():
		return total
	for step in plan:
		if step["problem"] != "":
			continue
		total["count"] += 1
		total["coins"] += piece.cost
		_add(total["materials"], piece.materials, 1)
		if int(step["swap"]) >= 0:
			var old := BuildRules.piece_of(GameState.building[step["swap"]])
			total["coins"] -= GameState.refund(old)
			_add(total["materials"], old.materials, -1)
	return total


static func _add(total: Dictionary, materials: Dictionary, times: int) -> void:
	for id: String in materials:
		total[id] = int(total.get(id, 0)) + int(materials[id]) * times


## Por que o clique não faria nada, ou "".
func plan_problem() -> String:
	if piece == null:
		return ""
	if plan.is_empty():
		return "Chegue perto de uma parede inteira." if piece.kind == PieceData.Kind.HANG else "Não há o que mudar aqui."
	if plan.all(func(step: Dictionary) -> bool: return step["problem"] != ""):
		return plan[0]["problem"]
	if not _moving.is_empty() or GameState.debug_mode:
		return ""
	if GameState.reputation < piece.min_reputation:
		return "Precisa de %d estrelas." % piece.min_reputation
	var cost := plan_cost()
	if int(cost["coins"]) > GameState.coins:
		return "Faltam $%d." % (int(cost["coins"]) - GameState.coins)
	for id: String in cost["materials"]:
		if int(cost["materials"][id]) > GameState.mineral_stock(id):
			return "Falta %s: precisa de %d, tem %d." % [Catalog.item_name(id).to_lower(), cost["materials"][id], GameState.mineral_stock(id)]
	return ""


# --- Entrada --------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not _active:
		return
	var click := event as InputEventMouseButton
	if click != null:
		_on_mouse_button(click)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_Z and key.ctrl_pressed:
		undo()
	elif key.physical_keycode == KEY_ESCAPE:
		if piece != null or demolishing:
			let_go()
		else:
			stop()
	elif key.is_action_pressed("build_mode"):
		stop()
	elif key.is_action_pressed("build_turn"):
		turn(1)
	elif key.is_action_pressed("build_remove"):
		if not _moving.is_empty():
			let_go()
		elif target >= 0:
			_remember()
			_smash(target)
		else:
			take_hammer()
	elif key.is_action_pressed("build_cancel"):
		let_go()
	else:
		return
	get_viewport().set_input_as_handled()


func _on_mouse_button(click: InputEventMouseButton) -> void:
	if not click.pressed:
		if click.button_index == MOUSE_BUTTON_LEFT:
			release()
		return
	if panel.covers(click.position):
		return
	match click.button_index:
		MOUSE_BUTTON_LEFT:
			aim(click.position)
			press(click.shift_pressed)
		MOUSE_BUTTON_RIGHT:
			let_go()
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			_distance = clampf(_distance * (0.9 if click.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), NEAREST, FARTHEST)
		_:
			return
	get_viewport().set_input_as_handled()


func turn(step: int) -> void:
	_turn = posmod(_turn + step, 4)
	_flip = not _flip


## O botão do mouse desceu em _point; com `box`, o arrasto de paredes fecha uma sala.
func press(box := false) -> void:
	_box = box
	if _drags():
		_from = _point
	elif piece != null:
		_put()
	elif demolishing:
		if target >= 0:
			_remember()
			_smashing = _kind_of(target)
			if not _smash(target):
				_smashing = -1
				_undo.pop_back()
	elif target >= 0:
		_pick_up()
	elif parcel >= 0:
		buy_parcel(parcel)


func release() -> void:
	_smashing = -1
	if _from == null:
		return
	if piece != null:
		plan = _plan_piece()
		_put()
	_from = null


## Põe na obra tudo o que cabe do plano.
func _put() -> void:
	var problem := plan_problem()
	if problem != "":
		said.emit(problem)
		return
	if not _moving.is_empty():
		GameState.building.append((plan[0]["entry"] as Dictionary).duplicate())
		GameState.save_game()
		_moving = {}
		piece = null
		plan.clear()
	else:
		_remember()
		# Tira antes o que sai, do fim para o começo, para os índices valerem.
		var gone: Array[int] = []
		for step in plan:
			if step["problem"] == "" and int(step["swap"]) >= 0:
				gone.append(int(step["swap"]))
		gone.sort()
		gone.reverse()
		for index in gone:
			GameState.dismantle(index)
		for step in plan:
			if step["problem"] == "":
				GameState.build_piece((step["entry"] as Dictionary).duplicate())
	Sfx.play("machado_1", -4.0, 1.2)
	_after_change()


func _pick_up() -> void:
	var picked: Dictionary = GameState.building[target]
	var what := BuildRules.piece_of(picked)
	if what.is_edge():
		said.emit("Parede não muda de lugar: derrube com a marreta (%s), ou escolha outra peça para pôr no lugar dela." % GameSettings.key_text("build_remove"))
		return
	_remember()
	piece = what
	_turn = int(picked["turn"])
	GameState.building.remove_at(target)
	_moving = picked
	target = -1
	Sfx.play("pegar")
	_after_change()


## Derruba uma peça e devolve o que ela rende.
func _smash(index: int) -> bool:
	var gone: Dictionary = GameState.building[index]
	var what := BuildRules.piece_of(gone)
	var problem := ""
	if what.unique:
		problem = "%s vem com o restaurante: dá para mudar de lugar, mas não para tirar." % what.name
	elif BuildSite.is_entrance(gone):
		problem = "Aqui é a porta da rua: só dá para trocar por outra porta."
	elif what.is_edge() and BuildRules.holds_something(GameState.building, gone):
		problem = "Tire antes o que está pendurado nela."
	if problem != "":
		if _smashing < 0 or not demolishing:
			said.emit(problem)
		return false
	GameState.dismantle(index)
	Sfx.play("arvore_racha", -6.0, 1.3)
	_after_change()
	return true


func buy_parcel(index: int) -> void:
	var reason := GameState.why_not_buy_parcel(index)
	if reason != "":
		said.emit(reason + ".")
		return
	_remember()
	GameState.buy_parcel(index)
	Sfx.play("moeda")
	said.emit("O pedaço é seu! Você tem %d de %d." % [GameState.parcels.size(), GameState.PARCELS * GameState.PARCELS])
	_after_change()


# --- Desfazer ------------------------------------------------------------------------

func _remember() -> void:
	_undo.append(GameState.work_snapshot())
	if _undo.size() > UNDO_STEPS:
		_undo.pop_front()


func can_undo() -> bool:
	return not _undo.is_empty()


func undo() -> void:
	if not _moving.is_empty():
		let_go()
		return
	if _undo.is_empty():
		said.emit("Não há o que desfazer.")
		return
	GameState.restore_work(_undo.pop_back())
	Sfx.play("pegar", -4.0, 0.8)
	_after_change()


func _after_change() -> void:
	site.refresh()
	target = -1
	if _active:
		_show_grid()
		_show_signs()
		panel.refresh_status()


# --- Tela -----------------------------------------------------------------------------

## O que mostrar ao lado do mouse, e se dá certo: [texto, bom].
func note() -> Array:
	if piece != null:
		var problem := plan_problem()
		if problem != "":
			return [problem, false]
		if not _moving.is_empty():
			return ["Deixar aqui", true]
		var cost := plan_cost()
		var text := "%s$%d" % ["%d × %s: " % [cost["count"], piece.name] if int(cost["count"]) > 1 else "", cost["coins"]]
		var materials: PackedStringArray = []
		for id: String in cost["materials"]:
			if int(cost["materials"][id]) != 0:
				materials.append("%d %s" % [cost["materials"][id], Catalog.item_name(id).to_lower()])
		return [text + (" e " + ", ".join(materials) if not materials.is_empty() else ""), true]
	if target >= 0:
		var what := BuildRules.piece_of(GameState.building[target])
		if demolishing:
			return ["%s: volta $%d" % [what.name, GameState.refund(what)], not what.unique]
		return [what.name, true]
	if parcel >= 0:
		var reason := GameState.why_not_buy_parcel(parcel)
		return ["Comprar este pedaço: $%d" % GameState.parcel_price() if reason == "" else reason, reason == ""]
	return ["", true]


func hints() -> Array:
	var turn_key := GameSettings.key_text("build_turn")
	if piece != null:
		var how := "pôr"
		if _drags():
			how = "arraste uma fileira (Shift fecha uma sala)" if piece.kind == PieceData.Kind.WALL else "arraste para forrar"
		return [["Clique", how], [turn_key, "girar"], [GameSettings.key_text("build_cancel"), "largar"]]
	if demolishing:
		return [["Clique", "derrubar (arraste para seguir)"], ["Ctrl+Z", "desfazer"], [GameSettings.key_text("build_cancel"), "largar a marreta"]]
	return [["Clique", "mudar um móvel de lugar"], ["Roda", "aproximar"], ["Ctrl+Z", "desfazer"], [GameSettings.key_text("build_mode"), "voltar a andar"]]


func _draw_plan() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var blocked := piece != null and plan_problem() != ""
	for step in plan:
		var area := BuildRules.footprint(piece, step["entry"])
		if piece.kind == PieceData.Kind.HANG:
			area = _hang_area(step["entry"])
		_quad(tool, area, BAD_COLOR if blocked or step["problem"] != "" else OK_COLOR, 0.09)
		any = true
	if target >= 0 and target < GameState.building.size():
		var entry: Dictionary = GameState.building[target]
		var what := BuildRules.piece_of(entry)
		_quad(tool, _hang_area(entry) if what.kind == PieceData.Kind.HANG else BuildRules.footprint(what, entry).grow(0.05), BAD_COLOR if demolishing else AIM_COLOR, 0.09)
		any = true
	if parcel >= 0:
		_quad(tool, GameState.parcel_rect(parcel), OK_COLOR if GameState.why_not_buy_parcel(parcel) == "" else BAD_COLOR, 0.12)
		any = true
	_marks.mesh = tool.commit() if any else null
	_draw_ghosts()
	if _active:
		var text := note()
		panel.show_note(String(text[0]), bool(text[1]), get_viewport().get_mouse_position())


## As peças do plano, meio transparentes, no lugar onde vão ficar.
func _draw_ghosts() -> void:
	var key := "%s %d" % [piece.id if piece != null else "", plan.size()]
	if key != _ghost_key:
		_ghost_key = key
		_clear(_ghosts)
		for _step in plan:
			var ghost := PieceModels.make(piece)
			for node in ghost.find_children("*", "GeometryInstance3D", true, false):
				(node as GeometryInstance3D).transparency = 0.35
			_ghosts.add_child(ghost)
	if plan.is_empty():
		return
	var rooms := site.inside
	if piece.is_edge():
		var after := GameState.building.duplicate()
		for step in plan:
			after.append(step["entry"])
		rooms = BuildRules.enclosed(BuildSite.PLOT, after)
	for index in range(plan.size()):
		var ghost := _ghosts.get_child(index) as Node3D
		site.place(ghost, piece, plan[index]["entry"], rooms)
		ghost.position.y = 0.03
		if (piece.is_edge() and not piece.low) or piece.kind == PieceData.Kind.HANG:
			ghost.scale.y = BuildSite.CUT_HEIGHT


static func _quad(tool: SurfaceTool, area: Rect2, color: Color, y: float) -> void:
	var a := area.position
	var b := area.end
	for corner: Vector2 in [a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)]:
		tool.set_color(color)
		tool.add_vertex(Vector3(corner.x, y, corner.y))


## A grade de 2 m (e, mais fraca, a de 1 m) nos pedaços comprados.
func _show_grid() -> void:
	if _grid != null:
		_grid.queue_free()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for area in BuildSite.land():
		for i in range(int(GameState.PARCEL) + 1):
			var thick := 0.035 if i % 2 == 0 else 0.012
			_quad(tool, Rect2(area.position.x + i - thick * 0.5, area.position.y, thick, area.size.y), Color.WHITE, 0.07)
			_quad(tool, Rect2(area.position.x, area.position.y + i - thick * 0.5, area.size.x, thick), Color.WHITE, 0.07)
	_grid = MeshInstance3D.new()
	_grid.mesh = tool.commit()
	_grid.material_override = _flat(false, Color(1.0, 0.92, 0.7, 0.26))
	add_child(_grid)


## O preço em cima de cada pedaço que já dá para comprar.
func _show_signs() -> void:
	_clear(_signs)
	for index in range(GameState.PARCELS * GameState.PARCELS):
		var reason := GameState.why_not_buy_parcel(index)
		if GameState.owns_parcel(index) or reason.begins_with("Compre"):
			continue
		var label := Label3D.new()
		var center := GameState.parcel_rect(index).get_center()
		label.position = Vector3(center.x, 0.9, center.y)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font = UiTheme.title_font()
		label.font_size = 110
		label.outline_size = 30
		label.outline_modulate = UiTheme.WOOD_EDGE
		label.modulate = UiTheme.GOLD if reason == "" else Color(UiTheme.CREAM, 0.75)
		label.pixel_size = 0.007
		label.text = "À venda\n$%d" % GameState.parcel_price()
		_signs.add_child(label)
