class_name Town
extends Node3D
## Os moradores que vendem coisas, cada um parado na frente da sua loja no
## vilarejo, com o nome escrito em cima. E perto de um deles abre a banca
## (ShopPanel). Os prédios são do Village; `spots` acompanha as posições de
## Village._build_houses, _build_square e _build_farm.

const LABEL_HEIGHT := 1.95
const LABEL_RANGE := 16.0
## A luz de recorte: vem de trás e do alto e só desenha o contorno do chapéu e
## dos ombros, para o dono não sumir no fundo.
const RIM_COLOR := Color("a9b8ff")
const RIM_ENERGY := 1.6

var room_width: float
var room_size: float
## A chave do lugar -> {"spot", "yaw"}.
var _spots: Dictionary = {}


func _init(p_room_width: float, p_room_size: float) -> void:
	name = "Town"
	room_width = p_room_width
	room_size = p_room_size
	_spots = spots(room_width, room_size)


func _ready() -> void:
	for place: String in _spots:
		_add_owner(place)


## Onde fica cada dono: ao lado da porta, de costas para a casa.
static func spots(w: float, d: float) -> Dictionary:
	var farm_gate := Vector3(w + 7.6, 0.0, -12.2)
	return {
		"barraca": {"spot": Vector3(w * 0.5 + 4.1, 0.0, -9.0), "yaw": -PI * 0.5},
		"horta": {"spot": farm_gate, "yaw": -PI * 0.5},
		"hospedaria": _at_door(Vector2(-1.5, -15.5), 0.0, 0.4),
		"ferraria": _at_door(Vector2(w + 1.0, -16.0), 0.0, 1.4),
		"armazem": _at_door(Vector2(w + 14.0, 3.0), -PI * 0.5, 0.4),
		"casa_da_ponte": _at_door(Vector2(w + 14.0, 13.0), -PI * 0.5, 1.4),
		"mansao": _at_door(Vector2(0.0, d + 14.5), PI, 1.4),
		"casa_do_beco": _at_door(Vector2(10.0, d + 14.5), PI, 0.4),
		# Ao lado da pilha de lenha, no fundo do terreno do restaurante.
		"terreno": {"spot": Vector3(4.9, 0.0, d + 1.5), "yaw": 0.0},
		"celeiro": _at_door(Vector2(w + 14.0, d + 13.0), -PI * 0.75, -1.2, 5.4),
	}


## `side` e `front` são metros para o lado e para a frente do centro da casa.
static func _at_door(center: Vector2, yaw: float, side: float, front := 4.1) -> Dictionary:
	var offset := Basis(Vector3.UP, yaw) * Vector3(side, 0.0, front)
	return {"spot": Vector3(center.x, 0.0, center.y) + offset, "yaw": yaw}


func talk_spot(place: String) -> Vector3:
	return _spots[place]["spot"]


## O lugar do dono mais perto de `point`, a menos de `reach` metros, ou "".
func place_near(point: Vector3, reach: float) -> String:
	var best := ""
	for place: String in _spots:
		var spot := talk_spot(place)
		var distance := Vector2(spot.x - point.x, spot.z - point.z).length()
		if distance < reach:
			reach = distance
			best = place
	return best


static func owner_name(place: String) -> String:
	return Catalog.shop_at(place).owner_name


func _add_owner(place: String) -> void:
	var item := Catalog.shop_at(place)
	var body := StaticBody3D.new()
	body.name = "Owner_" + place
	body.collision_layer = DungeonTavern.WALL_LAYER | 1
	body.collision_mask = 0
	body.position = _spots[place]["spot"]
	body.rotation.y = _spots[place]["yaw"]
	add_child(body)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.5
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.75
	body.add_child(shape)
	var scene := load(GuestGroup.CHARACTER_DIR + item.owner_model) as PackedScene
	if scene == null:
		push_error("Dono sem modelo: " + item.owner_model)
		return
	var model := scene.instantiate() as Node3D
	model.scale = GuestGroup.CHARACTER_SCALE
	body.add_child(model)
	CharacterLook.polish(model)
	_add_rim_light(body)
	var player := RigAnimations.attach(model, {"idle": "Idle_A"}, ["idle"] as Array[String])
	player.play("idle")
	# Cada um começa num ponto diferente, para não respirarem todos juntos.
	player.seek(fmod(float(body.get_index()) * 0.37, 1.0), true)
	var label := Label3D.new()
	label.position.y = LABEL_HEIGHT
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font = UiTheme.body_font()
	# Letra desenhada maior do que aparece, para não serrilhar de perto; sem luz
	# da cena e abaixo do limite do glow (cor até 1), o nome não acende nem apaga.
	label.font_size = 96
	label.outline_size = 36
	label.outline_modulate = Color(UiTheme.WOOD_EDGE.darkened(0.45), 1.0)
	label.pixel_size = 0.0018
	label.line_spacing = -14.0
	label.shaded = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.visibility_range_end = LABEL_RANGE
	label.text = "%s\n%s" % [item.owner_name, item.name]
	label.modulate = UiTheme.CREAM
	body.add_child(label)


static func _add_rim_light(body: Node3D) -> void:
	var rim := SpotLight3D.new()
	rim.name = "RimLight"
	rim.position = Vector3(-0.55, 2.35, -0.8)
	rim.basis = Basis.looking_at(Vector3(0.0, 1.0, 0.0) - rim.position)
	rim.light_color = RIM_COLOR
	rim.light_energy = RIM_ENERGY
	rim.light_specular = 0.3
	rim.spot_range = 2.6
	rim.spot_angle = 32.0
	rim.distance_fade_enabled = true
	rim.distance_fade_begin = LABEL_RANGE
	rim.distance_fade_length = 6.0
	body.add_child(rim)
