extends "res://scripts/crypt/foe.gd"
## Sentinela esquelética: persegue, ergue a espada e golpeia de perto.

const SHEET := preload("res://assets/sprites/crypt/skeleton.png")
const SHIELD_SHEET := preload("res://assets/sprites/crypt/skeleton_shield.png")
const SPEED := 46.0
const REACH := 27.0
const WINDUP := 0.48

## Quem tem escudo apara parte dos golpes vindos da frente.
@export var shielded := false
## Outra aparência com os mesmos quadros; vazio usa a da Cripta.
@export var sheet: Texture2D

var struck := false


func think(delta: float) -> void:
	var gap := to_hero()
	match state:
		"rise":
			face_hero()
			if clock > 0.6:
				enter("chase")
		"wait":
			if gap.length() < 120.0:
				enter("chase")
		"chase":
			face_hero()
			if gap.length() < REACH - 3.0 and absf(gap.y) < 18.0:
				enter("windup")
			else:
				walk_to(target.position, SPEED * (0.8 if shielded else 1.0), delta)
		"windup":
			if clock > WINDUP:
				struck = false
				enter("strike")
				field.sounds.play("sword", -6.0)
				push = gap.normalized() * 90.0
		"strike":
			if not struck and clock < 0.12 and gap.length() < REACH and gap.x * (-1.0 if left else 1.0) > -6.0:
				struck = target.take_hit(1, position)
			if clock > 0.26:
				enter("recover")
		"recover":
			if clock > 0.55:
				enter("chase")
		"stagger":
			if clock > 0.22:
				enter("chase")
		"dead":
			gone = clock > 1.6


func hurt(amount: int, direction: Vector2, force := 110.0) -> void:
	# A força alta é de bombas e especiais, que atravessam o escudo.
	if shielded and state == "chase" and force < 150.0 and direction.x * (-1.0 if left else 1.0) < 0.0:
		amount = maxi(1, amount / 2)
		field.spark(position + Vector2(-9.0 if left else 9.0, -16))
	super(amount, direction, force)


func flinch() -> void:
	field.sounds.play("bone")
	if state != "strike":
		enter("stagger")


func paint() -> void:
	var cell := Vector2(posmod(floori(clock * 5.0), 4), 0)
	match state:
		"rise":
			cell = Vector2(4 - clampi(floori(clock / 0.12), 0, 4), 3)
		"chase":
			cell = Vector2(posmod(floori(clock * 9.0), 6), 1)
		"windup":
			cell = Vector2(0 if clock < 0.2 else 1, 2)
		"strike":
			cell = Vector2(2 if clock < 0.13 else 3, 2)
		"recover":
			cell = Vector2(3 if clock < 0.25 else 0, 2 if clock < 0.25 else 0)
		"stagger":
			cell = Vector2(4, 2)
		"dead":
			cell = Vector2(clampi(floori(clock / 0.09), 0, 4), 3)
			if clock > 1.2 and posmod(floori(clock * 20.0), 2) == 0:
				return
	if alive:
		Fx.draw_shadow(skin, Vector2.ZERO)
	paint_cell(sheet if sheet else SHIELD_SHEET if shielded else SHEET, Vector2(56, 44), Vector2(28, 41), cell)
	if state == "windup" and clock > 0.2:
		var spot := Vector2(0, -44)
		skin.draw_rect(Rect2(spot + Vector2(-1, -6), Vector2(3, 5)), Color("#ff6a5c"))
		skin.draw_rect(Rect2(spot + Vector2(-1, 0), Vector2(3, 2)), Color("#ff6a5c"))
	paint_health(46.0)
