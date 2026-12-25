extends Node2D
## Bomba lançada ou coração caído no chão.

const Fx := preload("res://scripts/hero_fx.gd")
const HEART := preload("res://assets/sprites/heart.png")
const BOMB := preload("res://assets/sprites/icon_bomb.png")
const FLIGHT := 0.45
const FUSE := 1.1

var bomb := false
## Herói que lançou a bomba.
var thrower: Node2D
var from := Vector2.ZERO
var to := Vector2.ZERO
var time := 0.0


func advance(delta: float) -> void:
	time += delta
	if bomb:
		position = from.lerp(to, minf(time / FLIGHT, 1.0)).round()
	queue_redraw()


func _draw() -> void:
	if bomb:
		var flight := minf(time / FLIGHT, 1.0)
		var blink := flight >= 1.0 and posmod(floori(time * 12.0), 2) == 0
		Fx.draw_shadow(self, Vector2.ZERO, 13.0)
		draw_texture(BOMB, Vector2(-6, -12 - sin(flight * PI) * 24.0).round(), Color(2.2, 1.4, 1.2) if blink else Color.WHITE)
		return
	var hop := maxf(0.0, sin(minf(time / 0.35, 1.0) * PI)) * 12.0
	Fx.draw_shadow(self, Vector2.ZERO, 11.0)
	draw_texture(HEART, Vector2(-HEART.get_width() / 2.0, -15 - hop + sin(time * 4.0) * 1.5).round())
