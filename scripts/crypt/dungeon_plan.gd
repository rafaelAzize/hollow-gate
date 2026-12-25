extends RefCounted
## Mapa da masmorra: quais salas existem e como as portas se ligam.
## Hoje a Fase 1 é montada à mão; um gerador futuro só precisa devolver o mesmo formato.

const OPPOSITE := {"north": "south", "south": "north"}
const PHASE_ONE := [
	"res://scenes/crypt/rooms/room_1.tscn", "res://scenes/crypt/rooms/room_2.tscn",
	"res://scenes/crypt/rooms/room_3.tscn", "res://scenes/crypt/rooms/room_4.tscn",
	"res://scenes/crypt/rooms/room_5.tscn",
]

var run_seed := 0
## Cada sala: {"scene": caminho, "doors": {lado: índice da sala vizinha}}.
var rooms: Array[Dictionary] = []


static func phase_one(seed_value: int) -> RefCounted:
	var plan := new()
	plan.run_seed = seed_value
	for index in PHASE_ONE.size():
		var doors := {}
		if index > 0:
			doors["south"] = index - 1
		if index + 1 < PHASE_ONE.size():
			doors["north"] = index + 1
		plan.rooms.append({"scene": PHASE_ONE[index], "doors": doors})
	return plan


func neighbour(index: int, side: String) -> int:
	return rooms[index].doors.get(side, -1)


func boss_index() -> int:
	return rooms.size() - 1


## Salas alcançáveis a partir da primeira.
func reachable() -> Array[int]:
	var seen: Array[int] = [0]
	var cursor := 0
	while cursor < seen.size():
		for next: int in rooms[seen[cursor]].doors.values():
			if not seen.has(next):
				seen.append(next)
		cursor += 1
	return seen


## Lista de problemas; vazia significa um mapa jogável.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if rooms.is_empty():
		found.append("mapa sem salas")
		return found
	for index in rooms.size():
		for side: String in rooms[index].doors:
			var other: int = rooms[index].doors[side]
			if other < 0 or other >= rooms.size():
				found.append("sala %d: porta %s sem destino" % [index, side])
			elif rooms[other].doors.get(OPPOSITE[side], -1) != index:
				found.append("salas %d e %d: portas incompatíveis" % [index, other])
	if not found.is_empty():
		return found
	var open := reachable()
	for index in rooms.size():
		if not open.has(index):
			found.append("sala %d inacessível" % index)
	return found
