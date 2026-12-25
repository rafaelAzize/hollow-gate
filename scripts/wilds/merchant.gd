extends StaticBody2D
## Mercador do acampamento: olha para quem chega e passeia quando está sozinho.

## Linhas da folha: parado (frente, esquerda, direita, costas) e andando (frente, direita, costas).
const SHEET := preload("res://assets/sprites/wilds/merchant.png")
const FRAME := Vector2(48, 44)
const FEET := Vector2(24, 42)
const REACH := 34.0
## Para de andar quando alguém chega a esta distância.
const NOTICE := 64.0
const STROLL := Vector2(-34, 4)
const PACE := 20.0
const EYELID := Color("#17101c")

var clock := 0.0
var rest := 4.0
var walking := false
## Coluna da primeira linha enquanto está parado.
var pose := 0
var facing_left := false
var stride := 0.0

@onready var home := position


func near(at: Vector2) -> bool:
	return at.distance_to(position) < REACH


func advance(delta: float, viewer: Vector2) -> void:
	var gap := viewer - position
	walking = false
	if gap.length() < NOTICE:
		rest = maxf(rest, 2.0)
		if absf(gap.x) > absf(gap.y) * 1.2:
			pose = 1 if gap.x < 0.0 else 2
		else:
			pose = 3 if gap.y < 0.0 else 0
		return
	pose = 0
	rest -= delta
	if rest > 0.0:
		return
	var goal := home + STROLL if facing_left else home
	walking = true
	stride += delta
	position = position.move_toward(goal, PACE * delta)
	if position == goal:
		walking = false
		facing_left = not facing_left
		rest = 5.0


func _process(delta: float) -> void:
	clock += delta
	queue_redraw()


func _draw() -> void:
	if walking:
		var step := Vector2(posmod(floori(stride * 6.0), 4), 2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1 if facing_left else 1, 1))
		draw_texture_rect_region(SHEET, Rect2(-FEET, FRAME), Rect2(step * FRAME, FRAME))
		return
	var corner := Vector2(pose * FRAME.x, 0)
	var breath := 0.0 if Profile.reduced_motion or fmod(clock, 1.6) < 0.8 else 1.0
	draw_texture_rect_region(SHEET, Rect2(-FEET + Vector2(0, 30), Vector2(FRAME.x, 14)), Rect2(corner + Vector2(0, 30), Vector2(FRAME.x, 14)))
	draw_texture_rect_region(SHEET, Rect2(-FEET + Vector2(0, breath), Vector2(FRAME.x, 30)), Rect2(corner, Vector2(FRAME.x, 30)))
	if pose == 0 and fmod(clock, 3.4) > 3.26:
		draw_rect(Rect2(-FEET + Vector2(20, 14 + breath), Vector2(8, 2)), EYELID)
