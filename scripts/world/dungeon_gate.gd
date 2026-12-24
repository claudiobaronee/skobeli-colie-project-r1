class_name DungeonGate
extends Node3D
## O portal da masmorra, na encosta do morro da borda oeste: um arco de pedra
## talhada com uma caveira na pedra do meio, uma grade de ferro levantada,
## duas pilastras com tochas e uma escadaria que desce por um túnel de pedra
## até uma luz fria lá embaixo. Em volta, um paredão de rocha inteiriço, com
## trepadeiras, cogumelos e ossos. A frente olha para +x (a taverna) e a
## origem fica no chão, no meio do vão.

## O vão: meia largura e a altura em que o arco começa (o alto dele fica em
## SPRING + HALF_WIDTH).
const HALF_WIDTH := 1.2
const SPRING := 1.5
## Largura do anel de pedras do arco.
const RING := 0.55
## A escada: quantos degraus, e o fundo e a altura de cada um. O buraco no
## chão do vilarejo (Village._build_ground) tem que caber a escada toda.
const STEPS := 10
const STEP_DEPTH := 0.5
const STEP_HEIGHT := 0.25
## Onde a escada começa (x).
const STAIR_START := -0.5

const GLOW_COLOR := Color("5fc4e8")
## O paredão de rocha visto de lado: (x, y), do pé até sumir dentro do morro.
const CLIFF_PROFILE: Array[Vector2] = [
	Vector2(0.15, -0.4), Vector2(0.1, 1.2), Vector2(0.0, 2.6), Vector2(-0.15, 3.5), Vector2(-0.6, 4.3),
	Vector2(-1.4, 4.9), Vector2(-2.6, 5.2), Vector2(-4.2, 5.3), Vector2(-6.0, 5.2),
]
const CLIFF_HALF_WIDTH := 5.4

var _rng := RandomNumberGenerator.new()
var _bumps := CaveDressing.noise(61, 0.32)
## Pedra talhada em três tons, para os blocos não saírem todos iguais.
var _stones: Array[StandardMaterial3D] = []


func _init() -> void:
	name = "DungeonCave"


func _ready() -> void:
	_rng.seed = 23
	for color in [Color("8d877f"), Color("7c766f"), Color("9a9287")]:
		_stones.append(_stone_material(color))
	_build_cliff()
	_build_portal()
	_build_skull()
	_build_portcullis()
	_build_tunnel()
	_build_dressing()


## Pedra talhada: cor lisa com o relevo da rocha e a sujeira das outras peças.
func _stone_material(color: Color) -> StandardMaterial3D:
	var material := Weathering.worn(CaveDressing.plain(color, 0.95))
	material.normal_enabled = true
	material.normal_texture = VillageKit.texture("rock_face_03_nor_gl")
	material.normal_scale = 0.8
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.7
	# Manchas largas, senão a pedra fica malhada.
	material.uv2_scale = Vector3.ONE * 0.11
	return material


# --- O paredão ---------------------------------------------------------------------

## O paredão: uma malha só, com o buraco do arco, que sobe reta, vira para
## trás e entra no morro. Dos lados fica mais baixo e recua.
func _build_cliff() -> void:
	var columns := 48
	var rows := 40
	var point := func(column: int, row: int) -> Vector3:
		return _cliff_point(lerpf(-CLIFF_HALF_WIDTH, CLIFF_HALF_WIDTH, float(column) / columns), float(row) / rows)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for column in range(columns):
		for row in range(rows):
			var a: Vector3 = point.call(column, row)
			var b: Vector3 = point.call(column + 1, row)
			var c: Vector3 = point.call(column + 1, row + 1)
			var d: Vector3 = point.call(column, row + 1)
			var middle := (a + b + c + d) * 0.25
			if middle.x > -1.5 and _inside_arch(middle.z, middle.y, 0.28):
				continue
			for p: Vector3 in [a, b, c, a, c, d]:
				surface.add_vertex(p)
	surface.index()
	surface.generate_normals()
	var cliff := _mesh(surface.commit(), Vector3.ZERO, VillageKit.rock_material(1.0, Color("c8bcb0")))
	cliff.name = "Cliff"


## O paredão na posição `z`, de 0 (o pé) a 1 (dentro do morro).
func _cliff_point(z: float, amount: float) -> Vector3:
	var along := amount * (CLIFF_PROFILE.size() - 1)
	var index := mini(int(along), CLIFF_PROFILE.size() - 2)
	var profile := CLIFF_PROFILE[index].cubic_interpolate(CLIFF_PROFILE[index + 1],
		CLIFF_PROFILE[maxi(index - 1, 0)], CLIFF_PROFILE[mini(index + 2, CLIFF_PROFILE.size() - 1)], along - index)
	var side := smoothstep(2.6, CLIFF_HALF_WIDTH, absf(z))
	# Perto do arco a rocha fica lisa, para o anel de pedras tapar a borda.
	var rough := smoothstep(1.5, 2.6, Vector2(z, maxf(profile.y - SPRING, 0.0)).length())
	var push := _bumps.get_noise_3d(profile.x, profile.y, z) * 1.1 * rough
	var bulge := 0.35 * smoothstep(2.3, 3.2, absf(z)) * (1.0 - smoothstep(1.0, 3.5, profile.y))
	return Vector3(
		minf(profile.x + push + bulge, 0.5) - side * side * 3.2,
		profile.y * lerpf(1.0, 0.55, side) + push * 0.5 * smoothstep(2.5, 4.0, profile.y),
		z
	)


## O ponto (z, y) está dentro do vão, alargado em `margin`?
func _inside_arch(z: float, y: float, margin: float) -> bool:
	var radius := HALF_WIDTH + margin
	if y <= SPRING:
		return absf(z) < radius
	return Vector2(z, y - SPRING).length() < radius


# --- O portal ----------------------------------------------------------------------

func _build_portal() -> void:
	# Os pés do arco: blocos empilhados dos dois lados, um mais largo que o outro.
	for side: float in [-1.0, 1.0]:
		var y := -0.1
		for i in range(4):
			var top := y + (SPRING + 0.1) / 4.0
			var outer := HALF_WIDTH + RING + (0.08 if i % 2 == 0 else -0.06)
			_block(_rect(side * HALF_WIDTH, side * outer, y, top), -0.6, 0.3 + _rng.randf_range(-0.03, 0.04))
			y = top
		_build_pilaster(side)
	_build_arch(HALF_WIDTH, HALF_WIDTH + RING, 11, -0.6, 0.3, Vector3.ZERO, true)
	# A soleira, por cima da borda do buraco da escada.
	_block(_rect(-HALF_WIDTH - 0.3, HALF_WIDTH + 0.3, -0.3, 0.05), STAIR_START, 0.42)


## Um arco de pedras em cunha, do lado direito ao esquerdo. Com `keystone`, a
## pedra do meio é mais alta e sai mais para a frente.
func _build_arch(inner: float, outer: float, count: int, back: float, front: float, offset: Vector3, keystone: bool) -> void:
	for i in range(count):
		var from := PI * float(i) / count
		var to := PI * float(i + 1) / count
		var is_key := keystone and i == count / 2
		var far := outer + (0.2 if is_key else _rng.randf_range(-0.04, 0.05))
		var polygon := PackedVector2Array()
		for corner: Vector2 in [Vector2(inner, from), Vector2(far, from), Vector2(far, (from + to) * 0.5), Vector2(far, to), Vector2(inner, to), Vector2(inner, (from + to) * 0.5)]:
			polygon.append(Vector2(cos(corner.y) * corner.x, SPRING + sin(corner.y) * corner.x))
		_block(polygon, back, front + (0.14 if is_key else _rng.randf_range(-0.03, 0.04)), offset)


## Uma pilastra ao lado do arco, com base, capitel, a tocha e a colisão.
func _build_pilaster(side: float) -> void:
	var inner := HALF_WIDTH + RING + 0.1
	var width := 0.62
	_block(_rect(side * (inner - 0.06), side * (inner + width + 0.08), -0.2, 0.3), -0.6, 0.56)
	var y := 0.3
	for i in range(4):
		var top := y + 0.56
		_block(_rect(side * inner, side * (inner + width), y, top), -0.6, 0.44 + _rng.randf_range(-0.03, 0.03))
		y = top
	_block(_rect(side * (inner - 0.08), side * (inner + width + 0.1), y, y + 0.2), -0.6, 0.6)
	_block(_rect(side * (inner + 0.06), side * (inner + width - 0.06), y + 0.2, y + 0.42), -0.5, 0.42)
	var middle := side * (inner + width * 0.5)
	var torch := DungeonTavern._load("torch_mounted")
	torch.position = Vector3(0.44, 1.6, middle)
	torch.rotation.y = PI * 0.5
	torch.scale = Vector3.ONE * 0.75
	add_child(torch)
	Weathering.apply(torch)
	_build_flame(Vector3(0.74, 2.08, middle))
	CaveDressing.embers(self, Vector3(0.74, 2.3, middle), 8)
	var light := OmniLight3D.new()
	light.position = Vector3(1.5, 2.2, middle)
	light.light_color = DungeonTavern.TORCH_COLOR
	light.light_energy = 2.4
	light.omni_range = 7.0
	light.omni_attenuation = 1.1
	add_child(light)
	LightFlicker.add(light, 0.14)
	var body := StaticBody3D.new()
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.position = Vector3(-0.05, 1.5, side * (HALF_WIDTH + (inner + width - HALF_WIDTH) * 0.5))
	add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 3.0, inner + width - HALF_WIDTH)
	shape.shape = box
	body.add_child(shape)


## A chama da tocha: gotas de fogo que sobem encolhendo, do amarelo ao
## vermelho.
func _build_flame(spot: Vector3) -> void:
	var flame := CPUParticles3D.new()
	flame.name = "Flame"
	flame.position = spot
	flame.amount = 14
	flame.lifetime = 0.55
	flame.preprocess = 1.0
	flame.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	flame.emission_sphere_radius = 0.045
	flame.direction = Vector3.UP
	flame.spread = 8.0
	flame.gravity = Vector3.ZERO
	flame.initial_velocity_min = 0.45
	flame.initial_velocity_max = 0.8
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.7))
	shrink.add_point(Vector2(0.2, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	flame.scale_amount_curve = shrink
	var heat := Gradient.new()
	heat.set_color(0, Color(1.1, 0.4, 0.03))
	heat.set_color(1, Color(0.55, 0.03, 0.0))
	heat.add_point(0.45, Color(1.0, 0.17, 0.01))
	flame.color_ramp = heat
	var drop := SphereMesh.new()
	drop.radius = 0.09
	drop.height = 0.24
	drop.radial_segments = 8
	drop.rings = 5
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	drop.material = material
	flame.mesh = drop
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)


## A caveira presa na pedra do meio do arco (a cabeça do esqueleto KayKit), com a luz fria nos olhos.
func _build_skull() -> void:
	var source := (load("res://assets/kaykit_skeletons/Skeleton_Minion.glb") as PackedScene).instantiate()
	var skull := Node3D.new()
	skull.name = "Skull"
	skull.position = Vector3(0.56, SPRING + HALF_WIDTH + 0.4, 0.0)
	skull.rotation = Vector3(0.0, PI * 0.5, 0.0)
	skull.scale = Vector3.ONE * 0.8
	add_child(skull)
	var eyes := CaveDressing.plain(GLOW_COLOR, 0.5)
	eyes.emission_enabled = true
	eyes.emission = GLOW_COLOR
	eyes.emission_energy_multiplier = 1.1
	for part: String in ["Head", "Jaw", "Eyes"]:
		var original := source.find_child("Skeleton_Minion_" + part, true, false) as MeshInstance3D
		if original == null:
			push_error("Skull part not found: " + part)
			continue
		var piece := MeshInstance3D.new()
		piece.mesh = original.mesh
		if part == "Eyes":
			piece.material_override = eyes
		# As malhas estão na altura da cabeça do boneco: desce para a origem.
		piece.position = Vector3(0.0, -1.65, 0.0)
		skull.add_child(piece)
	source.free()


## A grade de ferro levantada: só as pontas aparecem no alto do vão.
func _build_portcullis() -> void:
	var iron := CaveDressing.plain(Color("1f1d1d"), 0.5, 0.3)
	var x := -0.35
	for i in range(9):
		var z := lerpf(-1.04, 1.04, float(i) / 8.0)
		var top := SPRING + sqrt(HALF_WIDTH * HALF_WIDTH - z * z) + 0.1
		var bottom := 1.9
		var bar := CylinderMesh.new()
		bar.top_radius = 0.032
		bar.bottom_radius = 0.032
		bar.height = maxf(top - bottom, 0.05)
		bar.radial_segments = 8
		_mesh(bar, Vector3(x, (top + bottom) * 0.5, z), iron)
		var tip := CylinderMesh.new()
		tip.top_radius = 0.045
		tip.bottom_radius = 0.0
		tip.height = 0.17
		tip.radial_segments = 4
		_mesh(tip, Vector3(x, bottom - 0.085, z), iron)
	for bar_spec: Vector2 in [Vector2(2.08, 1.06), Vector2(2.4, 0.8)]:
		var beam := BoxMesh.new()
		beam.size = Vector3(0.05, 0.07, bar_spec.y * 2.0)
		_mesh(beam, Vector3(x + 0.02, bar_spec.x, 0.0), iron)


# --- A escadaria -------------------------------------------------------------------

func _build_tunnel() -> void:
	var length := STEPS * STEP_DEPTH
	var fall := STEPS * STEP_HEIGHT
	var wall := VillageKit.surface_material("brick", Color("7f8790"))
	# As paredes e a abóbada: o contorno do vão descendo junto com a escada.
	var outline := PackedVector2Array([Vector2(HALF_WIDTH, -0.6)])
	for i in range(13):
		var angle := PI * float(i) / 12.0
		outline.append(Vector2(cos(angle) * HALF_WIDTH, SPRING + sin(angle) * HALF_WIDTH))
	outline.append(Vector2(-HALF_WIDTH, -0.6))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var near := Vector3(STAIR_START, 0.0, 0.0)
	var far := Vector3(STAIR_START - length, -fall, 0.0)
	for i in range(outline.size() - 1):
		var a := Vector3(0.0, outline[i].y, outline[i].x)
		var b := Vector3(0.0, outline[i + 1].y, outline[i + 1].x)
		var inward := Vector3(0.0, 1.0, 0.0) - (a + b) * 0.5
		_quad(surface, near + a, near + b, far + b, far + a, inward)
	# O fundo, onde a escada vira.
	_quad(surface, far + Vector3(0.0, -0.6, -HALF_WIDTH), far + Vector3(0.0, -0.6, HALF_WIDTH),
		far + Vector3(0.0, 2.9, HALF_WIDTH), far + Vector3(0.0, 2.9, -HALF_WIDTH), Vector3.RIGHT)
	surface.generate_tangents()
	_mesh(surface.commit(), Vector3.ZERO, wall).name = "Tunnel"
	for i in range(STEPS):
		var top := -STEP_HEIGHT * float(i + 1)
		var front := STAIR_START - STEP_DEPTH * float(i)
		var step := BoxMesh.new()
		step.size = Vector3(STEP_DEPTH + 0.04, 0.4, HALF_WIDTH * 2.0)
		_mesh(step, Vector3(front - STEP_DEPTH * 0.5, top - 0.2, 0.0), _stones[i % 3])
	# Uma costela de pedra no meio do túnel dá a medida da descida.
	for i: int in [3, 7]:
		for side: float in [-1.0, 1.0]:
			_block(_rect(side * (HALF_WIDTH - 0.16), side * (HALF_WIDTH + 0.1), -0.6, SPRING), -0.16, 0.16, Vector3(STAIR_START - STEP_DEPTH * i, -STEP_HEIGHT * i, 0.0))
		_build_arch(HALF_WIDTH - 0.16, HALF_WIDTH + 0.1, 9, -0.16, 0.16, Vector3(STAIR_START - STEP_DEPTH * i, -STEP_HEIGHT * i, 0.0), false)
	# A luz fria que vem de baixo.
	var glow := OmniLight3D.new()
	glow.position = far + Vector3(0.9, 0.9, -0.5)
	glow.light_color = GLOW_COLOR
	glow.light_energy = 2.2
	glow.omni_range = 4.5
	add_child(glow)
	LightFlicker.add(glow, 0.12)
	# A névoa que sobe pela escada (só no Forward+; nos outros é ignorada).
	var mist := FogVolume.new()
	mist.size = Vector3(length, 2.4, HALF_WIDTH * 2.0)
	mist.position = Vector3(STAIR_START - length * 0.5, -fall * 0.5, 0.0)
	var mist_material := FogMaterial.new()
	mist_material.density = 0.25
	mist_material.albedo = Color("9fd0e0")
	mist_material.edge_fade = 0.4
	mist.material = mist_material
	add_child(mist)


# --- Enfeites ----------------------------------------------------------------------

func _build_dressing() -> void:
	# Trepadeiras caindo da rocha por cima do arco e das pilastras.
	# [modelo, z, altura no paredão (0 a 1), tamanho]
	for vine: Array in [["Prop_Vine1", 2.35, 0.46, 0.8], ["Prop_Vine2", -1.9, 0.46, 0.8], ["Prop_Vine4", 1.05, 0.44, 0.7]]:
		var top := _cliff_point(vine[1], vine[2])
		var low := _cliff_point(vine[1], vine[2] - 0.16)
		var model := VillageKit.place(self, VillageKit.village(vine[0]), top + Vector3(0.24, 0.0, 0.0), PI * 0.5, vine[3])
		# Deita junto com a rocha.
		model.rotation.x = -clampf(atan2(low.x - top.x, top.y - low.y), 0.0, 0.7)
	# Lajes gastas no caminho, na frente da soleira.
	for slab: Array in [["RockPath_Round_Wide", Vector3(1.35, -0.055, 0.1), 0.3, 0.75], ["RockPath_Round_Small_1", Vector3(2.4, -0.055, -0.7), 1.2, 0.8],
			["RockPath_Round_Small_2", Vector3(2.7, -0.055, 0.6), 2.4, 0.8], ["RockPath_Round_Small_3", Vector3(3.8, -0.055, 0.0), 0.5, 0.75]]:
		var model := VillageKit.place(self, VillageKit.nature(slab[0]), slab[1], slab[2], slab[3])
		VillageKit.override(model, _stones[1])
	CaveDressing.glow_mushrooms(self, Vector3(0.8, 0.0, 1.95), _rng, true)
	CaveDressing.glow_mushrooms(self, Vector3(0.85, 0.0, -2.45), _rng, false)
	CaveDressing.bones(self, Vector3(0.95, 0.02, -1.75), 0.6, _rng)
	for spot: Array in [[Vector3(0.95, 0.0, 2.55), 0.26], [Vector3(1.0, 0.0, -2.7), 0.22]]:
		VillageKit.place(self, VillageKit.nature("Fern_1"), spot[0], _rng.randf() * TAU, spot[1])
	# Uma árvore seca no alto, contra o céu.
	VillageKit.place(self, VillageKit.nature("DeadTree_1"), Vector3(-3.4, 4.7, -2.0), 2.2, 0.5)


# --- Peças -------------------------------------------------------------------------

func _rect(z0: float, z1: float, y0: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(z0, y0), Vector2(z1, y0), Vector2(z1, y1), Vector2(z0, y1)])


## Um bloco de pedra talhada: o contorno (z, y) de `back` a `front` (x), com
## a borda da frente chanfrada.
func _block(polygon: PackedVector2Array, back: float, front: float, offset := Vector3.ZERO, bevel := 0.035) -> void:
	var center := Vector2.ZERO
	for corner in polygon:
		center += corner / polygon.size()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := Vector3(front, center.y, center.x)
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		# Encolhe para o centro: a fresta entre os blocos e o chanfro.
		var a_side := a.move_toward(center, 0.012)
		var b_side := b.move_toward(center, 0.012)
		var a_in := a.move_toward(center, bevel * 1.6)
		var b_in := b.move_toward(center, bevel * 1.6)
		var outward_2d := (a + b) * 0.5 - center
		var outward := Vector3(0.0, outward_2d.y, outward_2d.x)
		_quad(surface, Vector3(back, a_side.y, a_side.x), Vector3(back, b_side.y, b_side.x),
			Vector3(front - bevel, b_side.y, b_side.x), Vector3(front - bevel, a_side.y, a_side.x), outward)
		_quad(surface, Vector3(front - bevel, a_side.y, a_side.x), Vector3(front - bevel, b_side.y, b_side.x),
			Vector3(front, b_in.y, b_in.x), Vector3(front, a_in.y, a_in.x), outward.normalized() + Vector3.RIGHT)
		_triangle(surface, Vector3(front, a_in.y, a_in.x), Vector3(front, b_in.y, b_in.x), middle, Vector3.RIGHT)
	surface.generate_tangents()
	_mesh(surface.commit(), offset, _stones[_rng.randi_range(0, _stones.size() - 1)])


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	_triangle(surface, a, b, c, outward)
	_triangle(surface, a, c, d, outward)


## Um triângulo de face lisa virado para `outward` (o Godot desenha a face
## cuja volta é horária vista de frente).
func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var normal := (b - a).cross(c - a).normalized()
	var points: Array[Vector3] = [a, c, b]
	if normal.dot(outward) < 0.0:
		normal = -normal
		points = [a, b, c]
	for point in points:
		surface.set_normal(normal)
		surface.set_uv(Vector2(point.z + point.x, point.y))
		surface.add_vertex(point)


func _mesh(mesh: Mesh, spot: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = spot
	instance.material_override = material
	add_child(instance)
	return instance
