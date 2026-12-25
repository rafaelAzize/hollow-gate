extends Node2D
## Cenário das duas salas: imagem de fundo e áreas de colisão.

const SANCTUARY := preload("res://assets/sprites/sanctuary.png")
const TRAINING := preload("res://assets/sprites/training.png")
const SPAWN := Vector2(256, 222)
const TRAINING_TARGET := Vector2(256, 176)

## Contorno do piso por onde o herói (os pés dele) pode andar.
const WALKABLE: PackedVector2Array = [
	Vector2(38, 160), Vector2(62, 164), Vector2(132, 160), Vector2(134, 146),
	Vector2(156, 148), Vector2(209, 148), Vector2(222, 146), Vector2(226, 112),
	Vector2(287, 112), Vector2(291, 146), Vector2(304, 148), Vector2(360, 148),
	Vector2(368, 140), Vector2(420, 142), Vector2(434, 182), Vector2(466, 182),
	Vector2(474, 172), Vector2(508, 172), Vector2(508, 185), Vector2(478, 188),
	Vector2(465, 198), Vector2(463, 214), Vector2(446, 217), Vector2(444, 233),
	Vector2(408, 233), Vector2(392, 242), Vector2(388, 252), Vector2(364, 252),
	Vector2(358, 241), Vector2(344, 229), Vector2(320, 229), Vector2(316, 236),
	Vector2(300, 240), Vector2(296, 256), Vector2(288, 260), Vector2(288, 284),
	Vector2(226, 284), Vector2(226, 260), Vector2(218, 256), Vector2(214, 240),
	Vector2(198, 236), Vector2(194, 229), Vector2(170, 229), Vector2(156, 241),
	Vector2(150, 252), Vector2(126, 252), Vector2(120, 244), Vector2(96, 244),
	Vector2(88, 250), Vector2(66, 246), Vector2(58, 236), Vector2(56, 228),
	Vector2(38, 226), Vector2(36, 212), Vector2(30, 206),
]
const TABLE := Rect2(65, 131, 66, 30)
const CRATES := Rect2(376, 141, 58, 34)
const LEFT_ROCKS := Rect2(28, 158, 38, 28)
const ROCK := Rect2(134, 149, 15, 14)
const HEARTH := Rect2(83, 202, 36, 20)
const BENCHES: Array[Rect2] = [
	Rect2(58, 188, 27, 20), Rect2(59, 219, 23, 17), Rect2(119, 212, 29, 24),
]

var sanctuary := true


func _draw() -> void:
	draw_texture(SANCTUARY if sanctuary else TRAINING, Vector2.ZERO)


func obstacles() -> Array[Rect2]:
	var result: Array[Rect2] = [TABLE, CRATES, LEFT_ROCKS, ROCK]
	if sanctuary:
		result.append(HEARTH)
		result.append_array(BENCHES)
	return result


func can_stand(point: Vector2) -> bool:
	if not Geometry2D.is_point_in_polygon(point, WALKABLE):
		return false
	for obstacle in obstacles():
		if obstacle.grow_individual(5, 0, 5, 2).has_point(point):
			return false
	return true
