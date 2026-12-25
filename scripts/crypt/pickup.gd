extends Node2D
## Bomba lançada, coração ou moedas caídos no chão.

const Fx := preload("res://scripts/hero_fx.gd")
const HEART := preload("res://assets/sprites/heart.png")
const BOMB := preload("res://assets/sprites/icon_bomb.png")
const COIN := preload("res://assets/sprites/wilds/coin.png")
const COIN_SIZE := Vector2(11, 12)
const FLIGHT := 0.45
const FUSE := 1.1

var serial := 0
var bomb := false
## Quantas moedas vale; 0 é um coração.
var coins := 0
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
	if coins > 0:
		Fx.draw_shadow(self, Vector2.ZERO, 8.0)
		var turn := 0 if Profile.reduced_motion else posmod(floori(time * 8.0), 4)
		draw_texture_rect_region(COIN, Rect2(Vector2(-5, -11 - roundf(hop)), COIN_SIZE), Rect2(Vector2(turn * 11, 0), COIN_SIZE))
		return
	Fx.draw_shadow(self, Vector2.ZERO, 11.0)
	draw_texture(HEART, Vector2(-HEART.get_width() / 2.0, -15 - hop + sin(time * 4.0) * 1.5).round())
