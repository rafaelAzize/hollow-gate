extends "res://scripts/crypt/arena.gd"
## Mapa da fronteira: terreno em camadas, objetos, bandos e pontos de coleta.

## Área segura do acampamento.
@export var camp := Rect2()
## Regiões com nome: retângulo → título.
@export var regions: Dictionary[Rect2, String] = {}

@onready var merchant: StaticBody2D = $Sorted/Props/Merchant
@onready var portal: StaticBody2D = $Sorted/Props/Portal
@onready var spawns: Array[Node] = $Spawns.get_children()

var harvests: Array[Node] = []
var tall: Array[Node] = []


func _ready() -> void:
	for prop in props.get_children():
		if prop.is_in_group("harvest"):
			harvests.append(prop)
		elif prop.is_in_group("tall"):
			tall.append(prop)
	# A malha vem pronta na cena; apague-a do nó Navigation para refazer após editar o mapa.
	if navigation.navigation_polygon == null:
		bake_navigation()


func entry_point() -> Vector2:
	return portal.position + Vector2(0, 34)


## Lugar para recomeçar depois de uma queda.
func camp_point() -> Vector2:
	return $CampPoint.position


func at_portal(at: Vector2) -> bool:
	return absf(at.x - portal.position.x) < 16.0 and absf(at.y - portal.position.y) < 15.0


func region_at(at: Vector2) -> String:
	for area: Rect2 in regions:
		if area.has_point(at):
			return regions[area]
	return ""


func advance(delta: float, viewer: Vector2) -> void:
	merchant.advance(delta, viewer)
	for node in harvests:
		node.advance(delta)
	# Copas ficam translúcidas para não esconder quem passa atrás.
	for tree in tall:
		var gap: Vector2 = viewer - tree.position
		var behind: bool = absf(gap.x) < 20.0 and gap.y < 0.0 and gap.y > -tree.get_meta("height", 60.0)
		tree.modulate.a = move_toward(tree.modulate.a, 0.45 if behind else 1.0, delta * 4.0)


## Segundos que faltam para cada coleta e cada bando voltarem.
func waits() -> Dictionary:
	var left := {}
	for node in harvests:
		if node.regrow > 0.0:
			left[String(node.name)] = node.regrow
	for point in spawns:
		if point.rest > 0.0:
			left[String(point.name)] = point.rest
	return left


func restore_waits(saved: Variant, away: float) -> void:
	if not saved is Dictionary:
		return
	for list: Array in [harvests, spawns]:
		for node: Node in list:
			var left: Variant = saved.get(String(node.name))
			if left is float or left is int:
				node.set("rest" if node in spawns else "regrow", clampf(left - away, 0.0, 200.0))


func harvest_near(at: Vector2) -> Node2D:
	var best: Node2D = null
	for node: Node2D in harvests:
		var gap := node.position.distance_to(at)
		if gap < node.REACH and node.ready_to_gather() and (best == null or gap < best.position.distance_to(at)):
			best = node
	return best


func urns() -> Array[Node]:
	return []


## Água vira faixas por linha; objetos entram com a própria base.
func solid_areas() -> Array[Rect2]:
	var areas: Array[Rect2] = []
	var water: TileMapLayer = $Water
	var rows := {}
	for cell in water.get_used_cells():
		rows.get_or_add(cell.y, []).append(cell.x)
	for y: int in rows:
		var line: Array = rows[y]
		line.sort()
		var start: int = line[0]
		for index in line.size():
			if index == line.size() - 1 or line[index + 1] != line[index] + 1:
				areas.append(Rect2(start * 16, y * 16, (line[index] - start + 1) * 16, 16))
				if index < line.size() - 1:
					start = line[index + 1]
	for prop in props.get_children():
		for child in prop.get_children():
			if child is CollisionShape2D:
				var extent: Vector2 = child.shape.size
				areas.append(Rect2(prop.position + child.position - extent / 2.0, extent))
	return areas
