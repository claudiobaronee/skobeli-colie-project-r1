class_name FloatingBooks
extends Node3D
## Os livros que boiam nas poças da Biblioteca afundada: cada filho sobe,
## desce e balança devagar, cada um no seu tempo.

const BOB_HEIGHT := 0.018
const BOB_TILT := 0.07

var _time := 0.0
## A pose de cada livro na água, na ordem dos filhos.
var _rest: Array[Transform3D] = []


func add_book(spot: Vector3, yaw: float, variant: int) -> void:
	var book := LibraryDressing.piece(self, LibraryDressing.book_mesh(variant), spot, Vector3(0.0, yaw, 0.0))
	_rest.append(book.transform)


func _process(delta: float) -> void:
	_time += delta
	for index in range(_rest.size()):
		var phase := _time * 1.1 + float(index) * 2.4
		var book := get_child(index) as Node3D
		var rock := Basis(Vector3.RIGHT, sin(phase) * BOB_TILT) * Basis(Vector3.BACK, cos(phase * 0.8) * BOB_TILT)
		book.transform = Transform3D(_rest[index].basis * rock, _rest[index].origin + Vector3(0.0, sin(phase) * BOB_HEIGHT, 0.0))
