extends Node2D
## Tocha animada com luz laranja, sombra e poucas brasas.

const SHEET := preload("res://assets/sprites/crypt/torch.png")

var clock := 0.0
var strength := 1.0

@onready var light: PointLight2D = $Light
@onready var embers: CPUParticles2D = $Embers


func _ready() -> void:
	clock = fposmod(position.x * 0.13 + position.y * 0.07, 5.0)
	strength = light.energy
	embers.emitting = not Profile.reduced_motion


func _process(delta: float) -> void:
	if Profile.reduced_motion:
		return
	clock += delta
	light.energy = strength * (1.0 + 0.06 * sin(clock * 7.0) + 0.04 * sin(clock * 17.0))
	queue_redraw()


func _draw() -> void:
	draw_texture_rect_region(SHEET, Rect2(-8, -26, 16, 32), Rect2(posmod(floori(clock * 9.0), 4) * 16, 0, 16, 32))
