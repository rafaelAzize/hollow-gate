extends RefCounted
## Boneco de treino se despedaçando: cada pedaço salta, quica e fica no chão.

const SPRITE := preload("res://assets/sprites/dummy.png")
const FLIGHT := 0.65
## Tempo que já conta como tudo parado no chão.
const SETTLED := 10.0
const STUMP := Rect2(6, 33, 25, 13)
## Recorte do sprite, onde cai (em relação à base), altura do salto e giro final.
const PIECES := [
	{"part": Rect2(8, 14, 11, 20), "land": Vector2(-21, 3), "leap": 16.0, "turn": -1.7},
	{"part": Rect2(19, 14, 10, 20), "land": Vector2(20, 6), "leap": 20.0, "turn": 1.4},
	{"part": Rect2(0, 16, 8, 8), "land": Vector2(-30, -9), "leap": 26.0, "turn": -4.0},
	{"part": Rect2(28, 16, 8, 8), "land": Vector2(31, -7), "leap": 28.0, "turn": 4.4},
	{"part": Rect2(10, 0, 16, 14), "land": Vector2(7, 15), "leap": 38.0, "turn": 6.6},
]
const SPLINTERS := 14


static func draw(canvas: CanvasItem, base: Vector2, time: float) -> void:
	var corner := base + Vector2(-18, -42)
	canvas.draw_texture_rect_region(SPRITE, Rect2(corner + STUMP.position, STUMP.size), STUMP)
	var travel := clampf(time / FLIGHT, 0.0, 1.0)
	for piece: Dictionary in PIECES:
		var part: Rect2 = piece.part
		var start := corner + part.get_center()
		var ground: Vector2 = Vector2(start.x, base.y).lerp(base + piece.land, travel)
		var height := lerpf(base.y - start.y, 0.0, travel) + leap(travel) * float(piece.leap)
		canvas.draw_rect(Rect2(ground.round() + Vector2(-5, 1), Vector2(11, 3)), Color(0.1, 0.09, 0.17, 0.5))
		canvas.draw_set_transform((ground - Vector2(0, height)).round(), float(piece.turn) * travel)
		canvas.draw_texture_rect_region(SPRITE, Rect2(-part.size / 2.0, part.size), part)
	canvas.draw_set_transform(Vector2.ZERO)
	for index in SPLINTERS:
		var angle := index * TAU / SPLINTERS + sin(index * 7.0) * 0.3
		var reach := 14.0 + (index * 11) % 23
		var fall := base + Vector2(cos(angle), sin(angle) * 0.55) * reach * sqrt(travel)
		fall.y -= leap(travel) * (14.0 + (index * 5) % 13) + 16.0 * (1.0 - travel)
		var tint := Color("#d4a670") if index % 3 == 0 else Color("#86503c")
		canvas.draw_rect(Rect2(fall.round(), Vector2(2 + index % 2, 1)), tint)


## Um salto alto e um quique curto no fim.
static func leap(travel: float) -> float:
	if travel < 0.72:
		return sin(travel / 0.72 * PI)
	return 0.16 * sin((travel - 0.72) / 0.28 * PI)
