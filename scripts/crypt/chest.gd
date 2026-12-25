extends StaticBody2D
## Baú no nicho. Trancado até a sala ser concluída; entrega a recompensa uma vez.

signal opened(reward: Dictionary)

const SHEET := preload("res://assets/sprites/crypt/chest.png")
const REACH := 27.0

@export var reward := {"potions": 1}

## "locked", "ready" ou "open".
var state := "locked"
var clock := 0.0

@onready var shine: PointLight2D = $Shine


func set_state(value: String) -> void:
	state = value
	shine.visible = state == "ready"
	queue_redraw()


func _process(delta: float) -> void:
	if state == "ready" and not Profile.reduced_motion:
		clock += delta
		shine.energy = 0.8 + 0.35 * sin(clock * 4.0)


func near(at: Vector2) -> bool:
	return at.distance_to(position + Vector2(-4, 6)) < REACH


func open() -> bool:
	if state != "ready":
		return false
	set_state("open")
	opened.emit(reward)
	return true


func _draw() -> void:
	draw_texture_rect_region(SHEET, Rect2(-26, -68, 52, 70), Rect2(52 if state == "open" else 0, 0, 52, 70))
