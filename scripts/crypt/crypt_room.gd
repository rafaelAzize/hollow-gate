extends "res://scripts/crypt/arena.gd"
## Uma sala modular. Conhece suas portas, ondas, armadilhas e estado,
## e avisa o resto do jogo por sinais. Entrada, saída, recompensa e
## pontos de inimigos são Marker2D, editáveis na cena.

signal wave_requested(spawns: Array, number: int, total: int)
signal state_changed(state: int)
signal spikes_rose(at: Vector2)

const DungeonState := preload("res://scripts/crypt/dungeon_state.gd")
const State := DungeonState.Room

@export var code := "1-1"
@export var title := "Cripta Esquecida"
@export var boss_room := false
## Inimigos parados até alguém chegar perto.
@export var dormant := false

var state: int = State.UNVISITED
var wave := -1
var clock := 0.0

@onready var exit_gate: StaticBody2D = $Exit
@onready var entry_gate: StaticBody2D = $Entry
@onready var chest: StaticBody2D = $Sorted/Props/Chest


func _ready() -> void:
	bake_navigation()
	for trap in $Traps.get_children():
		trap.rose.connect(spikes_rose.emit)


## Prepara a sala conforme o estado guardado.
func arrange(saved: int, chest_open: bool) -> void:
	state = State.CLEARED if saved == State.CLEARED else State.UNVISITED
	var cleared := state == State.CLEARED
	exit_gate.set_open(cleared, true)
	entry_gate.set_open(true, true)
	chest.set_state("open" if chest_open else "ready" if cleared else "locked")


## Chamado quando os jogadores terminam de entrar.
func activate() -> void:
	if state != State.UNVISITED:
		return
	entry_gate.set_open(false)
	exit_gate.set_open(false)
	change_state(State.COMBAT)
	next_wave()


func change_state(value: int) -> void:
	state = value
	state_changed.emit(value)


func wave_total() -> int:
	var last := -1
	for marker in $Spawns.get_children():
		last = maxi(last, marker.get_meta("wave", 0))
	return last + 1


func next_wave() -> void:
	wave += 1
	if wave >= wave_total():
		conclude()
		return
	var spawns := $Spawns.get_children().filter(func(marker: Node) -> bool: return marker.get_meta("wave", 0) == wave)
	wave_requested.emit(spawns, wave + 1, wave_total())


func conclude() -> void:
	if state == State.CLEARED:
		return
	exit_gate.set_open(true)
	entry_gate.set_open(true)
	chest.set_state("ready")
	change_state(State.CLEARED)


func advance(delta: float) -> void:
	clock += delta
	for trap in $Traps.get_children():
		trap.advance(delta)


func spiked(at: Vector2) -> bool:
	return $Traps.get_children().any(func(trap: Node) -> bool: return trap.hurts(at))


func entry_point() -> Vector2:
	return $EntryPoint.position


func exit_point() -> Vector2:
	return $ExitPoint.position


func solid_areas() -> Array[Rect2]:
	var areas: Array[Rect2] = []
	var layer: TileMapLayer = $Sorted/Obstacles
	for cell in layer.get_used_cells():
		var data := layer.get_cell_tile_data(cell)
		if data and data.get_collision_polygons_count(0) > 0:
			var points := data.get_collision_polygon_points(0, 0)
			areas.append(Rect2(layer.map_to_local(cell) + points[0], points[2] - points[0]))
	for prop in props.get_children():
		if prop.is_in_group("pillars"):
			areas.append(prop.footprint())
	areas.append(Rect2(chest.position + Vector2(-26, -62), Vector2(52, 64)))
	return areas
