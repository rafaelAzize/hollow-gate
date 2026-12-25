extends StaticBody2D
## Portão que fecha durante o combate. O mesmo script serve ao arco e à soleira.

signal opened

const ARCH := preload("res://assets/sprites/crypt/gate.png")
const TRAVEL := 0.9

## Arco na parede do fundo; falso é a soleira na entrada da sala.
@export var arch := true

var open := false
var lift := 0.0

@onready var shape: CollisionShape2D = $Shape


func set_open(value: bool, instant := false) -> void:
	open = value
	if instant:
		lift = 1.0 if open else 0.0
	shape.set_deferred("disabled", open)
	queue_redraw()


func _physics_process(delta: float) -> void:
	var goal := 1.0 if open else 0.0
	if lift == goal:
		return
	# Fecha mais rápido do que abre.
	lift = move_toward(lift, goal, delta / (TRAVEL if open else 0.3))
	if lift == 1.0:
		opened.emit()
	queue_redraw()


func crossed_by(at: Vector2) -> bool:
	if not open or absf(at.x - position.x) > 30.0:
		return false
	return at.y < position.y - 6.0 if arch else at.y > position.y + 12.0


func _draw() -> void:
	if arch:
		var frame := clampi(floori(lift * 4.0), 0, 4)
		draw_texture_rect_region(ARCH, Rect2(-32, -56, 64, 56), Rect2(frame * 64, 0, 64, 56))
		return
	var height := roundf(20.0 * (1.0 - lift))
	if height < 2.0:
		return
	for bar in 9:
		var x := -31.0 + bar * 7.0
		draw_rect(Rect2(x, 4 - height, 4, height), Color("#12101e"))
		draw_rect(Rect2(x + 1, 5 - height, 2, height - 1), Color("#6a6594"))
		draw_rect(Rect2(x + 1, 4 - height, 1, 3), Color("#a69cc4"))
	draw_rect(Rect2(-32, 4 - height * 0.55, 64, 3), Color("#12101e"))
	draw_rect(Rect2(-32, 5 - height * 0.55, 64, 1), Color("#8880ac"))
