extends RefCounted
## Verdade única da partida: estado das salas, baús e contagens.
## Só este objeto muda esses valores, para uma autoridade de rede poder assumi-lo depois.

signal room_changed(index: int, state: int)

enum Room { UNVISITED, COMBAT, CLEARED }

const MAX_PLAYERS := 4
const Plan := preload("res://scripts/crypt/dungeon_plan.gd")

var plan: Plan
var current := 0
var rooms: Array[int] = []
var chests: Array[bool] = []
var kills := 0
var deaths := 0
var seconds := 0.0


func _init(seed_value: int) -> void:
	plan = Plan.phase_one(seed_value)
	for index in plan.rooms.size():
		rooms.append(Room.UNVISITED)
		chests.append(false)


func set_room(index: int, value: int) -> void:
	if rooms[index] == value:
		return
	rooms[index] = value
	room_changed.emit(index, value)


## Em combate não é salvo: ao voltar, a sala recomeça.
func snapshot() -> Dictionary:
	return {"seed": plan.run_seed, "stage": current, "kills": kills, "deaths": deaths, "seconds": seconds,
		"rooms": rooms.map(func(value: int) -> int: return Room.CLEARED if value == Room.CLEARED else Room.UNVISITED),
		"chests": chests.duplicate()}


func restore(data: Dictionary) -> void:
	current = clampi(data.get("stage", 0), 0, rooms.size() - 1)
	kills = maxi(data.get("kills", 0), 0)
	deaths = maxi(data.get("deaths", 0), 0)
	seconds = maxf(data.get("seconds", 0.0), 0.0)
	var saved_rooms: Array = data.get("rooms", [])
	var saved_chests: Array = data.get("chests", [])
	for index in rooms.size():
		if index < saved_rooms.size():
			rooms[index] = Room.CLEARED if saved_rooms[index] == Room.CLEARED else Room.UNVISITED
		if index < saved_chests.size():
			chests[index] = bool(saved_chests[index]) and rooms[index] == Room.CLEARED
