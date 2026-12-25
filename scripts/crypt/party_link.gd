extends Node
## Liga a cripta de cada jogador à do anfitrião.
## O anfitrião simula tudo e envia retratos da sala; os convidados enviam intenções,
## desenham o que recebem e adiantam só o próprio movimento, para o controle responder na hora.

const HERO := preload("res://scenes/crypt/hero.tscn")
const Shot := preload("res://scripts/crypt/shot.gd")
const Pickup := preload("res://scripts/crypt/pickup.gd")
const Gate := preload("res://scripts/hollow_gate.gd")
const Classes := preload("res://scripts/classes.gd")
const State := preload("res://scripts/crypt/dungeon_state.gd").Room
## Um retrato a cada tantos passos da física: vinte por segundo.
const BEAT := 3
const ACTIONS := [&"attack", &"dash", &"special", &"bomb", &"potion"]
const HERO_FIELDS := ["facing", "looking_left", "walking", "health", "max_health", "energy", "max_energy",
	"dash_time", "dash_direction", "swing_time", "swing_length", "combo", "special_time", "rush_time", "rush_course", "rush_speed",
	"rush_damage", "leaping", "barrier", "guard", "rally", "invulnerable", "hurt_time", "fallen", "revive",
	"potions", "bombs", "level", "xp"]
const FOE_FIELDS := ["state", "clock", "left", "health", "max_health", "flash", "alive", "ailments"]
## O que o desenho de alguns inimigos usa além do comum.
const FOE_EXTRAS := {"guardian": ["aim", "furious"], "altar": ["volley"]}
const HERO_TIMERS := ["dash_time", "swing_time", "special_time", "rush_time", "invulnerable", "hurt_time", "guard", "rally"]
## Distância a partir da qual o ator aparece direto no lugar novo.
const JUMP := 60.0
## Diferença normal entre o que se adiantou e o que o anfitrião viu.
const SLACK := 5.0
const RESEND := 0.5
const SILENCE := 0.6
const ARRIVAL_LIMIT := 6.0

var crypt: Node2D
var field: Node2D
var host := false
## Número da visita à sala atual: retratos e avisos de outra são ignorados.
var visit := 0
var beat := 0
## Heróis por jogador.
var mates: Dictionary = {}
# Só no anfitrião:
var arrived: Dictionary = {}
var steps: Dictionary = {}
var heard: Dictionary = {}
# Só nos convidados:
var ready_here := false
var calling := 0.0
var step_count := 0
var trail: Dictionary = {}
var goals: Dictionary = {}
var foes: Dictionary = {}
var shots: Dictionary = {}
var items: Dictionary = {}
var dash_guess := 0.0
var last_wish := Vector2.ZERO


## Sons do combate no anfitrião: tocam aqui e são anotados para os outros.
class Echo extends Node:
	var real: Node
	var field: Node2D

	func play(id: String, offset := 0.0) -> void:
		real.play(id, offset)
		if id != "step":
			field.note(&"sound", [id, offset])

	func attack(class_id: String, mine := true) -> void:
		real.attack(class_id, mine)


func setup(owner_scene: Node2D) -> void:
	crypt = owner_scene
	field = crypt.field
	host = Online.hosting
	Online.changed.connect(sync_party)
	if host:
		var echo := Echo.new()
		echo.real = crypt.sounds
		echo.field = field
		add_child(echo)
		field.sounds = echo
		field.recording = true
		Online.asked.connect(answer)
		Online.steered.connect(steer)
		arrived[1] = true
	else:
		Online.told.connect(hear)
		Online.streamed.connect(see)


# --- Heróis do grupo --------------------------------------------------------

func make_hero(id: int) -> Node2D:
	var info: Dictionary = Online.roster[id]
	var hero: Node2D = HERO.instantiate()
	hero.seat = id
	hero.title = Online.player_name(id)
	hero.mine = id == multiplayer.get_unique_id()
	hero.prepare(info["class"])
	hero.look = Profile.skin_sheet(info["class"], info.get("skin", ""))
	var past: Dictionary = Online.kept.get(id, info)
	hero.carry(past.get("bag"))
	hero.restore(Classes.clean(info["class"], past.get("hero")))
	mates[id] = hero
	field.add_hero(hero)
	return hero


## Inclui quem entrou e tira quem saiu.
func sync_party() -> void:
	if not Online.started or crypt.mode in ["ending", "gone"]:
		return
	var present := Online.players()
	for id: int in mates.keys():
		if not present.has(id):
			var gone: Node2D = mates[id]
			mates.erase(id)
			crypt.show_notice("%s SAIU DO GRUPO" % gone.title.to_upper(), 2.5)
			crypt.checkpoints.erase(id)
			field.remove_hero(gone)
	for id: int in present:
		if not mates.has(id):
			var hero := make_hero(id)
			if crypt.room:
				crypt.room.actors.add_child(hero)
				hero.settle(crypt.room.safe_spot(crypt.hero.position))
				if host:
					crypt.checkpoints[id] = crypt.supplies(hero)
				crypt.show_notice("%s ENTROU NO GRUPO" % hero.title.to_upper(), 2.5)


# --- Anfitrião --------------------------------------------------------------

func everyone_here() -> bool:
	return Online.players().all(func(id: int) -> bool: return arrived.has(id))


func answer(id: int, kind: String, data: Variant) -> void:
	if crypt.mode in ["ending", "gone"]:
		return
	match kind:
		"arrived":
			arrived[id] = true
			sync_party()
			if crypt.room and crypt.mode != "leave":
				Online.tell("room", room_card(), id)
		"act":
			if mates.has(id) and crypt.mode == "play":
				if not data is Array or data.size() != 2 or not data[0] is StringName \
						or not data[1] is Vector2 or not data[1].is_finite():
					return
				# A direção vem junto: o pedido pode chegar antes do último movimento.
				mates[id].wish = data[1].limit_length(1.0)
				if ACTIONS.has(data[0]):
					mates[id].request(data[0])
				elif data[0] == &"interact":
					crypt.open_chest(mates[id])
		"skip":
			crypt.end_scene()
		"subclass":
			if mates.has(id) and data is String and mates[id].can_choose() \
					and Classes.is_pair(mates[id].class_id, data):
				crypt.name_subclass(mates[id], data)


func steer(id: int, step: int, wish: Vector2) -> void:
	if mates.has(id):
		mates[id].wish = wish
		steps[id] = step
		heard[id] = 0.0


## Quem para de responder fica parado, em vez de seguir andando sozinho.
func watch(delta: float) -> void:
	for id: int in heard:
		heard[id] += delta
		if heard[id] > SILENCE and mates.has(id):
			mates[id].wish = Vector2.ZERO


func room_card() -> Dictionary:
	return {"visit": visit, "side": crypt.entered_by, "state": crypt.room.state, "dungeon": crypt.dungeon.snapshot()}


func announce_room() -> void:
	visit += 1
	field.tape.clear()
	Online.tell("room", room_card())


func broadcast() -> void:
	if not field.tape.is_empty():
		Online.tell("tape", [visit, field.tape.duplicate()])
		field.tape.clear()
	beat += 1
	if beat % BEAT == 0:
		Online.stream(pack())


func pack() -> PackedByteArray:
	var heroes := {}
	for id: int in mates:
		var hero: Node2D = mates[id]
		heroes[id] = [steps.get(id, 0), hero.position, hero.subclass, hero.bag.coins, hero.powers.stealth,
			hero.powers.stacks, HERO_FIELDS.map(func(key: String) -> Variant: return hero.get(key))]
	var beasts := []
	for foe: Node2D in field.foes:
		beasts.append([foe.serial, foe.kind, foe.position, foe.target.seat if foe.target else 0,
			FOE_FIELDS.map(func(key: String) -> Variant: return foe.get(key)),
			FOE_EXTRAS.get(foe.kind, []).map(func(key: String) -> Variant: return foe.get(key))])
	var flying := []
	for shot: Node2D in field.orbs + field.bolts:
		flying.append([shot.serial, shot.position, shot.velocity, shot.time, shot.hostile, shot.look, shot.size])
	var loose := []
	for item: Node2D in field.bombs + field.hearts + field.treasure:
		loose.append([item.serial, item.position, item.time, item.bomb, item.coins, item.from, item.to])
	var areas := []
	for zone: Dictionary in field.zones:
		if zone.style != "":
			areas.append(flat_zone(zone))
	var room: Node2D = crypt.room
	var data := [visit, crypt.mode, crypt.mode_clock, room.state, room.clock, room.chest.state, broken_props(),
		crypt.dungeon.seconds, crypt.dungeon.kills, crypt.dungeon.deaths, field.elapsed, crypt.gathering,
		heroes, beasts, flying, loose, areas]
	return var_to_bytes(data).compress(FileAccess.COMPRESSION_DEFLATE)


## A área sem as partes que só o anfitrião usa.
func flat_zone(zone: Dictionary) -> Dictionary:
	var flat := {"owner": zone.owner.seat, "follow": zone.has("follow")}
	for key: String in ["at", "radius", "life", "time", "style", "tint", "aim", "swing"]:
		if zone.has(key):
			flat[key] = zone[key]
	return flat


## Um bit por pilar ou vaso quebrado, na ordem da cena.
func broken_props() -> int:
	var mask := 0
	var index := 0
	for prop: Node in crypt.room.props.get_children():
		if "broken" in prop:
			mask |= int(prop.broken) << index
			index += 1
	return mask


# --- Convidado --------------------------------------------------------------

func hear(kind: String, data: Variant) -> void:
	match kind:
		"room":
			if data.visit != visit:
				crypt.guest_room(data)
		"tape":
			if ready_here and data[0] == visit:
				for entry: Array in data[1]:
					replay(entry[0], entry[1])
		"ending":
			if not crypt.mode in ["ending", "gone"]:
				crypt.show_ending()


func replay(action: StringName, values: Array) -> void:
	match action:
		&"sound":
			crypt.sounds.play(values[0], values[1])
		&"swing":
			if mates.has(values[0]):
				crypt.sounds.attack(mates[values[0]].class_id, mates[values[0]].mine)
		&"quake", &"rumble":
			var who: int = values.pop_back()
			if who == 0 or who == multiplayer.get_unique_id():
				field.callv(action, values)
		&"music":
			crypt.sounds.enter_room(values[0])
		&"notice":
			crypt.show_notice(values[0], values[1])
		&"hush":
			field.waves.clear()
		&"effect", &"burst", &"damage_text", &"word", &"lightning", &"ring_wave", &"shockwave":
			field.callv(action, values)


## Chamado quando a sala nova já está montada.
func enter_visit(number: int) -> void:
	visit = number
	ready_here = true
	trail.clear()
	goals.clear()
	foes.clear()
	shots.clear()
	items.clear()
	dash_guess = 0.0


func see(bytes: PackedByteArray) -> void:
	if not ready_here or crypt.opening or crypt.mode in ["ending", "gone"]:
		return
	var data: Variant = bytes_to_var(bytes.decompress_dynamic(1 << 20, FileAccess.COMPRESSION_DEFLATE))
	if not data is Array or data[0] != visit:
		return
	var room: Node2D = crypt.room
	if crypt.mode != data[1]:
		crypt.guest_mode(data[1])
	crypt.mode_clock = data[2]
	if absf(room.clock - data[4]) > 0.12:
		room.advance(data[4] - room.clock)
	if room.state != data[3]:
		crypt.guest_state(data[3])
	if room.chest.state != data[5]:
		room.chest.set_state(data[5])
	break_props(data[6])
	crypt.dungeon.seconds = data[7]
	crypt.dungeon.kills = data[8]
	crypt.dungeon.deaths = data[9]
	if absf(field.elapsed - data[10]) > 0.2:
		field.elapsed = data[10]
	crypt.gathering = data[11]
	for id: int in data[12]:
		if mates.has(id):
			see_hero(mates[id], data[12][id])
	see_foes(data[13])
	see_shots(data[14])
	see_items(data[15])
	field.zones.clear()
	for area: Dictionary in data[16]:
		if mates.has(area.owner):
			var owner_hero: Node2D = mates[area.owner]
			area.owner = owner_hero
			if area.follow:
				area.follow = owner_hero
			else:
				area.erase("follow")
			field.zones.append(area)


func see_hero(hero: Node2D, row: Array) -> void:
	var own_facing: Vector2 = hero.facing
	var own_left: bool = hero.looking_left
	for index in HERO_FIELDS.size():
		var key: String = HERO_FIELDS[index]
		# A esquiva desta tela é adiantada; a do anfitrião chegaria atrasada e a repetiria.
		if not (hero.mine and key in ["dash_time", "dash_direction"]):
			hero.set(key, row[6][index])
	if hero.subclass != row[2]:
		hero.take_subclass(row[2])
	hero.bag.coins = row[3]
	hero.powers.stealth = row[4]
	hero.powers.stacks = row[5]
	if hero.mine and foresees(hero):
		if not busy(hero):
			hero.facing = own_facing
			hero.looking_left = own_left
		correct(hero, row[0], row[1])
		return
	if not goals.has(hero.seat) or hero.position.distance_to(row[1]) > JUMP:
		hero.position = row[1]
	goals[hero.seat] = row[1]


## Compara o lugar visto pelo anfitrião com o que esta tela tinha adiantado naquele passo.
func correct(hero: Node2D, step: int, truth: Vector2) -> void:
	if not trail.has(step):
		if hero.position.distance_to(truth) > JUMP:
			hero.position = truth
		return
	var error: Vector2 = truth - trail[step]
	for old: int in trail.keys():
		if old < step:
			trail.erase(old)
	if error.length() > JUMP:
		hero.position = truth
		trail.clear()
		return
	var share := 0.35 if error.length() > SLACK and dash_guess <= 0.0 else 0.08
	hero.position += error * share
	for old: int in trail:
		trail[old] += error * share


func busy(hero: Node2D) -> bool:
	return hero.swing_time > 0.0 or hero.special_time > 0.0 or hero.rush_time > 0.0


func foresees(hero: Node2D) -> bool:
	return crypt.mode == "play" and not hero.fallen


func see_foes(rows: Array) -> void:
	var seen := {}
	for row: Array in rows:
		var id: int = row[0]
		seen[id] = true
		var foe: Node2D = foes.get(id)
		if foe == null:
			foe = field.make_foe(row[1])
			foe.serial = id
			foe.position = row[2]
			crypt.room.actors.add_child(foe)
			foes[id] = foe
			field.foes.append(foe)
			if row[1] == "guardian":
				crypt.boss = foe
		if foe.position.distance_to(row[2]) > JUMP:
			foe.position = row[2]
		foe.set_meta("goal", row[2])
		foe.target = mates.get(row[3])
		for index in FOE_FIELDS.size():
			foe.set(FOE_FIELDS[index], row[4][index])
		var extras: Array = FOE_EXTRAS.get(row[1], [])
		for index in extras.size():
			foe.set(extras[index], row[5][index])
		if not foe.alive:
			foe.collision_layer = 0
	forget(foes, seen, [field.foes])


func see_shots(rows: Array) -> void:
	var seen := {}
	for row: Array in rows:
		var id: int = row[0]
		seen[id] = true
		var shot: Node2D = shots.get(id)
		if shot == null:
			shot = field.add_shot(row[1], row[2], 0)
			shot.hostile = row[4]
			shot.look = row[5]
			shot.size = row[6]
			shots[id] = shot
			(field.orbs if shot.hostile else field.bolts).append(shot)
		shot.position = row[1]
		shot.velocity = row[2]
		shot.time = row[3]
	forget(shots, seen, [field.orbs, field.bolts])


func see_items(rows: Array) -> void:
	var seen := {}
	for row: Array in rows:
		var id: int = row[0]
		seen[id] = true
		var item: Node2D = items.get(id)
		if item == null:
			item = field.add_pickup(row[1])
			item.bomb = row[3]
			item.coins = row[4]
			items[id] = item
			(field.bombs if item.bomb else field.treasure if item.coins else field.hearts).append(item)
		item.from = row[5]
		item.to = row[6]
		item.time = row[2]
		item.position = row[1]
	forget(items, seen, [field.bombs, field.treasure, field.hearts])


## Some com o que o anfitrião não tem mais.
func forget(known: Dictionary, seen: Dictionary, lists: Array) -> void:
	for id: int in known.keys():
		if not seen.has(id):
			for list: Array in lists:
				list.erase(known[id])
			known[id].queue_free()
			known.erase(id)


func break_props(mask: int) -> void:
	var index := 0
	for prop: Node in crypt.room.props.get_children():
		if "broken" in prop:
			if mask >> index & 1 and not prop.broken:
				prop.shatter()
			index += 1


## Pede uma ação; a esquiva já começa nesta tela.
func act(action: StringName) -> void:
	var hero: Node2D = crypt.hero
	Online.ask("act", [action, hero.wish])
	if action == &"dash" and foresees(hero) and hero.energy >= hero.dash_cost \
			and hero.dash_time <= 0.0 and hero.rush_time <= 0.0:
		hero.dash_direction = hero.facing if hero.wish.is_zero_approx() else hero.wish
		hero.dash_time = 0.17
		dash_guess = 0.4


## Entre um retrato e outro, tudo segue pela última informação.
func follow(delta: float) -> void:
	if not ready_here:
		calling -= delta
		if calling <= 0.0:
			calling = RESEND
			Online.ask("arrived")
		return
	field.elapsed += delta
	crypt.room.advance(delta)
	var glide := 1.0 - exp(-delta * 20.0)
	for id: int in mates:
		var hero: Node2D = mates[id]
		if hero.mine and foresees(hero):
			foresee(hero, delta)
		else:
			if hero.mine:
				trail.clear()
			if goals.has(id):
				hero.position = hero.position.lerp(goals[id], glide)
		for timer: String in HERO_TIMERS:
			hero.set(timer, maxf(0.0, hero.get(timer) - delta))
		hero.powers.stealth = maxf(0.0, hero.powers.stealth - delta)
		hero.refresh()
	for foe: Node2D in field.foes:
		foe.clock += delta
		foe.flash = maxf(0.0, foe.flash - delta)
		if foe.kind == "altar":
			foe.volley -= delta
		foe.position = foe.position.lerp(foe.get_meta("goal", foe.position), glide)
		foe.refresh()
	for shot: Node2D in field.orbs + field.bolts:
		shot.time += delta
		shot.position += shot.velocity * delta
		shot.queue_redraw()
	for item: Node2D in field.bombs + field.hearts + field.treasure:
		item.advance(delta)
	for zone: Dictionary in field.zones:
		zone.time += delta
		if zone.has("follow"):
			zone.at = zone.follow.position
	field.advance_waves(delta)


func foresee(hero: Node2D, delta: float) -> void:
	goals.erase(hero.seat)
	dash_guess = maxf(0.0, dash_guess - delta)
	hero.walking = not hero.wish.is_zero_approx()
	var speed: float = hero.walk_speed * hero.powers.speed_scale()
	if hero.swing_time > 0.0:
		speed *= 0.45
	elif hero.special_time > 0.0:
		speed *= 0.6
	var movement: Vector2 = hero.wish * speed
	if hero.rush_time > 0.0:
		movement = hero.rush_course * hero.rush_speed
	elif hero.dash_time > 0.0:
		movement = hero.dash_direction * Gate.DASH_SPEED * 1.15
	elif hero.walking and not busy(hero):
		hero.facing = hero.wish
		if not is_zero_approx(hero.wish.x):
			hero.looking_left = hero.wish.x < 0.0
	var walked: float = hero.travel(movement)
	if hero.walking and hero.dash_time <= 0.0:
		hero.stride += walked
		if hero.stride >= hero.STRIDE:
			hero.stride = 0.0
			crypt.sounds.play("step", -7.0)
	step_count += 1
	trail[step_count] = hero.position
	# Mudança de direção vai na hora; o resto, metade das vezes.
	if step_count % 2 == 0 or hero.wish != last_wish:
		last_wish = hero.wish
		Online.steer(step_count, hero.wish)
