class_name BuildMode
extends Node3D
## O modo de construir, em primeira pessoa: o jogador escolhe a peça no catálogo
## (BuildPanel), olha para onde a quer, e ela encaixa na grade com o chão verde ou
## vermelho embaixo. Com as mãos livres, a mira pega uma peça já posta, para mudar
## de lugar ou desmontar. Quem abre e fecha é o restaurant_demo.gd.

## Uma peça entrou, saiu ou mudou de lugar.
signal changed(site: BuildSite)
signal said(text: String)

const REACH := 6.0
## Sem olhar para o chão, a peça fica a esta distância.
const AHEAD := 3.5
## Longe do lote, a construção se fecha sozinha.
const LEAVE_DISTANCE := 7.0
const OK_COLOR := Color(0.35, 0.85, 0.4, 0.45)
const BAD_COLOR := Color(0.95, 0.3, 0.25, 0.45)
const AIM_COLOR := Color(0.96, 0.78, 0.3, 0.4)

var player: CharacterBody3D
var camera: FollowCamera
var panel: BuildPanel
var site: BuildSite
## A peça na mão, ou null com as mãos livres.
var piece: PieceData
## O que o dono do lugar ainda proíbe (na taverna: mesas e caminhos):
## (site, piece, entry) -> String. O segundo só se confere ao pôr, por ser caro.
var check: Callable
var final_check: Callable

var entry: Dictionary = {}
var problem := ""
## A peça sob a mira, com as mãos livres (-1: nenhuma).
var target := -1
## A peça que está mudando de lugar: como era antes de sair (vazio: é nova).
var _moving: Dictionary = {}
var _turn := 0
var _flip := false
var _ghost: Node3D
var _marker: MeshInstance3D
var _material: StandardMaterial3D
var _grid: MeshInstance3D
var _missing: PackedStringArray = []


func _init(p_player: CharacterBody3D, p_camera: FollowCamera) -> void:
	name = "BuildMode"
	player = p_player
	camera = p_camera


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	panel = BuildPanel.new()
	panel.name = "BuildPanel"
	add_child(panel)
	panel.piece_chosen.connect(take_piece)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker = MeshInstance3D.new()
	_marker.mesh = BoxMesh.new()
	_marker.material_override = _material
	_marker.visible = false
	add_child(_marker)


func is_active() -> bool:
	return site != null


## Começa a construir em `p_site`, já com o catálogo aberto.
func start(p_site: BuildSite) -> void:
	site = p_site
	_missing = _status()
	_show_grid()
	panel.open_for(site, _missing)


func stop() -> void:
	if site == null:
		return
	_drop()
	site = null
	target = -1
	_marker.visible = false
	if _grid != null:
		_grid.queue_free()
		_grid = null


func _status() -> PackedStringArray:
	return PackedStringArray() if site.walled else BuildRules.missing(site.rect.size, site.layout())


# --- A peça na mão ----------------------------------------------------------------

func take_piece(p_piece: PieceData) -> void:
	_drop()
	piece = p_piece
	_flip = false
	# A frente do móvel começa virada para o jogador.
	_turn = roundi((player.rotation.y + PI) / (PI * 0.5))
	_make_ghost()


## Larga a peça da mão: a nova some, a que mudava volta para onde estava.
func _drop() -> void:
	if not _moving.is_empty():
		site.layout().append(_moving)
		_moving = {}
		_after_change()
	piece = null
	entry = {}
	problem = ""
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null


func _make_ghost() -> void:
	if _ghost != null:
		_ghost.queue_free()
	_ghost = PieceModels.make(piece)
	_ghost.visible = false
	add_child(_ghost)
	for node in _ghost.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).transparency = 0.35


func update() -> void:
	if site == null or panel.is_open():
		return
	if site.distance_to(player.global_position) > LEAVE_DISTANCE:
		stop()
		return
	if piece == null:
		_update_target()
		return
	entry = _snap()
	if entry.is_empty():
		problem = "Olhe para uma parede inteira."
		_ghost.visible = false
		_marker.visible = false
		return
	problem = _problem_at(entry)
	_ghost.visible = true
	site.place(_ghost, piece, entry, BuildRules.enclosed(site.rect.size, site.layout() + [entry]) if piece.is_edge() and not site.walled else {})
	_ghost.position += site.position
	_mark(piece, entry, OK_COLOR if problem == "" else BAD_COLOR)


func _snap() -> Dictionary:
	var size := site.rect.size
	var result := {}
	if piece.kind == PieceData.Kind.HANG:
		var hit := _aim_ray()
		var point: Vector3 = hit["position"] if not hit.is_empty() else ground_aim()
		var here := site.to_plot(point)
		var feet := site.to_plot(player.global_position)
		var nearest := 2.5
		for spot in BuildRules.hang_spots(size, site.walled, site.layout()):
			var normal: Vector2 = spot["normal"]
			# Só o lado da parede em que o jogador está.
			if (feet - BuildRules.at(spot)).dot(normal) <= 0.0:
				continue
			var distance := here.distance_to(BuildRules.at(spot) + normal * float(spot["out"]))
			if distance < nearest:
				nearest = distance
				result = {"x": spot["x"], "z": spot["z"], "turn": spot["turn"]}
	elif piece.is_edge():
		result = BuildRules.snap_edge(size, site.walled, site.to_plot(ground_aim()), _flip)
	else:
		result = BuildRules.snap_cells(size, piece, site.to_plot(ground_aim()), _turn)
	if not result.is_empty():
		result["piece"] = piece.id
	return result


## O ponto do chão para onde o jogador olha, até REACH metros dele. Uma parede na
## frente segura a mira do lado de cá.
func ground_aim() -> Vector3:
	var eye := camera.eye_position()
	var direction := camera.look_direction()
	var flat := Vector2(direction.x, direction.z)
	var distance := AHEAD
	if direction.y < -0.05:
		distance = minf(eye.y / -direction.y * flat.length(), REACH)
	flat = flat.normalized() * distance if flat.length() > 0.001 else Vector2.ZERO
	var point := Vector3(eye.x + flat.x, 0.0, eye.z + flat.y)
	var query := PhysicsRayQueryParameters3D.create(eye, point + Vector3(0.0, 0.05, 0.0), DungeonTavern.WALL_LAYER, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var wall: Vector3 = hit["position"] + (hit["normal"] as Vector3) * 0.05
		point = Vector3(wall.x, 0.0, wall.z)
	return point


func _aim_ray() -> Dictionary:
	var eye := camera.eye_position()
	var query := PhysicsRayQueryParameters3D.create(eye, eye + camera.look_direction() * REACH, 1 | DungeonTavern.WALL_LAYER | BuildSite.AIM_LAYER, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func _problem_at(where: Dictionary) -> String:
	var reason := BuildRules.problem(site.rect.size, site.walled, site.layout(), piece, where)
	if reason != "":
		return reason
	var feet := site.to_plot(player.global_position)
	for area in BuildRules.blockers(piece, where):
		if area.grow(0.33).has_point(feet):
			return "Você está no lugar da peça."
	if check.is_valid():
		reason = String(check.call(site, piece, where))
	if reason == "" and _moving.is_empty():
		reason = GameState.why_not_build(piece)
	return reason


## O chão embaixo da peça, na cor de "cabe", "não cabe" ou "na mira".
func _mark(what: PieceData, where: Dictionary, color: Color) -> void:
	var area := BuildRules.footprint(what, where)
	(_marker.mesh as BoxMesh).size = Vector3(area.size.x, 0.02, area.size.y)
	_marker.position = site.position + Vector3(area.get_center().x, 0.07, area.get_center().y)
	_material.albedo_color = color
	_marker.visible = true


## A peça já posta para onde ele olha.
func _update_target() -> void:
	target = -1
	var hit := _aim_ray()
	if not hit.is_empty() and (hit["collider"] as Object).has_meta("piece"):
		target = int((hit["collider"] as Object).get_meta("piece"))
	if target >= site.layout().size():
		target = -1
	_marker.visible = target >= 0
	if target >= 0:
		_mark(BuildRules.piece_of(site.layout()[target]), site.layout()[target], AIM_COLOR)


# --- O que o jogador faz --------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if site == null or panel.is_open():
		return
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			turn(1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()
		elif wheel.is_action_pressed("attack"):
			use()
			get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.is_action_pressed("interact"):
		use()
	elif key.is_action_pressed("build_turn"):
		turn(1)
	elif key.is_action_pressed("build_remove"):
		remove()
	elif key.is_action_pressed("build_mode"):
		panel.open_for(site, _missing)
	elif key.is_action_pressed("build_cancel"):
		if piece != null:
			_drop()
		else:
			stop()
	else:
		return
	get_viewport().set_input_as_handled()


func turn(step: int) -> void:
	_turn = posmod(_turn + step, 4)
	_flip = not _flip


## Põe a peça da mão ou, sem peça, pega a que está na mira.
func use() -> void:
	if piece != null:
		_put()
	elif target >= 0:
		_pick_up()


func _put() -> void:
	if entry.is_empty() or problem != "":
		said.emit(problem)
		return
	if final_check.is_valid():
		var reason := String(final_check.call(site, piece, entry))
		if reason != "":
			said.emit(reason)
			return
	var placed := entry.duplicate()
	if _moving.is_empty():
		if not GameState.build_piece(site.id, placed):
			said.emit(GameState.why_not_build(piece))
			return
		# A peça continua na mão, para pôr outra igual ao lado.
	else:
		site.layout().append(placed)
		GameState.save_game()
		_moving = {}
		_drop()
	Sfx.play("machado_1", -4.0, 1.2)
	_after_change()


func _pick_up() -> void:
	var list := site.layout()
	var picked: Dictionary = list[target]
	if BuildRules.piece_of(picked).kind == PieceData.Kind.WALL and BuildRules.holds_something(list, picked):
		said.emit("Tire antes o que está pendurado nela.")
		return
	take_piece(BuildRules.piece_of(picked))
	_turn = int(picked["turn"])
	list.remove_at(target)
	_moving = picked
	target = -1
	Sfx.play("pegar")
	_after_change()


## Desmonta a peça da mira, ou a que está mudando de lugar.
func remove() -> void:
	if not _moving.is_empty():
		_drop()
		target = site.layout().size() - 1
	elif piece != null:
		_drop()
		return
	if target < 0:
		return
	var gone: Dictionary = site.layout()[target]
	var what := BuildRules.piece_of(gone)
	if what.kind == PieceData.Kind.WALL and BuildRules.holds_something(site.layout(), gone):
		said.emit("Tire antes o que está pendurado nela.")
		return
	GameState.dismantle(site.id, target)
	target = -1
	Sfx.play("arvore_racha", -6.0, 1.3)
	var back := "$%d" % GameState.refund(what)
	if not what.materials.is_empty():
		back += " e " + Catalog.recipe_text(what.materials)
	said.emit("%s desmontada. Voltam %s." % [what.name, back])
	_after_change()


func _after_change() -> void:
	site.refresh()
	var before := _missing
	_missing = _status()
	if not site.walled and _missing.is_empty() and not before.is_empty() and _moving.is_empty():
		said.emit("O lugar está pronto para virar um comércio!")
		Sfx.play("perfeito")
	changed.emit(site)


# --- Tela -----------------------------------------------------------------------------

func hints() -> Array:
	var exit: Array = [GameSettings.key_text("build_cancel"), "sair"]
	var catalog: Array = [GameSettings.key_text("build_mode"), "peças"]
	if piece != null:
		if problem != "":
			return [["!", problem], [GameSettings.key_text("build_turn"), "girar"], [GameSettings.key_text("build_cancel"), "largar"]]
		return [[GameSettings.key_text("interact"), "pôr: %s" % piece.name.to_lower()], [GameSettings.key_text("build_turn"), "girar"], catalog, [GameSettings.key_text("build_cancel"), "largar"]]
	if target >= 0:
		return [[GameSettings.key_text("interact"), "mudar de lugar"], [GameSettings.key_text("build_remove"), "desmontar"], catalog, exit]
	if not _missing.is_empty():
		return [catalog, exit, ["!", "Falta: %s" % _missing[0]]]
	return [catalog, exit]


func action() -> Dictionary:
	if piece != null:
		return {"kind": "place" if problem == "" else "blocked", "icon": UiIcons.HAMMER}
	return {"kind": "place", "icon": UiIcons.HAMMER} if target >= 0 else {}


## As linhas da grade de 2 m (e, mais fracas, as de 1 m) no chão do lote.
func _show_grid() -> void:
	if _grid != null:
		_grid.queue_free()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var size := site.rect.size
	for x in range(int(size.x) + 1):
		_grid_line(tool, Vector2(x, size.y * 0.5), Vector2(0.03 if x % 2 == 0 else 0.012, size.y))
	for z in range(int(size.y) + 1):
		_grid_line(tool, Vector2(size.x * 0.5, z), Vector2(size.x, 0.03 if z % 2 == 0 else 0.012))
	_grid = MeshInstance3D.new()
	_grid.mesh = tool.commit()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.92, 0.7, 0.28)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_grid.material_override = material
	_grid.position = site.position + Vector3(0.0, 0.06, 0.0)
	add_child(_grid)


func _grid_line(tool: SurfaceTool, center: Vector2, size: Vector2) -> void:
	var a := center - size * 0.5
	var b := center + size * 0.5
	for corner: Vector2 in [a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)]:
		tool.add_vertex(Vector3(corner.x, 0.0, corner.y))
