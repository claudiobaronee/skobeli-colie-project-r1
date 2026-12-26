class_name Shot
extends Node3D
## O que sai do arco e dos cajados: a flecha (voa em curva, finca e pode ser
## recolhida), a bola de fogo (explode), o estilhaço de gelo e a lua crescente
## (procura os inimigos). Acerta os da masmorra (SkeletonEnemy) e os bichos da
## floresta (WildAnimal), e para nas paredes. Quem atira é Ranged.

enum Kind { ARROW, FIRE, ICE, MOON }

const GRAVITY := 9.0
const MAX_FLIGHT := 90.0
## Quanto a flecha fincada espera, e de quão perto se recolhe.
const ARROW_REST := 40.0
const PICK_RANGE := 1.3
## Chance de a flecha que acertou alguém cair inteira no chão.
const ARROW_KEEPS := 0.5
## Uma flecha a esta distância assusta o bicho.
const NEAR_MISS := 2.6
const LIFETIME := {Kind.ARROW: 9.0, Kind.FIRE: 3.0, Kind.ICE: 1.4, Kind.MOON: 4.0}

## Acertou este (ele já levou o golpe).
signal struck(target: Node3D)

var kind := Kind.ARROW
var velocity := Vector3.ZERO
var damage := 1
var knock := 0.6
## A flecha (ToolData), que diz se queima ou atravessa e volta para a mochila.
var arrow: ToolData
## Quem atirou: recolhe a flecha.
var shooter: Node3D
## Diz se um ponto está dentro da rocha (a masmorra).
var solid: Callable

var _from := Vector3.ZERO
var _age := 0.0
var _stuck := false
var _hit: Array[Node3D] = []
var _quarry: Node3D
var _spin: Node3D


static func make(p_kind: Kind, p_velocity: Vector3, p_damage: int) -> Shot:
	var shot := Shot.new()
	shot.name = "Shot"
	shot.kind = p_kind
	shot.velocity = p_velocity
	shot.damage = p_damage
	return shot


func _ready() -> void:
	_from = global_position
	match kind:
		Kind.ARROW:
			var burning := arrow != null and arrow.burns
			add_child(WildModels.arrow(arrow))
			if burning:
				var tip := Node3D.new()
				tip.position.z = -0.34
				add_child(tip)
				SpellFx.flames(tip, Vector3.ZERO, 0.03, 0.2, 18)
				SpellFx.light(tip, Color("ff8a2a"), 1.6, 4.0, 0.0)
				add_child(Ribbon.new(Color(1.0, 0.35, 0.06, 0.8), 0.16, 0.2))
			else:
				var silver := arrow != null and arrow.pierces
				add_child(Ribbon.new(Color(0.4, 0.6, 1.4, 0.9) if silver else Color(1.0, 1.0, 1.0, 0.3), 0.1 if silver else 0.035, 0.16))
		Kind.FIRE:
			_spin = Node3D.new()
			add_child(_spin)
			_spin.add_child(SpellFx.orb(0.15, Color(1.0, 0.72, 0.18), Color(1.0, 0.3, 0.03), 1.15, 0.2))
			_grow()
			SpellFx.flames(self, Vector3.ZERO, 0.12, 0.42, 34)
			SpellFx.particles(self, {"look": SpellFx.Look.SPARK, "amount": 18, "life": 0.7, "size": 0.1, "radius": 0.12, "speed": [0.3, 1.4], "gravity": Vector3(0.0, -2.5, 0.0),
				"colors": [Color(1.6, 0.9, 0.3), Color(1.0, 0.2, 0.03, 0.0)]})
			SpellFx.light(self, Color("ff7a1e"), 1.7, 6.0, 0.0)
			add_child(Ribbon.new(Color(1.0, 0.2, 0.02, 0.8), 0.42, 0.24))
		Kind.ICE:
			add_child(LowPoly.model("Shard", "estilhaco", _build_shard))
			for piece in find_children("*", "MeshInstance3D", true, false):
				(piece as MeshInstance3D).material_override = _ice_material()
			SpellFx.particles(self, {"amount": 14, "life": 0.45, "size": 0.16, "radius": 0.04, "speed": [0.05, 0.4], "colors": SpellFx.ICE})
			SpellFx.light(self, Color("6fc8ff"), 0.6, 3.5, 0.0)
			add_child(Ribbon.new(Color(0.25, 0.7, 1.2, 0.9), 0.16, 0.18))
		Kind.MOON:
			_spin = LowPoly.model("Moon", "lua", _build_moon)
			for piece in _spin.find_children("*", "MeshInstance3D", true, false):
				(piece as MeshInstance3D).material_override = _moon_material()
			add_child(_spin)
			var halo := Node3D.new()
			add_child(halo)
			SpellFx.particles(halo, {"look": SpellFx.Look.SPARK, "amount": 16, "life": 0.7, "size": 0.12, "radius": 0.12, "speed": [0.05, 0.5], "colors": SpellFx.MOON})
			SpellFx.light(self, Color("a48cff"), 0.8, 4.5, 0.0)
			add_child(Ribbon.new(Color(0.5, 0.3, 1.2, 0.9), 0.24, 0.4))
			_grow()
	_aim()


## Nasce pequena na ponta do cajado e cresce.
func _grow() -> void:
	_spin.create_tween().tween_property(_spin, "scale", Vector3.ONE, 0.28).from(Vector3.ONE * 0.25)


func _physics_process(delta: float) -> void:
	_age += delta
	if _stuck:
		_wait_on_ground()
		return
	if _age > float(LIFETIME[kind]) or global_position.distance_to(_from) > MAX_FLIGHT:
		if kind != Kind.ARROW:
			_burst(global_position)
		queue_free()
		return
	fly(delta)


## Um passo do voo, olhando tudo o que há no caminho.
func fly(delta: float) -> void:
	if _stuck or is_queued_for_deletion():
		return
	if kind == Kind.MOON:
		_steer(delta)
	elif kind == Kind.ARROW:
		velocity.y -= GRAVITY * delta
	var before := global_position
	var after := before + velocity * delta
	var wall := first_wall(get_world_3d(), before, after, solid)
	if wall != Vector3.INF:
		after = wall
	# Dos que estão no caminho, o mais perto de onde ele vem.
	var found: Node3D = null
	var nearest := INF
	for target in living(get_tree()):
		if _hit.has(target):
			continue
		var gap := gap_to(target, before, after)
		var away := before.distance_to(middle(target))
		if gap <= 0.0 and away < nearest:
			nearest = away
			found = target
		elif gap < NEAR_MISS and target is WildAnimal:
			(target as WildAnimal).scare(_from)
	if found != null:
		_strike(found, before)
		if is_queued_for_deletion():
			return
	if wall != Vector3.INF or after.y <= 0.02:
		if after.y < 0.02:
			after = before.lerp(after, clampf(before.y / maxf(before.y - after.y, 0.001), 0.0, 1.0))
		_land(after)
		return
	global_position = after
	if _spin != null:
		_spin.rotate_object_local(Vector3.UP if kind == Kind.MOON else Vector3.RIGHT, delta * 11.0)
	_aim()


func _strike(target: Node3D, from: Vector3) -> void:
	_hit.append(target)
	match kind:
		Kind.FIRE:
			_burst(from.lerp(middle(target), 0.6), target)
			queue_free()
			return
		Kind.ARROW:
			if not hurt(target, damage, velocity, _from, knock):
				# Esquivou: a flecha passa direto.
				return
			if arrow != null and arrow.burns:
				ignite(target)
			struck.emit(target)
			if arrow != null and arrow.pierces:
				return
			if arrow != null and not arrow.burns and randf() < ARROW_KEEPS:
				_drop(target.global_position)
				return
		_:
			if not hurt(target, damage, velocity, _from, knock):
				return
			if kind == Kind.ICE and target is SkeletonEnemy:
				(target as SkeletonEnemy).chill(Magic.CHILL_TIME)
			struck.emit(target)
			_burst(middle(target))
	queue_free()


## Bateu na parede ou no chão.
func _land(spot: Vector3) -> void:
	global_position = spot
	if kind != Kind.ARROW:
		_burst(spot)
		queue_free()
		return
	_stuck = true
	_age = 0.0
	Sfx.play_at("flecha_fincada", spot, -4.0)


## A flecha caiu inteira no chão, deitada.
func _drop(spot: Vector3) -> void:
	_stuck = true
	_age = 0.0
	global_position = Vector3(spot.x, 0.05, spot.z)
	rotation = Vector3(0.0, randf() * TAU, 0.0)


func _wait_on_ground() -> void:
	if _age > ARROW_REST:
		queue_free()
		return
	if arrow == null or arrow.burns or _age < 0.3 or not is_instance_valid(shooter):
		return
	var to := shooter.global_position - global_position
	if Vector2(to.x, to.z).length() < PICK_RANGE:
		GameState.add_tool(arrow.id)
		Sfx.play("item", -8.0)
		queue_free()


## O estouro da magia; o fogo pega todos em volta (`direct` leva o dano todo).
func _burst(spot: Vector3, direct: Node3D = null) -> void:
	match kind:
		Kind.FIRE:
			SpellFx.explosion(get_parent(), spot, Magic.FIRE_RADIUS)
			Sfx.play_at("explosao", spot, 4.0)
			for target in living(get_tree()):
				if target != direct and gap_to(target, spot, spot) > Magic.FIRE_RADIUS:
					continue
				var out := middle(target) - spot
				if target != direct and first_wall(get_world_3d(), spot, middle(target), Callable()) != Vector3.INF:
					continue
				if hurt(target, damage if target == direct else maxi(damage - 1, 1), out, spot, 1.3):
					ignite(target)
					struck.emit(target)
		Kind.ICE:
			SpellFx.ice_burst(get_parent(), spot)
			Sfx.play_at("gelo_quebra", spot, -2.0)
		Kind.MOON:
			SpellFx.moon_burst(get_parent(), spot)
			Sfx.play_at("lua_acerta", spot, -2.0)


## A lua curva para o inimigo mais perto à vista.
func _steer(delta: float) -> void:
	if not is_instance_valid(_quarry) or not _quarry.call("is_alive") or _hit.has(_quarry):
		_quarry = null
		var nearest := Magic.MOON_SIGHT
		for target in living(get_tree()):
			if not seen(target) or _hit.has(target):
				continue
			var away := middle(target).distance_to(global_position)
			if away < nearest and first_wall(get_world_3d(), global_position, middle(target), Callable()) == Vector3.INF:
				nearest = away
				_quarry = target
	if _quarry == null or _age < 0.22:
		return
	var wanted := (middle(_quarry) - global_position).normalized() * velocity.length()
	velocity = velocity.lerp(wanted, 1.0 - exp(-7.0 * delta)).normalized() * velocity.length()


func _aim() -> void:
	if velocity.length() > 0.1:
		look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.RIGHT)


# --- Alvos ------------------------------------------------------------------------

## Tudo que se pode acertar agora.
static func living(tree: SceneTree) -> Array[Node3D]:
	var list: Array[Node3D] = []
	for group: String in [SkeletonEnemy.GROUP, WildAnimal.GROUP]:
		for node in tree.get_nodes_in_group(group):
			if not node.is_queued_for_deletion() and bool(node.call("is_alive")):
				list.append(node as Node3D)
	return list


## Quem está invisível não atrai raio nem lua.
static func seen(target: Node3D) -> bool:
	return not (target is SkeletonEnemy and (target as SkeletonEnemy).invisible)


static func middle(target: Node3D) -> Vector3:
	if target is WildAnimal:
		return (target as WildAnimal).center()
	return target.global_position + Vector3(0.0, (target as SkeletonEnemy).body_height * 0.55, 0.0)


## A distância do trecho `from`-`to` ao corpo do alvo (negativa se o toca).
static func gap_to(target: Node3D, from: Vector3, to: Vector3) -> float:
	if target is WildAnimal:
		var center := (target as WildAnimal).center()
		return Geometry3D.get_closest_point_to_segment(center, from, to).distance_to(center) - float((target as WildAnimal).stats()["radius"])
	var enemy := target as SkeletonEnemy
	var foot := enemy.global_position + Vector3(0.0, 0.15, 0.0)
	var head := enemy.global_position + Vector3(0.0, enemy.body_height, 0.0)
	var near := Geometry3D.get_closest_points_between_segments(from, to, foot, head)
	return near[0].distance_to(near[1]) - enemy.body_radius - 0.12


## Tira vida do alvo. Devolve false se ele escapou.
static func hurt(target: Node3D, amount: int, direction: Vector3, from: Vector3, p_knock: float) -> bool:
	if target is WildAnimal:
		(target as WildAnimal).hit(amount, from)
		return true
	var flat := Vector3(direction.x, 0.0, direction.z)
	return (target as SkeletonEnemy).take_hit(amount, flat.normalized() if flat.length() > 0.01 else Vector3.ZERO, p_knock)


static func ignite(target: Node3D) -> void:
	if target is SkeletonEnemy:
		(target as SkeletonEnemy).ignite(Magic.BURN_TICKS)


## Onde o trecho bate numa parede (ou na rocha), ou Vector3.INF.
static func first_wall(world: World3D, from: Vector3, to: Vector3, p_solid: Callable) -> Vector3:
	if from.is_equal_approx(to):
		return Vector3.INF
	var result := world.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, DungeonTavern.WALL_LAYER))
	if not result.is_empty():
		return result["position"]
	if p_solid.is_valid() and bool(p_solid.call(to)):
		return to
	return Vector3.INF


# --- Modelos ------------------------------------------------------------------------

static func _build_shard(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	LowPoly.tube(matte, rng, [Vector3(0, 0, 0.2), Vector3(0, 0, 0.05), Vector3(0, 0, -0.26)], [0.006, 0.05, 0.002], Color.WHITE, 0.1)
	for turn: float in [0.6, 2.7, 4.6]:
		var out := Vector3(cos(turn), sin(turn), 0.0)
		LowPoly.tube(matte, rng, [Vector3(0, 0, 0.1) + out * 0.02, out * 0.075 + Vector3(0, 0, -0.04)], [0.022, 0.002], Color.WHITE, 0.1)


## Uma lua crescente em pé, no plano xy.
static func _build_moon(_metal: SurfaceTool, matte: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var points: Array[Vector3] = []
	var radii: Array[float] = []
	for index in range(13):
		var t := float(index) / 12.0
		var turn := lerpf(-2.25, 2.25, t)
		points.append(Vector3(cos(turn) * 0.15, sin(turn) * 0.15, 0.0))
		radii.append(0.004 + 0.046 * sin(t * PI))
	LowPoly.tube(matte, rng, points, radii, Color.WHITE, 0.06)


static func _ice_material() -> StandardMaterial3D:
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color("d6f3ff")
	ice.roughness = 0.1
	ice.emission_enabled = true
	ice.emission = Color("4fb4f0")
	ice.emission_energy_multiplier = 0.8
	return ice


static func _moon_material() -> StandardMaterial3D:
	var moon := StandardMaterial3D.new()
	moon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon.albedo_color = Color(0.95, 0.85, 1.35)
	return moon
