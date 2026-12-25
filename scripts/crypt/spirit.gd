extends "res://scripts/crypt/foe.gd"
## Espírito roxo: mantém distância e lança orbes amaldiçoados.

const SHEET := preload("res://assets/sprites/crypt/spirit.png")
const SPEED := 38.0

@export var sheet: Texture2D = SHEET

var rest := 1.2
var drift := 1.0


func _ready() -> void:
	super()
	drift = 1.0 if field.rng.randf() < 0.5 else -1.0


func think(delta: float) -> void:
	var gap := to_hero()
	rest -= delta
	match state:
		"rise":
			face_hero()
			if clock > 0.6:
				enter("float")
		"wait":
			if gap.length() < 170.0:
				enter("float")
		"float":
			face_hero()
			var course := gap.normalized().rotated(PI / 2.0 * drift) * 0.6
			if gap.length() < 85.0:
				course -= gap.normalized()
			if gap.length() > 150.0:
				walk_to(target.position, SPEED, delta)
			elif walk(course.normalized(), SPEED) < SPEED * delta * 0.2:
				drift = -drift
			if rest <= 0.0 and gap.length() < 210.0 and not field.room.sheltered(position, target.position):
				enter("cast")
				field.sounds.play("curse", -4.0)
		"cast":
			face_hero()
			if clock > 0.75:
				field.shoot(position + gap.normalized() * 8.0, gap.normalized() * 105.0)
				rest = field.rng.randf_range(1.5, 2.3)
				enter("float")
		"stagger":
			if clock > 0.25:
				enter("float")
		"dead":
			gone = clock > 0.55


func flinch() -> void:
	field.sounds.play("hit", -3.0)
	rest = maxf(rest, 0.5)
	enter("stagger")


func paint() -> void:
	var bob := 0.0 if Profile.reduced_motion else roundf(sin(field.elapsed * 3.0 + position.x) * 2.0)
	var cell := Vector2(posmod(floori(field.elapsed * 6.0), 4), 0)
	match state:
		"rise":
			cell = Vector2(4 - clampi(floori(clock / 0.12), 0, 4), 1)
		"cast":
			cell = Vector2(4 if clock < 0.4 else 5, 0)
		"dead":
			cell = Vector2(clampi(floori(clock / 0.11), 0, 4), 1)
	if alive:
		Fx.draw_shadow(skin, Vector2.ZERO, 15.0)
	paint_cell(sheet, Vector2(48, 52), Vector2(24, 52 - bob), cell)
	paint_health(48.0)
