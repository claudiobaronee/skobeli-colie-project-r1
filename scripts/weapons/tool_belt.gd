class_name ToolBelt
extends Node3D
## O que o garçom tem na mão fora da masmorra: a barra de 1 a 9 (a mesma de lá,
## GameState.hotbar), que aparece antes de abrir o salão. Quem escolhe é o
## jogador, com 1 a 9 ou a rodinha; apertar de novo o mesmo número guarda. O
## clique golpeia, puxa o arco ou lança a magia (Ranged). O que o golpe acerta
## quem sabe é a floresta (Wilds), que ouve `landed`.

## O golpe chegou (no meio do movimento).
signal landed(tool: ToolData)

var player: CharacterBody3D
var camera: FollowCamera
var hud: Hud
var hands: WaiterHands
var held: HeldItem
var aim: AimHud
var ranged: Ranged
## O que está na mão (null: mãos livres).
var tool: ToolData
## A barra está à vista.
var active := false
## As teclas e o clique valem agora (não com um painel aberto).
var usable := false
## Quem usa o clique antes do golpe (a pesca); devolve true se usou.
var take_click: Callable
## Algo (a linha na água) não deixa trocar de ferramenta agora.
var locked: Callable

var _cooldown := 0.0
var _land_in := -1.0
var _holding := false
## O golpe apertado um pouco cedo demais.
var _buffer := InputBuffer.new()


func _init(p_player: CharacterBody3D, p_camera: FollowCamera, p_hud: Hud, p_hands: WaiterHands) -> void:
	name = "ToolBelt"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player = p_player
	camera = p_camera
	hud = p_hud
	hands = p_hands
	held = HeldItem.new()
	held.camera = camera
	camera.hand_anchor(0).add_child(held)
	aim = AimHud.new()
	add_child(aim)
	ranged = Ranged.new(camera, held, aim, player)
	add_child(ranged)
	ranged.refused.connect(_say)


func update(delta: float, p_active: bool, p_usable := true) -> void:
	usable = p_active and p_usable
	if active != p_active:
		active = p_active
		_holding = false
		_land_in = -1.0
		if hud != null:
			hud.show_hotbar(active)
	refresh()
	_cooldown = maxf(_cooldown - delta, 0.0)
	if not Input.is_action_pressed("attack") or not usable:
		_holding = false
	if _land_in >= 0.0:
		_land_in -= delta
		if _land_in < 0.0:
			landed.emit(tool)
			# Ninguém disse o que acertou: foi no ar.
			held.impact("")
	elif active and _holding:
		swing()
	elif usable and _buffer.wants(&"attack"):
		swing()
	_buffer.update(delta)
	ranged.bonus = int(GameState.armor_stats()["damage"])
	ranged.update(delta, tool if usable else null)
	if hud != null and active:
		hud.hotbar.refresh(GameState.hand_slot if tool != null else -1)
		hud.hotbar.set_mana(ranged.mana / Magic.MAX_MANA if tool != null and tool.kind == ToolData.Kind.STAFF else -1.0)


## A mão mostra o que está no espaço escolhido da barra.
func refresh() -> void:
	var wanted := GameState.hotbar_tool(GameState.hand_slot) if active and GameState.hand_slot >= 0 else null
	if wanted == tool:
		return
	tool = wanted
	_land_in = -1.0
	_holding = false
	_buffer.clear()
	held.set_tool(tool)
	if hands != null:
		hands.show_hand(0, tool == null)
		hands.show_hand(1, not held.uses_left())


## Põe na mão o que está no espaço `slot`; o mesmo de novo guarda.
func select_slot(slot: int) -> void:
	if locked.is_valid() and bool(locked.call()):
		return
	GameState.hand_slot = -1 if slot == GameState.hand_slot else slot
	refresh()
	if tool != null and hud != null:
		hud.hotbar.show_name(tool.name)


func _unhandled_input(event: InputEvent) -> void:
	if not usable:
		return
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := -1 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		select_slot(posmod(maxi(GameState.hand_slot, 0) + step, GameState.HOTBAR_SIZE) if GameState.hand_slot >= 0 else (0 if step > 0 else GameState.HOTBAR_SIZE - 1))
		return
	for index in range(GameState.HOTBAR_SIZE):
		if event.is_action_pressed("hotbar_%d" % (index + 1)):
			select_slot(index)
			return
	if event.is_action_pressed("next_arrow"):
		GameState.next_arrow()
	elif event.is_action_pressed("attack"):
		# O clique que prende o mouse na janela não conta.
		if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		_click()
	elif event.is_action_released("attack"):
		ranged.release(tool)


func _click() -> void:
	if take_click.is_valid() and bool(take_click.call()):
		return
	if tool == null:
		return
	if tool.is_ranged():
		ranged.press(tool)
	elif tool.kind == ToolData.Kind.TORCH:
		_say("Guarde as tochas para a masmorra: lá elas iluminam o túnel.")
	elif tool.kind != ToolData.Kind.ROD:
		_holding = true
		if not swing():
			_buffer.press(&"attack")


## Um golpe com o que está na mão. Devolve false se ainda não dá.
func swing() -> bool:
	if tool == null or tool.is_ranged() or _cooldown > 0.0 or _land_in >= 0.0:
		return false
	_buffer.clear()
	_cooldown = tool.swing_time()
	_land_in = tool.hit_delay()
	held.swing()
	Sfx.play("golpe", -6.0, 0.8 if tool.kind in [ToolData.Kind.AXE, ToolData.Kind.CLUB] else 1.0, 0.1)
	return true


## Parado: nem golpe no meio nem recarga.
func is_ready() -> bool:
	return _cooldown <= 0.0 and _land_in < 0.0


func _say(text: String) -> void:
	if hud != null:
		hud.flash(text)
