extends Node2D
## Luz aditiva e chamas animadas das velas, da fogueira e do portal.

const LIGHT := preload("res://assets/sprites/light.png")
const WARM := Color(1.0, 0.52, 0.2)
## x, y da base do pavio e tamanho (1 = vela grande, 0 = pequena).
const CANDLES: Array[Vector3] = [
	Vector3(200, 98, 1), Vector3(195, 103, 0), Vector3(207, 103, 0),
	Vector3(313, 98, 1), Vector3(309, 101, 0), Vector3(317, 103, 0),
	Vector3(155, 104, 1), Vector3(150, 110, 0),
	Vector3(362, 106, 1), Vector3(358, 109, 0),
	Vector3(35, 137, 1), Vector3(31, 146, 0), Vector3(41, 143, 0),
	Vector3(446, 143, 1),
	Vector3(457, 220, 1), Vector3(451, 227, 0), Vector3(462, 226, 0),
	Vector3(45, 234, 1), Vector3(52, 239, 0),
	Vector3(200, 241, 1), Vector3(207, 247, 0),
	Vector3(312, 241, 1), Vector3(306, 247, 0),
]

var elapsed := 0.0
var campfire := true
## Clarão da explosão do orbe, de 1 a 0.
var burst := 0.0


func _process(delta: float) -> void:
	if not Profile.reduced_motion:
		elapsed += delta
	queue_redraw()


func _draw() -> void:
	for candle in CANDLES:
		if candle.z > 0.0:
			glow(Vector2(candle.x, candle.y - 3), 46.0, Color(WARM, 0.15 * flicker(candle.x)))
	if campfire:
		glow(Vector2(101, 205), 150.0, Color(WARM, 0.24 * flicker(3.0)))
	if burst > 0.0:
		glow(Vector2(256, 156), 130.0, Color(0.75, 0.35, 1.0, 0.55 * burst))
	glow(Vector2(256, 90), 170.0, Color(0.6, 0.25, 1.0, 0.16 + 0.05 * sin(elapsed * 1.7)))


func flicker(phase: float) -> float:
	return 0.85 + 0.1 * sin(elapsed * 9.0 + phase) + 0.08 * sin(elapsed * 23.0 + phase * 2.0)


func glow(center: Vector2, diameter: float, tint: Color) -> void:
	draw_texture_rect(LIGHT, Rect2(center - Vector2.ONE * diameter / 2.0, Vector2.ONE * diameter),
		false, tint)
