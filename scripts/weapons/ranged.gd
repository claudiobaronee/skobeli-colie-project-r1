class_name Ranged
extends Node3D
## O arco e os cajados na mão do jogador, iguais na floresta e na masmorra: o
## clique puxa a corda (e soltar atira) ou lança a magia do cajado, que gasta
## mana. Os tiros (Shot) são filhos deste nó.

## Um tiro acertou alguém.
signal struck(target: Node3D)
## Não deu para atirar, e por quê.
signal refused(text: String)
## As luas devolveram vida.
signal healed(hearts: float)

## Quanto tempo o arco leva para puxar todo, e a velocidade da flecha.
const DRAW_TIME := 0.75
const ARROW_SPEED_MIN := 13.0
const ARROW_SPEED_MAX := 36.0
const ARROW_COOLDOWN := 0.4
## A magia sai no meio do gesto do cajado.
const CAST_DELAY := 0.16
const FIRE_SPEED := 17.0
const ICE_SPEED := 24.0
const MOON_SPEED := 9.0

var camera: FollowCamera
var held: HeldItem
var aim: AimHud
## Quem atira (recolhe as flechas).
var shooter: Node3D
var solid: Callable
## O que a armadura soma ao dano.
var bonus := 0
var mana := Magic.MAX_MANA
var drawing := false
var shots := 0

var _draw_time := 0.0
var _cooldown := 0.0
var _cast_in := -1.0
var _casting: ToolData
var _holding := false
## O clique dado antes de a recarga acabar.
var _buffer := InputBuffer.new()


func _init(p_camera: FollowCamera, p_held: HeldItem, p_aim: AimHud, p_shooter: Node3D) -> void:
	name = "Ranged"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera = p_camera
	held = p_held
	aim = p_aim
	shooter = p_shooter


## O clique com o arco ou o cajado na mão.
func press(tool: ToolData) -> void:
	if tool.kind == ToolData.Kind.STAFF:
		_holding = true
		if _cooldown > 0.0:
			_buffer.press(&"attack")
		cast(tool)
		return
	if GameState.arrow() == null:
		refused.emit("Sem flechas: faça mais na bancada (%s dá %d)." % [Catalog.tool("flecha_de_pedra").recipe_text(), Catalog.tool("flecha_de_pedra").makes])
	elif _cooldown <= 0.0:
		drawing = true
		_draw_time = 0.0
		Sfx.play("arco", -6.0)
	else:
		_buffer.press(&"attack")


## Soltou o clique: a flecha sai com a força da corda.
func release(tool: ToolData) -> void:
	_holding = false
	if drawing and tool != null and tool.kind == ToolData.Kind.BOW:
		shoot(tool, clampf(_draw_time / DRAW_TIME, 0.0, 1.0))
	drawing = false


## A cada quadro. `tool` é o que está na mão, ou null se não dá para usar agora.
func update(delta: float, tool: ToolData) -> void:
	mana = Magic.MAX_MANA if GameState.debug_mode else minf(mana + Magic.MANA_REGEN * delta, Magic.MAX_MANA)
	_cooldown = maxf(_cooldown - delta, 0.0)
	var pressed := Input.is_action_pressed("attack")
	if not pressed or tool == null:
		drawing = false
		_holding = false
	if tool == null:
		_buffer.clear()
	elif _buffer.wants(&"attack") and _cooldown <= 0.0 and _cast_in < 0.0:
		_buffer.clear()
		# A corda só se puxa com o botão ainda apertado; a magia sai com o toque.
		if tool.kind == ToolData.Kind.STAFF:
			cast(tool)
		elif pressed and tool.kind == ToolData.Kind.BOW:
			press(tool)
	_buffer.update(delta)
	if drawing:
		_draw_time += delta
	if _cast_in >= 0.0:
		_cast_in -= delta
		if _cast_in < 0.0:
			fire_spell(_casting)
	elif _holding and tool.kind == ToolData.Kind.STAFF and _cooldown <= 0.0 and mana >= _cost(tool):
		cast(tool)
	var bow := held.model as WildBow
	if bow != null:
		bow.pull = clampf(_draw_time / DRAW_TIME, 0.0, 1.0) if drawing else lerpf(bow.pull, 0.0, 1.0 - exp(-30.0 * delta))
		bow.set_arrow(GameState.arrow() if _cooldown <= 0.0 else null)
	aim.pull = -1.0
	aim.spell = ""
	if tool != null and tool.kind == ToolData.Kind.BOW:
		aim.pull = bow.pull if drawing and bow != null else 0.0
	elif tool != null and tool.kind == ToolData.Kind.STAFF:
		aim.spell = tool.spell


func _cost(tool: ToolData) -> float:
	return 0.0 if GameState.debug_mode else float(Magic.SPELLS[tool.spell]["mana"])


# --- Arco -------------------------------------------------------------------------

## Solta a flecha com a corda puxada em `pull` (0 a 1), para onde a câmera
## olha. Devolve null sem flechas.
func shoot(tool: ToolData, pull: float) -> Shot:
	var arrow := GameState.arrow()
	if arrow == null or not GameState.use_tool(arrow.id):
		return null
	shots += 1
	_cooldown = ARROW_COOLDOWN
	var ahead := camera.look_direction()
	var shot := Shot.make(Shot.Kind.ARROW, ahead * lerpf(ARROW_SPEED_MIN, ARROW_SPEED_MAX, pull), arrow_damage(tool, arrow, pull))
	shot.arrow = arrow
	_launch(shot, camera.eye_position() + ahead * 0.4 + Vector3(0.0, -0.05, 0.0))
	camera.kick(0.12)
	Sfx.play("flecha", -3.0)
	return shot


## A corda toda puxada dá o dano inteiro; antes disso, metade.
func arrow_damage(tool: ToolData, arrow: ToolData, pull: float) -> int:
	var full := tool.damage + arrow.damage + bonus
	return full if pull >= 1.0 else maxi(full / 2, 1)


# --- Cajados ------------------------------------------------------------------------

func cast(tool: ToolData) -> bool:
	if _cooldown > 0.0 or _cast_in >= 0.0:
		return false
	var cost := _cost(tool)
	if mana < cost:
		refused.emit("Sem mana: espere a barra azul encher.")
		Sfx.play("sem_mana", -6.0)
		_cooldown = 0.4
		_holding = false
		return false
	mana -= cost
	_cooldown = float(Magic.SPELLS[tool.spell]["cooldown"])
	_cast_in = CAST_DELAY
	_casting = tool
	held.swing()
	Sfx.play(String(Magic.SPELLS[tool.spell]["sound"]), -2.0)
	return true


## A magia sai da ponta do cajado, na direção da mira.
func fire_spell(tool: ToolData) -> void:
	_cast_in = -1.0
	var eye := camera.eye_position()
	var ahead := camera.look_direction()
	var tip := eye + ahead * 0.5
	if held.model != null and held.kind == ToolData.Kind.STAFF:
		tip = held.model.to_global(ToolModels.STAFF_TIP)
	var goal := Shot.first_wall(get_world_3d(), eye, eye + ahead * 40.0, Callable())
	if goal == Vector3.INF or goal.distance_to(eye) < 1.5:
		goal = eye + ahead * 40.0
	var way := (goal - tip).normalized()
	var power := tool.damage + bonus
	camera.kick(0.22)
	var glow := SpellFx.holder(self, tip, 0.5)
	SpellFx.flash(glow, SpellFx.Look.SPARK, Color(Magic.color_of(tool.spell), 0.8), 0.45, 0.16)
	SpellFx.light(glow, Magic.color_of(tool.spell), 1.1, 4.5, 0.3)
	match tool.spell:
		"gelo":
			for index in range(Magic.ICE_SHARDS):
				var turn := (float(index) - float(Magic.ICE_SHARDS - 1) * 0.5) * 0.09
				_launch(Shot.make(Shot.Kind.ICE, way.rotated(Vector3.UP, turn) * ICE_SPEED, power), tip)
		"trovao":
			_thunder(tip, eye, ahead, power)
		"lua":
			for index in range(Magic.MOONS):
				var side := float(index) - float(Magic.MOONS - 1) * 0.5
				var out := (way + camera.ground_right() * side * 0.9 + Vector3.UP * (0.55 - absf(side) * 0.3)).normalized()
				var moon := Shot.make(Shot.Kind.MOON, out * MOON_SPEED, power)
				moon.struck.connect(func(_target: Node3D) -> void: healed.emit(Magic.MOON_HEAL))
				_launch(moon, tip)
		_:
			_launch(Shot.make(Shot.Kind.FIRE, way * FIRE_SPEED, power), tip)


func _launch(shot: Shot, spot: Vector3) -> void:
	shot.shooter = shooter
	shot.solid = solid
	shot.position = to_local(spot)
	shot.struck.connect(func(target: Node3D) -> void: _on_struck(target))
	add_child(shot)


func _on_struck(target: Node3D) -> void:
	aim.mark_hit(not target.call("is_alive"))
	struck.emit(target)


## O raio cai em quem está mais perto da mira e pula para os vizinhos, cada vez
## mais fraco.
func _thunder(tip: Vector3, eye: Vector3, ahead: Vector3, power: int) -> void:
	var wall := Shot.first_wall(get_world_3d(), eye, eye + ahead * Magic.THUNDER_REACH, Callable())
	var first: Node3D = null
	var best := 0.955
	for target in Shot.living(get_tree()):
		var to := Shot.middle(target) - eye
		if not Shot.seen(target) or to.length() > Magic.THUNDER_REACH:
			continue
		# De perto, a mira perdoa mais.
		var closeness := to.normalized().dot(ahead) + 0.12 / maxf(to.length(), 1.0)
		if closeness > best and Shot.first_wall(get_world_3d(), eye, Shot.middle(target), Callable()) == Vector3.INF:
			best = closeness
			first = target
	if first == null:
		var spot := wall if wall != Vector3.INF else eye + ahead * Magic.THUNDER_REACH
		SpellFx.bolt(self, tip, spot, 0.06)
		SpellFx.thunder_hit(self, spot)
		return
	var struck_ones: Array[Node3D] = []
	var from := tip
	var next := first
	while next != null and struck_ones.size() < Magic.THUNDER_TARGETS:
		var spot := Shot.middle(next)
		SpellFx.bolt(self, from, spot, 0.07 if struck_ones.is_empty() else 0.045)
		SpellFx.thunder_hit(self, spot)
		if Shot.hurt(next, maxi(power - struck_ones.size(), 1), spot - from, from, 0.8):
			_on_struck(next)
		struck_ones.append(next)
		from = spot
		next = null
		var nearest := Magic.THUNDER_JUMP
		for target in Shot.living(get_tree()):
			var away := Shot.middle(target).distance_to(from)
			if not struck_ones.has(target) and Shot.seen(target) and away < nearest \
					and Shot.first_wall(get_world_3d(), from, Shot.middle(target), Callable()) == Vector3.INF:
				nearest = away
				next = target
