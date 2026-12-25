extends "res://scripts/crypt/foe.gd"
## Altar amaldiçoado: solta espirais de orbes e chama mortos até ser destruído.

const SHEET := preload("res://assets/sprites/crypt/altar.png")

var volley := 2.0
var summon := 6.0
var spin := 0.0


func _ready() -> void:
	super()
	radius = 26.0
	state = "awake"


func think(delta: float) -> void:
	if state == "dead":
		return
	push = Vector2.ZERO
	volley -= delta
	summon -= delta
	if volley <= 0.0:
		volley = 2.6 if health > max_health / 2 else 1.9
		spin += 0.35
		enter("awake")
		field.sounds.play("curse")
		for index in 8:
			var direction := Vector2.from_angle(spin + index * TAU / 8.0)
			field.shoot(position + direction * 26.0, direction * 78.0)
	if summon <= 0.0:
		summon = 7.5
		if field.living_foes() < 4:
			field.summon("spirit" if field.rng.randf() < 0.4 else "skeleton")


func flinch() -> void:
	field.sounds.play("hit")


func paint() -> void:
	var frame := 0
	if state == "dead":
		frame = 2
	elif volley < 0.5 or clock < 0.2:
		frame = 1
	skin.draw_texture_rect_region(SHEET, Rect2(-Vector2(36, 66), Vector2(72, 72)),
		Rect2(frame * 72, 0, 72, 72), tint())
	paint_health(74.0)
