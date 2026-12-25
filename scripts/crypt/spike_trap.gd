extends Node2D
## Armadilha de espinhos: desativada, aviso, ativada e recuperação.

signal rose(at: Vector2)

enum State { OFF, WARNING, ACTIVE, RECOVERY }

const SHEET := preload("res://assets/sprites/crypt/spikes.png")
const CELL := 24.0
const TIMES := {State.OFF: 1.35, State.WARNING: 0.6, State.ACTIVE: 0.65, State.RECOVERY: 0.35}
const CYCLE := 2.95

@export var columns := 2
@export var rows := 2
@export var delay := 0.0
## Atraso extra por coluna, para criar ondas ou alternância.
@export var ripple := 0.0

var clock := 0.0
var states: Array[int] = []


func _ready() -> void:
	for column in columns:
		states.append(state_at(column))


func state_at(column: int) -> int:
	var time := fposmod(clock + delay + column * ripple, CYCLE)
	for value: int in [State.OFF, State.WARNING, State.ACTIVE]:
		if time < TIMES[value]:
			return value
		time -= TIMES[value]
	return State.RECOVERY


func advance(delta: float) -> void:
	clock += delta
	for column in columns:
		var next := state_at(column)
		if next == states[column]:
			continue
		states[column] = next
		queue_redraw()
		if next == State.ACTIVE:
			rose.emit(position + Vector2((column + 0.5) * CELL, rows * CELL / 2.0))


func hurts(at: Vector2) -> bool:
	var local := at - position
	if local.y < 0.0 or local.y > rows * CELL or local.x < 0.0 or local.x >= columns * CELL:
		return false
	return states[floori(local.x / CELL)] == State.ACTIVE


func _draw() -> void:
	var area := Rect2(0, 0, columns * CELL, rows * CELL)
	draw_rect(area.grow(3), Color("#1c1a30"))
	draw_rect(area.grow(2), Color("#565380"))
	for row in rows:
		for column in columns:
			var frame: int = {State.OFF: 0, State.WARNING: 1, State.ACTIVE: 3, State.RECOVERY: 2}[states[column]]
			draw_texture_rect_region(SHEET, Rect2(column * CELL, row * CELL - 6, 24, 30), Rect2(frame * 24, 0, 24, 30))
