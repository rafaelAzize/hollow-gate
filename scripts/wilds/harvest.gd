extends StaticBody2D
## Ponto de coleta: minério de cobre ou lavanda. Rebrota depois de um tempo.

const ORE := preload("res://assets/sprites/wilds/ore_a.png")
const PICK := preload("res://assets/sprites/icon_pick.png")
const SICKLE := preload("res://assets/sprites/icon_sickle.png")
const REGROW := 60.0
const REACH := 26.0
const BEAT := 0.42

## "copper" ou "lavender".
@export var kind := "copper"
@export var art: Texture2D

## Segundos até voltar; 0 é pronto para colher.
var regrow := 0.0
## Batida da ferramenta, de 0 a 1; negativo quando ninguém colhe.
var swing := -1.0
var tool_side := 1.0


func ready_to_gather() -> bool:
	return regrow <= 0.0


func beats() -> int:
	return 3 if kind == "copper" else 2


func advance(delta: float) -> void:
	if regrow > 0.0:
		regrow = maxf(0.0, regrow - delta)
		if regrow == 0.0:
			queue_redraw()


func show_tool(phase: float, side: float) -> void:
	swing = phase
	tool_side = side
	queue_redraw()


func exhaust() -> void:
	regrow = REGROW
	show_tool(-1.0, 1.0)


func _draw() -> void:
	var extent := art.get_size()
	if kind == "copper":
		draw_texture(art, Vector2(-floorf(extent.x / 2.0), 3 - extent.y))
		if ready_to_gather():
			draw_texture(ORE, Vector2(-9, -15))
	else:
		# Colhida, sobra só o capim do pé.
		var top := 0.0 if ready_to_gather() else floorf(extent.y * 0.62)
		draw_texture_rect_region(art, Rect2(-floorf(extent.x / 2.0), 2 - extent.y + top, extent.x, extent.y - top),
			Rect2(0, top, extent.x, extent.y - top))
	if swing >= 0.0:
		var icon: Texture2D = PICK if kind == "copper" else SICKLE
		var turn := lerpf(-1.3, 0.5, ease(swing, 3.0)) * tool_side
		draw_set_transform(Vector2(-10.0 * tool_side, -10), turn, Vector2(tool_side, 1))
		draw_texture(icon, Vector2(-2, -13))
		draw_set_transform(Vector2.ZERO)
