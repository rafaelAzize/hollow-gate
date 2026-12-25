extends Node2D
## Uma sala modular. Conhece suas portas, ondas, armadilhas e estado,
## e avisa o resto do jogo por sinais. Entrada, saída, recompensa e
## pontos de inimigos são Marker2D, editáveis na cena.

signal wave_requested(spawns: Array, number: int, total: int)
signal state_changed(state: int)
signal spikes_rose(at: Vector2)

const DungeonState := preload("res://scripts/crypt/dungeon_state.gd")
const State := DungeonState.Room
const WORLD := 1
const SHOTS := 2
const AGENT_RADIUS := 7.0

@export var code := "1-1"
@export var title := "Cripta Esquecida"
@export var size := Vector2(512, 288)
@export var floor_area := Rect2(32, 80, 448, 160)
@export var boss_room := false
## Inimigos parados até alguém chegar perto.
@export var dormant := false

var state: int = State.UNVISITED
var wave := -1
var clock := 0.0

@onready var actors: Node2D = $Sorted/Actors
@onready var props: Node2D = $Sorted/Props
@onready var exit_gate: StaticBody2D = $Exit
@onready var entry_gate: StaticBody2D = $Entry
@onready var chest: StaticBody2D = $Sorted/Props/Chest
@onready var navigation: NavigationRegion2D = $Navigation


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


# --- Consultas de espaço ----------------------------------------------------

## O ponto está no piso e sem nada sólido em volta?
func is_free(at: Vector2, margin: float) -> bool:
	if not floor_area.grow(-margin).has_point(at):
		return false
	var circle := CircleShape2D.new()
	circle.radius = margin
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, at)
	query.collision_mask = WORLD
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## O ponto pedido ou o livre mais próximo dele, para ninguém nascer preso.
func safe_spot(at: Vector2, margin := 9.0) -> Vector2:
	if is_free(at, margin):
		return at
	for ring in range(1, 14):
		for turn in 12:
			var spot := at + Vector2.from_angle(turn * TAU / 12.0) * ring * 8.0
			if is_free(spot, margin):
				return spot
	return floor_area.get_center()


func random_spot(rng: RandomNumberGenerator, away: Vector2) -> Vector2:
	var area := floor_area.grow(-20.0)
	var best := area.get_center()
	for attempt in 24:
		var spot := area.position + Vector2(rng.randf(), rng.randf()) * area.size
		if is_free(spot, 9.0):
			best = spot
			if spot.distance_to(away) > 80.0:
				break
	return safe_spot(best)


## Paredes e pilares inteiros seguram tiros; caixões e vasos, não.
func sheltered(from: Vector2, to: Vector2) -> bool:
	var ray := PhysicsRayQueryParameters2D.create(from, to, SHOTS)
	return not get_world_2d().direct_space_state.intersect_ray(ray).is_empty()


func stops_shot(at: Vector2) -> bool:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = at
	query.collision_mask = SHOTS
	return not floor_area.grow(2.0).has_point(at) or not get_world_2d().direct_space_state.intersect_point(query, 1).is_empty()


func pillar_near(at: Vector2, distance: float) -> Node2D:
	for prop in props.get_children():
		if prop.is_in_group("pillars") and not prop.broken and prop.footprint().grow(distance - 8.0).has_point(at):
			return prop
	return null


func urns() -> Array[Node]:
	return props.get_children().filter(func(prop: Node) -> bool: return prop.is_in_group("urns") and not prop.broken)


# --- Navegação --------------------------------------------------------------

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


func bake_navigation() -> void:
	var mesh := NavigationPolygon.new()
	mesh.agent_radius = AGENT_RADIUS
	var source := NavigationMeshSourceGeometryData2D.new()
	source.add_traversable_outline(outline(floor_area))
	for area in solid_areas():
		source.add_obstruction_outline(outline(area))
	NavigationServer2D.bake_from_source_geometry_data(mesh, source)
	navigation.navigation_polygon = mesh


func outline(area: Rect2) -> PackedVector2Array:
	return PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end,
		Vector2(area.position.x, area.end.y)])
