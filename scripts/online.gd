extends Node
## Sala online: quem está nela, início e viagens do grupo, e o canal da cripta.
## O anfitrião decide tudo; os outros pedem e recebem o resultado.

signal changed
signal match_started
signal disconnected(reason: String)
signal target_hit(health: int)
signal target_mended
## O grupo inteiro mudou de lugar: "sanctuary" ou "crypt".
signal travelled(place: String)
## Canal da cripta. Do anfitrião para todos: aviso garantido e retrato contínuo.
signal told(kind: String, data: Variant)
signal streamed(data: PackedByteArray)
## De um convidado para o anfitrião: pedido garantido e direção contínua.
signal asked(id: int, kind: String, data: Variant)
signal steered(id: int, step: int, wish: Vector2)

const Art := preload("res://scripts/chamber_art.gd")
const Classes := preload("res://scripts/classes.gd")
const Bag := preload("res://scripts/bag.gd")
const FONT := preload("res://assets/fonts/hollow_pixel.fnt")
const DEFAULT_PORT := 7000
const MAX_PLAYERS := 4
## Muda sempre que a conversa entre os jogos muda; versões diferentes não se misturam.
const PROTOCOL := 2
const NAME_LENGTH := 12
const JOIN_LIMIT := 8.0
const COUNTDOWN := 3.0
const MEND_TIME := 3.0
const TRAINING_TARGET := Art.TRAINING_TARGET

## Por jogador: "class", "ready", "name", "skin", "hero", "bag" e "playing".
var roster: Dictionary = {}
var positions: Dictionary = {}
var connected := false
var hosting := false
var started := false
var endpoint := ""
var target_health := 3
var last_attack: Dictionary = {}
## Onde o grupo está.
var place := "sanctuary"
## Save de onde veio o herói desta tela; 0 é um herói novo, que não é guardado.
var source_slot := 0
## Só no anfitrião: como cada herói saiu da cripta, para a próxima entrada.
var kept: Dictionary = {}
## Contagem para o grupo partir e quem a começou.
var departure := 0.0
var caller := ""
var joining := 0.0
var mending := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(peer_arrived)
	multiplayer.peer_disconnected.connect(remove_player)
	multiplayer.connected_to_server.connect(joined)
	multiplayer.connection_failed.connect(connection_failed)
	multiplayer.server_disconnected.connect(connection_lost)


func _process(delta: float) -> void:
	if joining > 0.0:
		joining -= delta
		if joining <= 0.0:
			connection_failed()
	if departure > 0.0:
		departure = maxf(0.0, departure - delta)
		if departure <= 0.0 and hosting:
			go("crypt")
	if mending > 0.0:
		mending -= delta
		if mending <= 0.0 and hosting and started:
			mend_target.rpc()
			mend_target()


# --- Conexão ----------------------------------------------------------------

func host(port: int) -> Error:
	leave()
	source_slot = 0
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(port, MAX_PLAYERS - 1)
	if result != OK:
		return result
	multiplayer.multiplayer_peer = peer
	hosting = true
	connected = true
	endpoint = "%s:%d" % [local_address(), port]
	add_player(1, Profile.player_name)
	return OK


func join(address: String, port: int) -> Error:
	leave()
	source_slot = 0
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(address, port)
	if result != OK:
		return result
	endpoint = "%s:%d" % [address, port]
	joining = JOIN_LIMIT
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
	kept.clear()
	target_health = 3
	connected = false
	hosting = false
	started = false
	endpoint = ""
	place = "sanctuary"
	departure = 0.0
	joining = 0.0
	mending = 0.0


## Endereço deste computador na rede local, para passar aos amigos.
static func local_address() -> String:
	var best := "127.0.0.1"
	for address in IP.get_local_addresses():
		if address.begins_with("192.168."):
			return address
		if address.begins_with("10.") or (address.begins_with("172.") and int(address.get_slice(".", 1)) in range(16, 32)):
			best = address
	return best


## Tempo de ida e volta até o anfitrião, em milésimos; -1 para o próprio anfitrião.
func ping() -> int:
	var peer := multiplayer.multiplayer_peer
	if hosting or not connected or not peer is ENetMultiplayerPeer:
		return -1
	var link: ENetPacketPeer = peer.get_peer(1)
	return roundi(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)) if link else -1


## Uma queda sem aviso é percebida em poucos segundos.
func watch_peer(id: int) -> void:
	var link: ENetPacketPeer = multiplayer.multiplayer_peer.get_peer(id)
	if link:
		link.set_timeout(32, 5000, 10000)


func peer_arrived(id: int) -> void:
	if hosting or id == 1:
		watch_peer(id)


func joined() -> void:
	joining = 0.0
	connected = true
	hello.rpc_id(1, PROTOCOL, Profile.player_name)
	changed.emit()


func connection_failed() -> void:
	leave()
	disconnected.emit("Não foi possível entrar. Confira o endereço, a porta e a sala.")


func connection_lost() -> void:
	leave()
	disconnected.emit("A conexão com o anfitrião foi encerrada.")


## Primeira mensagem de quem entra. Sem ela, ninguém ganha lugar na sala.
@rpc("any_peer", "call_remote", "reliable")
func hello(protocol: int, title: String) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	if protocol != PROTOCOL:
		refuse.rpc_id(id, "O anfitrião usa outra versão do jogo. Atualizem os dois.")
	elif not roster.has(id):
		add_player(id, title)


@rpc("authority", "call_remote", "reliable")
func refuse(reason: String) -> void:
	leave()
	disconnected.emit(reason)


# --- Sala -------------------------------------------------------------------

func add_player(id: int, title: String) -> void:
	roster[id] = {"class": "", "ready": false, "name": unique_name(title), "playing": false}
	publish_roster()


## Só letras que a fonte do jogo desenha, em tamanho que cabe na tela.
static func clean_name(value: String) -> String:
	var result := ""
	for letter in value.strip_edges():
		if letter == " " or FONT.has_char(letter.unicode_at(0)):
			result += letter
	return result.left(NAME_LENGTH).strip_edges()


func unique_name(value: String) -> String:
	var base := clean_name(value)
	if base.is_empty():
		base = "Jogador"
	var result := base
	var number := 2
	while roster.values().any(func(player: Dictionary) -> bool: return player.get("name", "") == result):
		result = "%s %d" % [base.left(NAME_LENGTH - 2), number]
		number += 1
	return result


func player_name(id: int) -> String:
	return roster.get(id, {}).get("name", "Jogador")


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
	for id: int in positions.keys():
		if not roster.has(id):
			positions.erase(id)
	changed.emit()


## O que os outros precisam saber do herói desta tela.
func my_card(class_id: String) -> Dictionary:
	var card := {"skin": Profile.worn_skin(class_id).id, "hero": {}, "bag": {}}
	var data := Profile.read_slot(source_slot)
	if data.get("class") == class_id:
		card.hero = Classes.clean(class_id, Profile.saved_hero(data))
		card.bag = data.get("bag", data.get("crypt", {}))
	return card


## Escolhe a classe. "slot" traz o herói de um save; 0 começa um novo.
func select(class_id: String, ready: bool, slot := source_slot) -> void:
	if not Profile.CLASSES.has(class_id):
		return
	source_slot = slot if Profile.read_slot(slot).get("class") == class_id else 0
	if hosting:
		update_choice(1, class_id, ready, my_card(class_id))
	elif connected:
		request_choice.rpc_id(1, class_id, ready, my_card(class_id))


@rpc("any_peer", "call_remote", "reliable")
func request_choice(class_id: String, ready: bool, card: Dictionary) -> void:
	if hosting:
		update_choice(multiplayer.get_remote_sender_id(), class_id, ready, card)


func update_choice(id: int, class_id: String, ready: bool, card := {}) -> void:
	if not roster.has(id) or not Profile.CLASSES.has(class_id) or roster[id].get("playing", false):
		return
	var bag := Bag.new()
	bag.restore(card.get("bag"))
	roster[id].merge({"class": class_id, "ready": ready, "skin": str(card.get("skin", "")),
		"hero": Classes.clean(class_id, card.get("hero")), "bag": bag.snapshot()}, true)
	# Com a partida em curso, quem confirma entra na hora.
	var late: bool = started and ready
	roster[id].playing = late
	publish_roster()
	if late:
		begin_match.rpc_id(id, place)


func can_start() -> bool:
	if not hosting or started or roster.size() < 2:
		return false
	for player: Dictionary in roster.values():
		if not player.ready:
			return false
	return true


func start_match() -> void:
	if can_start():
		for player: Dictionary in roster.values():
			player.playing = true
		publish_roster()
		begin_match.rpc(place)
		begin_match(place)


@rpc("authority", "call_remote", "reliable")
func begin_match(where: String) -> void:
	started = true
	place = where
	var mine: Dictionary = roster[multiplayer.get_unique_id()]
	Profile.slot = 0
	Profile.active_class = mine["class"]
	Profile.saved_run = {"hero": mine.get("hero", {}), "bag": mine.get("bag", {})}
	match_started.emit()


## A sala em que se está já tem uma partida em curso?
func started_there() -> bool:
	return not started and not players().is_empty()


## Quem está jogando, na ordem de entrada.
func players() -> Array:
	return roster.keys().filter(func(id: int) -> bool: return roster[id].get("playing", false))


# --- Viagens do grupo -------------------------------------------------------

## Chama todos para a cripta; a partida sai depois de uma contagem.
func call_party() -> void:
	if hosting:
		gather(1)
	elif connected:
		request_party.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func request_party() -> void:
	if hosting:
		gather(multiplayer.get_remote_sender_id())


func gather(id: int) -> void:
	if started and place == "sanctuary" and departure <= 0.0 and players().has(id):
		announce.rpc(player_name(id))
		announce(player_name(id))


@rpc("authority", "call_remote", "reliable")
func announce(title: String) -> void:
	caller = title
	departure = COUNTDOWN


## Só o anfitrião: leva o grupo inteiro.
func go(where: String) -> void:
	travel.rpc(where)
	travel(where)


@rpc("authority", "call_remote", "reliable")
func travel(where: String) -> void:
	place = where
	departure = 0.0
	positions.clear()
	if started:
		travelled.emit(where)


## Muda o lugar sem puxar ninguém: cada um volta quando acabar de ver o final.
@rpc("authority", "call_remote", "reliable")
func settle(where: String) -> void:
	place = where
	if hosting:
		settle.rpc(where)


# --- Canal da cripta --------------------------------------------------------

func tell(kind: String, data: Variant = null, id := 0) -> void:
	if multiplayer.get_peers().is_empty():
		return
	if id:
		receive_word.rpc_id(id, kind, data)
	else:
		receive_word.rpc(kind, data)


@rpc("authority", "call_remote", "reliable", 1)
func receive_word(kind: String, data: Variant) -> void:
	told.emit(kind, data)


func stream(data: PackedByteArray) -> void:
	if not multiplayer.get_peers().is_empty():
		receive_stream.rpc(data)


@rpc("authority", "call_remote", "unreliable_ordered", 2)
func receive_stream(data: PackedByteArray) -> void:
	streamed.emit(data)


func ask(kind: String, data: Variant = null) -> void:
	if connected and not hosting:
		receive_ask.rpc_id(1, kind, data)


@rpc("any_peer", "call_remote", "reliable", 1)
func receive_ask(kind: String, data: Variant) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and started and players().has(id):
		asked.emit(id, kind, data)


func steer(step: int, wish: Vector2) -> void:
	if connected and not hosting:
		receive_steer.rpc_id(1, step, wish)


@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func receive_steer(step: int, wish: Vector2) -> void:
	var id := multiplayer.get_remote_sender_id()
	if hosting and started and wish.is_finite() and players().has(id):
		steered.emit(id, step, wish.limit_length(1.0))


# --- Santuário e treino -----------------------------------------------------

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
	if not started or not players().has(id) or not Geometry2D.is_point_in_polygon(point, Art.WALKABLE):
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
	if target_health <= 0:
		mending = MEND_TIME


@rpc("authority", "call_remote", "reliable")
func update_target(health: int) -> void:
	target_health = health
	target_hit.emit(health)


## Um boneco novo entra no lugar do quebrado.
@rpc("authority", "call_remote", "reliable")
func mend_target() -> void:
	target_health = 3
	target_mended.emit()
