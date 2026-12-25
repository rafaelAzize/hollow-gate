extends "res://scripts/crypt/foe.gd"
## Gosma: passeia aos pulos e se joga em quem chegar perto.

const SHEET := preload("res://assets/sprites/wilds/slime.png")
const HOP := 0.45

var course := Vector2.ZERO
var struck := false
var home := Vector2.ZERO
var rest := 1.0


func _ready() -> void:
	super()
	home = position
	rest = field.rng.randf_range(0.4, 1.4)


func think(_delta: float) -> void:
	var gap := to_hero()
	match state:
		"rise":
			enter("wait")
		"wait", "chase":
			var hunting := state == "chase"
			if not hunting and gap.length() < 105.0:
				enter("chase")
				rest = 0.35
			elif clock > rest:
				if hunting:
					course = gap.normalized()
				elif position.distance_to(home) > 40.0:
					course = position.direction_to(home)
				else:
					course = Vector2.from_angle(field.rng.randf() * TAU)
				left = course.x < 0.0
				struck = false
				enter("hop" if hunting else "stroll")
		"hop", "stroll":
			if clock > 0.1 and clock < HOP - 0.05:
				walk(course, 105.0 if state == "hop" else 40.0)
			if state == "hop" and not struck and gap.length() < 13.0:
				struck = target.take_hit(1, position)
			if clock > HOP:
				rest = field.rng.randf_range(0.5, 0.8) if state == "hop" else field.rng.randf_range(1.0, 2.5)
				enter("chase" if state == "hop" else "wait")
		"stagger":
			if clock > 0.25:
				rest = 0.3
				enter("chase")
		"dead":
			gone = clock > 0.5


func flinch() -> void:
	field.sounds.play("splat", -4.0)
	enter("stagger")


func paint() -> void:
	var cell := Vector2(posmod(floori(clock * 5.0), 4), 0)
	match state:
		"hop", "stroll":
			cell = Vector2(clampi(floori(clock / HOP * 5.0), 0, 4), 1)
		"stagger":
			cell = Vector2(0, 1)
		"dead":
			cell = Vector2(clampi(floori(clock / 0.1), 0, 4), 2)
	if alive:
		Fx.draw_shadow(skin, Vector2.ZERO, 20.0)
	paint_cell(SHEET, Vector2(32, 30), Vector2(16, 28), cell)
	paint_health(28.0)
