extends StaticBody2D
## Vaso quebrável que às vezes guarda um coração.

const SHEET := preload("res://assets/sprites/crypt/urn.png")

var broken := false


func shatter() -> void:
	broken = true
	collision_layer = 0
	z_index = -1
	queue_redraw()


func _draw() -> void:
	draw_texture_rect_region(SHEET, Rect2(-10, -20, 20, 22), Rect2(20 if broken else 0, 0, 20, 22))
