extends Node

const Art := preload("res://scripts/chamber_art.gd")
signal changed
signal match_started
signal disconnected(reason: String)
signal target_hit(health: int)

const DEFAULT_PORT := 7000
const MAX_PLAYERS := 4
const TRAINING_TARGET := Art.TRAINING_TARGET

var roster: Dictionary = {}
var positions: Dictionary = {}
var connected := false
var hosting := false
var started := false
var endpoint := ""
var target_health := 3
var last_attack: Dictionary = {}


func _ready() -> void:
	multiplayer.peer_connected.connect(add_player)
	multiplayer.peer_disconnected.connect(remove_player)
	multiplayer.connected_to_server.connect(joined)
	multiplayer.connection_failed.connect(connection_failed)
	multiplayer.server_disconnected.connect(connection_lost)


func host(port: int) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(port, MAX_PLAYERS - 1)
	if result != OK:
		return result
	multiplayer.multiplayer_peer = peer
	hosting = true
	connected = true
	endpoint = "Porta UDP %d" % port
	add_player(1)
	return OK


func join(address: String, port: int) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(address, port)
	if result != OK:
		return result
	endpoint = "%s:%d" % [address, port]
	multiplayer.multiplayer_peer = peer
	return OK


func leave() -> void:
	var peer := multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	roster.clear()
	positions.clear()
	last_attack.clear()
	target_health = 3
	connected = false
	hosting = false
	started = false
	endpoint = ""


func joined() -> void:
	connected = true
	changed.emit()


func connection_failed() -> void:
	leave()
	disconnected.emit("Não foi possível entrar. Confira o endereço, a porta e a sala.")


func connection_lost() -> void:
	leave()
	disconnected.emit("A conexão com o anfitrião foi encerrada.")


func add_player(id: int) -> void:
	if not hosting:
		return
	roster[id] = {"class": "", "ready": false}
	publish_roster()


func remove_player(id: int) -> void:
	positions.erase(id)
	last_attack.erase(id)
	if hosting:
		roster.erase(id)
		publish_roster()


func publish_roster() -> void:
	if multiplayer.get_peers().size() > 0:
		receive_roster.rpc(roster)
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func receive_roster(state: Dictionary) -> void:
	roster = state
	changed.emit()


func select(class_id: String, ready: bool) -> void:
	if hosting:
		update_choice(1, class_id, ready)
	elif connected:
		request_choice.rpc_id(1, class_id, ready)


@rpc("any_peer", "call_remote", "reliable")
func request_choice(class_id: String, ready: bool) -> void:
	if hosting:
		update_choice(multiplayer.get_remote_sender_id(), class_id, ready)


func update_choice(id: int, class_id: String, ready: bool) -> void:
	if started or not roster.has(id) or not Profile.CLASSES.has(class_id):
		return
	roster[id] = {"class": class_id, "ready": ready}
	publish_roster()


func can_start() -> bool:
	if not hosting or started or roster.size() < 2:
		return false
	for player: Dictionary in roster.values():
		if not player.ready:
			return false
	return true


func start_match() -> void:
	if can_start():
		multiplayer.multiplayer_peer.refuse_new_connections = true
		begin_match.rpc()
		begin_match()


@rpc("authority", "call_remote", "reliable")
func begin_match() -> void:
	started = true
	Profile.slot = 0
	Profile.saved_run = {}
	Profile.active_class = roster[multiplayer.get_unique_id()]["class"]
	match_started.emit()


func send_position(point: Vector2, direction: Vector2, in_sanctuary: bool, attacking: bool) -> void:
	if hosting:
		relay_position(1, point, direction, in_sanctuary, attacking)
	elif connected:
		request_position.rpc_id(1, point, direction, in_sanctuary, attacking)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func request_position(point: Vector2, direction: Vector2, in_sanctuary: bool, attacking: bool) -> void:
	if hosting:
		relay_position(multiplayer.get_remote_sender_id(), point, direction, in_sanctuary, attacking)


func relay_position(id: int, point: Vector2, direction: Vector2, in_sanctuary: bool,
		attacking: bool) -> void:
	if not started or not roster.has(id) or not Geometry2D.is_point_in_polygon(point, Art.WALKABLE):
		return
	if not direction.is_finite():
		return
	receive_position(id, point, direction.normalized(), in_sanctuary, attacking)
	if multiplayer.get_peers().size() > 0:
		receive_position.rpc(id, point, direction.normalized(), in_sanctuary, attacking)


@rpc("authority", "call_remote", "unreliable_ordered")
func receive_position(id: int, point: Vector2, direction: Vector2, in_sanctuary: bool,
		attacking: bool) -> void:
	if id != multiplayer.get_unique_id() and roster.has(id):
		positions[id] = {"point": point, "direction": direction, "sanctuary": in_sanctuary,
			"attacking": attacking}


func strike_target(point: Vector2, direction: Vector2) -> void:
	if hosting:
		apply_strike(1, point, direction)
	elif connected:
		request_strike.rpc_id(1, point, direction)


@rpc("any_peer", "call_remote", "reliable")
func request_strike(point: Vector2, direction: Vector2) -> void:
	if hosting:
		var id := multiplayer.get_remote_sender_id()
		var state: Dictionary = positions.get(id, {})
		if not state.is_empty() and not state.sanctuary and state.point.distance_to(point) <= 36.0:
			apply_strike(id, point, direction)


func apply_strike(id: int, point: Vector2, direction: Vector2) -> void:
	if not started or target_health <= 0 or not roster.has(id) or not direction.is_finite():
		return
	var now := Time.get_ticks_msec()
	if now - int(last_attack.get(id, -1000)) < 200:
		return
	var offset := TRAINING_TARGET - point
	var reach: float = Profile.CLASSES[roster[id]["class"]].reach
	if not point.is_finite() or offset.length() >= reach:
		return
	if offset.length() >= 5.0 and direction.normalized().dot(offset.normalized()) <= 0.25:
		return
	last_attack[id] = now
	update_target.rpc(target_health - 1)
	update_target(target_health - 1)


@rpc("authority", "call_remote", "reliable")
func update_target(health: int) -> void:
	target_health = health
	target_hit.emit(health)
