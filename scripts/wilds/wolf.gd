extends "res://scripts/crypt/foe.gd"
## Lobo: corre até a presa, se agacha e salta. O alfa uiva e chama a matilha.

const SHEET := preload("res://assets/sprites/wilds/wolf.png")
## Linhas: parado (frente, esquerda, direita, costas), corrida de lado, de frente e de costas, ataque e queda.
const FRAME := Vector2(52, 40)
const FEET := Vector2(26, 38)
const SPEED := 84.0
const CROUCH := 0.45
const LEAP := 0.3

@export var sheet: Texture2D = SHEET
@export var alpha := false

var course := Vector2.RIGHT
## Para onde o corpo aponta no desenho.
var heading := Vector2.RIGHT
var struck := false
var howled := false
## Chamado pelo alfa: já nasce caçando.
var called := false
var leaps := 0


func think(delta: float) -> void:
	var gap := to_hero()
	if state in ["chase", "crouch"] and not gap.is_zero_approx():
		heading = gap
	elif state == "leap":
		heading = course
	match state:
		"rise":
			enter("chase" if called else "wait")
		"wait":
			if gap.length() < 140.0:
				enter("chase")
				if alpha:
					field.sounds.play("howl", -4.0)
		"chase":
			face_hero()
			if gap.length() < 60.0 and not field.room.sheltered(position, target.position):
				enter("crouch")
			else:
				walk_to(target.position, SPEED, delta)
		"crouch":
			# A direção trava no fim do aviso: é a hora de sair da frente.
			if clock < CROUCH - 0.12:
				face_hero()
				course = gap.normalized()
			if clock > CROUCH:
				struck = false
				enter("leap")
				field.sounds.play("dash", -8.0)
		"leap":
			travel(course * 245.0)
			if not struck and gap.length() < radius + 8.0:
				struck = target.take_hit(1, position)
			if clock > LEAP:
				leaps += 1
				enter("crouch" if alpha and leaps % 3 else "recover")
		"recover":
			walk(-gap.normalized().rotated(0.7), SPEED * 0.4)
			if clock > 0.7:
				enter("chase")
		"stagger":
			if clock > 0.25:
				enter("chase")
		"dead":
			gone = clock > 0.7


func flinch() -> void:
	field.sounds.play("hit", -3.0)
	if alpha:
		if state == "wait":
			enter("chase")
		if not howled and health <= max_health / 2:
			howled = true
			field.sounds.play("howl")
			for side: float in [-1.0, 1.0]:
				field.spawn("wolf", position + Vector2(38.0 * side, 14.0)).called = true
		return
	if state != "leap":
		enter("stagger")


func paint() -> void:
	# De lado é a pose principal; frente e costas só quando o rumo é quase vertical.
	var upright := absf(heading.y) > absf(heading.x) * 1.5
	var run := (3.0 if heading.y < 0.0 else 2.0) if upright else 1.0
	var cell := Vector2((3 if heading.y < 0.0 else 0) if upright else 2, 0)
	match state:
		"chase", "recover":
			cell = Vector2(posmod(floori(clock * 11.0), 4), run)
		"crouch":
			cell = Vector2(0, run if upright else 4.0)
		"leap":
			cell = Vector2(1 if clock < LEAP * 0.4 else 2, run if upright else 4.0)
		"stagger":
			cell = Vector2(0 if upright else 3, run if upright else 4.0)
		"dead":
			cell = Vector2(clampi(floori(clock / 0.13), 0, 4), 5)
	if alive:
		Fx.draw_shadow(skin, Vector2.ZERO, 22.0 if upright else 36.0)
	paint_cell(sheet, FRAME, FEET, cell)
	if state == "crouch":
		skin.draw_rect(Rect2(-1, -50, 3, 5), Color("#ff6a5c"))
		skin.draw_rect(Rect2(-1, -44, 3, 2), Color("#ff6a5c"))
	paint_health(42.0)
