extends Node2D
## Base de todo lugar com combate: consultas de espaço e malha de navegação.

const WORLD := 1
const SHOTS := 2
const AGENT_RADIUS := 7.0

@export var size := Vector2(512, 288)
@export var floor_area := Rect2(32, 80, 448, 160)

@onready var actors: Node2D = $Sorted/Actors
@onready var props: Node2D = $Sorted/Props
@onready var navigation: NavigationRegion2D = $Navigation


func spiked(_at: Vector2) -> bool:
	return false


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
## Sem lugar por perto, devolve "otherwise" ou o centro do piso.
func safe_spot(at: Vector2, margin := 9.0, otherwise := Vector2.INF) -> Vector2:
	if is_free(at, margin):
		return at
	for ring in range(1, 14):
		for turn in 12:
			var spot := at + Vector2.from_angle(turn * TAU / 12.0) * ring * 8.0
			if is_free(spot, margin):
				return spot
	return otherwise if otherwise.is_finite() else floor_area.get_center()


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

## Retângulos por onde ninguém passa.
func solid_areas() -> Array[Rect2]:
	return []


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
