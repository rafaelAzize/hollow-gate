extends StaticBody2D
## Fogueira do acampamento: ilumina e cura quem descansa por perto.

const STONES := preload("res://assets/sprites/wilds/firepit.png")
const FIRE := preload("res://assets/sprites/campfire.png")

var clock := 0.0

@onready var light: PointLight2D = $Light


func _process(delta: float) -> void:
	if Profile.reduced_motion:
		return
	clock += delta
	light.energy = 1.0 + 0.1 * sin(clock * 9.0) + 0.06 * sin(clock * 23.0)
	queue_redraw()


func _draw() -> void:
	draw_texture(STONES, Vector2(-floorf(STONES.get_width() / 2.0), -10))
	draw_texture_rect_region(FIRE, Rect2(-13, -38, 26, 39), Rect2(posmod(floori(clock * 9.0), 8) * 32, 0, 32, 48))
