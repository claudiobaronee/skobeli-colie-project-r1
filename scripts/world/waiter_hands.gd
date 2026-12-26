class_name WaiterHands
extends Node
## As duas mãos do garçom em primeira pessoa: seguram o prato pela borda, a
## caneca pela alça, descansam no canto da tela quando estão livres e se
## esticam para a frente ao pegar, entregar e anotar.

const SCALE := 0.4
## Onde fica cada mão (a direita; a esquerda é espelhada), em relação à âncora
## da câmera: [posição, giro em graus].
## Vazia, ela segue a linha do antebraço, com as costas para cima.
const FREE := [Vector3(0.025, 0.0, -0.045), Vector3(14.0, 14.0, 52.0)]
const WITH_PLATE := [Vector3(0.05, -0.004, 0.012), Vector3(14.0, 0.0, 0.0)]
const WITH_MUG := [Vector3(0.036, 0.022, 0.0), Vector3(0.0, 0.0, 0.0)]
## Quanto a mão se estica e em quanto tempo vai e volta.
const REACH := Vector3(-0.03, 0.035, -0.12)
const REACH_TIME := 0.32

var _hands: Array[FirstPersonHand] = []
var _reach: Array[float] = [0.0, 0.0]
## O que cada mão segurava no quadro anterior (0: nada).
var _held: Array[int] = [0, 0]


func _init(camera: FollowCamera) -> void:
	name = "WaiterHands"
	for index in range(2):
		var anchor := camera.hand_anchor(index)
		var hand := FirstPersonHand.new(anchor, 1.0 if index == 0 else -1.0, FirstPersonHand.Pose.OPEN)
		hand.scale = Vector3.ONE * SCALE
		anchor.add_child(hand)
		_hands.append(hand)
		_move(index, FREE, 1.0)


## `index` é a mão (0 direita, 1 esquerda); `item`, o que ela segura (ou null).
## Ao pegar ou largar algo, ela se estica.
func update_hand(index: int, item: Node3D, drink: bool, delta: float) -> void:
	var holding := item != null
	var id := item.get_instance_id() if holding else 0
	if id != _held[index]:
		_held[index] = id
		reach(index)
	var pose := FirstPersonHand.Pose.OPEN
	if holding:
		pose = FirstPersonHand.Pose.FIST if drink else FirstPersonHand.Pose.PLATE
	_hands[index].set_pose(pose)
	_reach[index] = maxf(_reach[index] - delta / REACH_TIME, 0.0)
	var spot: Array = FREE if not holding else (WITH_MUG if drink else WITH_PLATE)
	_move(index, spot, 1.0 - exp(-14.0 * delta))


## Esconde ou mostra uma mão (a direita some quando segura uma ferramenta, que
## vem com a mão dela, veja Wilds).
func show_hand(index: int, shown: bool) -> void:
	_hands[index].visible = shown


## Estica a mão para a frente e volta.
func reach(index: int) -> void:
	if _reach[index] <= 0.0:
		_reach[index] = 1.0


func _move(index: int, spot: Array, weight: float) -> void:
	var hand := _hands[index]
	var mirror := Vector3(hand.side, 1.0, 1.0)
	var goal: Vector3 = (spot[0] + REACH * sin(_reach[index] * PI)) * mirror
	var turn: Vector3 = spot[1] * Vector3(1.0, hand.side, hand.side)
	hand.position = hand.position.lerp(goal, weight)
	hand.quaternion = hand.quaternion.slerp(Quaternion.from_euler(turn * (PI / 180.0)), weight)
