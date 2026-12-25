extends StaticBody2D
## Mercador do acampamento.

const SHEET := preload("res://assets/sprites/wilds/merchant.png")
const REACH := 34.0

var clock := 0.0


func _process(delta: float) -> void:
	if not Profile.reduced_motion:
		clock += delta
		queue_redraw()


func near(at: Vector2) -> bool:
	return at.distance_to(position) < REACH


func _draw() -> void:
	var beat := fmod(clock, 3.0)
	var frame := 3 if beat > 2.8 else posmod(floori(clock * 2.0), 2) * 2 % 3
	draw_texture_rect_region(SHEET, Rect2(-20, -42, 40, 44), Rect2(frame * 40, 0, 40, 44))
