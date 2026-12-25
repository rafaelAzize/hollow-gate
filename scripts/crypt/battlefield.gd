extends Node2D
## Regras de combate e efeitos de uma sala. Heróis e inimigos só falam com este nó.

signal hero_down
signal foe_down(foe: Node2D)

const Shot := preload("res://scripts/crypt/shot.gd")
const Pickup := preload("res://scripts/crypt/pickup.gd")
const Fx := preload("res://scripts/hero_fx.gd")
const Spirit := preload("res://scripts/crypt/spirit.gd")
const FONT := preload("res://assets/fonts/hollow_pixel.fnt")
const FOES := {
	"skeleton": preload("res://scenes/crypt/skeleton.tscn"),
	"shield": preload("res://scenes/crypt/skeleton_shield.tscn"),
	"spirit": preload("res://scenes/crypt/spirit.tscn"),
	"altar": preload("res://scenes/crypt/altar.tscn"),
	"guardian": preload("res://scenes/crypt/guardian.tscn"),
	"slime": preload("res://scenes/wilds/slime.tscn"),
	"wolf": preload("res://scenes/wilds/wolf.tscn"),
	"alpha": preload("res://scenes/wilds/alpha.tscn"),
	"raider": preload("res://scenes/wilds/raider.tscn"),
	"brute": preload("res://scenes/wilds/brute.tscn"),
	"wisp": preload("res://scenes/wilds/wisp.tscn"),
}
## Folha, tamanho do quadro, quadros e duração.
const EFFECTS := {
	"dust": [preload("res://assets/sprites/dust.png"), 24, 5, 0.35],
	"spark": [preload("res://assets/sprites/hit_spark.png"), 32, 5, 0.22],
	"magic": [preload("res://assets/sprites/magic_burst.png"), 48, 7, 0.35],
}
## Experiência de cada inimigo.
const WORTH := {"skeleton": 10, "shield": 14, "spirit": 12, "altar": 60, "guardian": 150,
	"slime": 2, "wolf": 3, "wisp": 3, "raider": 4, "brute": 5, "alpha": 25}
## Moedas que cada um deixa.
const PRIZE := {"skeleton": 3, "shield": 4, "spirit": 4, "altar": 25, "guardian": 100,
	"slime": 2, "wolf": 4, "wisp": 5, "raider": 6, "brute": 8, "alpha": 45}
const COIN_PULL := 46.0
const BOMB_RADIUS := 52.0
const BOMB_DAMAGE := 7

var room: Node2D
var sounds: Node
var camera: Camera2D
var rng := RandomNumberGenerator.new()
## Falso em cenas e transições: ninguém se fere.
var active := false
var heroes: Array[Node2D] = []
var foes: Array[Node2D] = []
var orbs: Array[Node2D] = []
var bolts: Array[Node2D] = []
var bombs: Array[Node2D] = []
var hearts: Array[Node2D] = []
var treasure: Array[Node2D] = []
## Lugar seguro: quem está nele não é visto pelos inimigos.
var refuge := Rect2()
var waves: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var numbers: Array[Dictionary] = []
## Áreas com duração: auras, chamas, clones, fendas... Ver add_zone().
var zones: Array[Dictionary] = []
var strands: Array[Dictionary] = []
var kills := 0
## Os inimigos ficam mais resistentes conforme o tamanho do grupo.
var toughness := 1.0
## No anfitrião, o que só enfeita é anotado aqui para os outros jogadores repetirem.
var recording := false
var tape: Array = []
var last_id := 0
var elapsed := 0.0
var floor_marks := Node2D.new()
var clear_light := CanvasItemMaterial.new()


func _ready() -> void:
	z_index = 4
	clear_light.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = clear_light
	floor_marks.material = clear_light
	floor_marks.z_index = -5
	floor_marks.draw.connect(paint_marks)
	add_child(floor_marks)


## Passa a valer para uma sala nova; os atores antigos somem com a anterior.
func enter_room(next: Node2D) -> void:
	room = next
	for list: Array in [foes, orbs, bolts, bombs, hearts, treasure, waves, effects, sparks, numbers, zones, strands]:
		list.clear()
	for hero in heroes:
		if hero.get_parent():
			hero.get_parent().remove_child(hero)
		room.actors.add_child(hero)


func add_hero(hero: Node2D) -> void:
	hero.field = self
	hero.fallen_down.connect(func(_hero: Node2D) -> void:
		if heroes.all(func(other: Node2D) -> bool: return other.fallen):
			hero_down.emit()
	)
	heroes.append(hero)


## Tira da sala quem saiu do jogo, com tudo que ainda dependia dele.
func remove_hero(hero: Node2D) -> void:
	heroes.erase(hero)
	for list: Array in [bolts, bombs]:
		for item: Node2D in list.duplicate():
			if item.owner_hero == hero if list == bolts else item.thrower == hero:
				list.erase(item)
				item.queue_free()
	zones.assign(zones.filter(func(zone: Dictionary) -> bool: return zone.owner != hero))
	for foe in foes:
		if foe.target == hero:
			foe.target = null
		if foe.tormentor == hero:
			foe.tormentor = null
		if foe.killer == hero:
			foe.killer = null
	hero.queue_free()
	if not heroes.is_empty() and heroes.all(func(other: Node2D) -> bool: return other.fallen):
		hero_down.emit()


func next_id() -> int:
	last_id += 1
	return last_id


func note(action: StringName, values: Array) -> void:
	if recording:
		tape.append([action, values])


func nearest_hero(at: Vector2) -> Node2D:
	var best: Node2D = null
	for hero in heroes:
		if not hero.fallen and hero.powers.stealth <= 0.0 and not refuge.has_point(hero.position) \
				and (best == null or hero.position.distance_to(at) < best.position.distance_to(at)):
			best = hero
	return best


func spawn(kind: String, at: Vector2) -> Node2D:
	var foe := make_foe(kind)
	foe.serial = next_id()
	foe.max_health = roundi(foe.max_health * toughness)
	foe.position = at if kind in ["altar", "guardian"] else room.safe_spot(at)
	foe.fell.connect(foe_fell)
	foe.worth = WORTH[kind]
	foe.prize = PRIZE[kind]
	room.actors.add_child(foe)
	foes.append(foe)
	effect("dust", foe.position + Vector2(0, -6))
	return foe


func make_foe(kind: String) -> Node2D:
	var foe: Node2D = FOES[kind].instantiate()
	foe.field = self
	foe.kind = kind
	return foe


func summon(kind: String) -> Node2D:
	var hero := nearest_hero(room.floor_area.get_center())
	return spawn(kind, room.random_spot(rng, hero.position if hero else Vector2.ZERO))


func living_foes() -> int:
	return foes.filter(func(foe: Node2D) -> bool: return foe.alive).size()


func foe_fell(foe: Node2D) -> void:
	kills += 1
	for hero in heroes:
		hero.gain(foe.worth)
	if foe.killer:
		foe.killer.powers.killed(foe, foe.kill_kind)
	burst(foe.position + Vector2(0, -14), 12, Color("#c08cf5"))
	drop_coins(foe.position, foe.prize)
	if foe.radius > 20.0:
		# Sem a fonte da maldição, o resto cai junto.
		remove_all(orbs)
		waves.clear()
		note(&"hush", [])
		quake(7.0)
		burst(foe.position + Vector2(0, -30), 40, Color("#e690ff"))
		sounds.play("burst")
		foe_down.emit(foe)
		for other in foes.duplicate():
			if other.alive:
				other.state = "chase"
				other.hurt(999, Vector2.UP, 200.0)
		return
	sounds.play("fade" if foe is Spirit else "collapse")
	if rng.randf() < 0.18:
		drop_heart(foe.position)
	foe_down.emit(foe)


func remove_all(list: Array[Node2D]) -> void:
	for item in list:
		item.queue_free()
	list.clear()


func step(delta: float) -> void:
	elapsed += delta
	for hero in heroes:
		hero.step(delta)
	for foe in foes.duplicate():
		foe.step(delta)
		if foe.gone:
			foes.erase(foe)
			foe.queue_free()
	advance_orbs(delta)
	advance_bolts(delta)
	advance_bombs(delta)
	advance_waves(delta)
	advance_hearts(delta)
	advance_treasure(delta)
	advance_zones(delta)


# --- Golpes -----------------------------------------------------------------

## Todo dano de herói passa por aqui, para contar bônus e creditar a derrota.
func harm(foe: Node2D, amount: int, direction: Vector2, force: float, source: Node2D, kind := "power") -> void:
	if not foe.can_be_hit():
		return
	if source:
		foe.killer = source
		foe.kill_kind = kind
		amount = source.powers.amplify(amount, foe, kind)
	foe.hurt(amount, direction, force)


## Inimigos que podem ser atingidos, do mais perto ao mais longe.
func foes_near(at: Vector2, reach: float) -> Array:
	var near := foes.filter(func(foe: Node2D) -> bool:
		return foe.can_be_hit() and foe.position.distance_to(at) - foe.radius < reach)
	near.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.position.distance_squared_to(at) < b.position.distance_squared_to(at))
	return near


## "width" é o cosseno do meio ângulo: menor abre mais o golpe.
func strike_arc(from: Vector2, direction: Vector2, reach: float, damage: int, force: float,
		source: Node2D = null, width := 0.1, kind := "basic") -> bool:
	var hits: Array = []
	var order := foes.duplicate()
	# O golpe saído das sombras é gasto no alvo marcado, se houver um ao alcance.
	if source and source.powers.stealth > 0.0:
		order = order.filter(func(foe: Node2D) -> bool: return foe.ailments.has("mark")) \
			+ order.filter(func(foe: Node2D) -> bool: return not foe.ailments.has("mark"))
	for foe in order:
		var gap: Vector2 = foe.position - from
		if not foe.can_be_hit() or gap.length() - foe.radius > reach:
			continue
		if gap.length() > foe.radius + 6.0 and direction.dot(gap.normalized()) < width:
			continue
		harm(foe, damage, direction, force, source, kind)
		spark(foe.position + Vector2(0, -16) - gap.normalized() * foe.radius * 0.5)
		hits.append(foe)
	for orb in orbs.duplicate():
		var gap: Vector2 = orb.position - from
		if gap.length() < reach + 4.0 and direction.dot(gap.normalized()) > width:
			dissolve(orb)
	break_urns(from + direction * reach * 0.6, reach * 0.7)
	if not hits.is_empty():
		rumble(0.25, 0.08, source)
	if source and kind == "basic":
		source.powers.struck(hits)
	return not hits.is_empty()


func strike_ring(from: Vector2, reach: float, damage: int, force: float, source: Node2D = null, kind := "power") -> void:
	for foe in foes.duplicate():
		var gap: Vector2 = foe.position - from
		if foe.can_be_hit() and Vector2(gap.x, gap.y / 0.75).length() - foe.radius < reach:
			harm(foe, damage, gap.normalized(), force, source, kind)
			spark(foe.position + Vector2(0, -16))
	clear_orbs(from, reach)
	break_urns(from, reach)


## Cura o herói de pé mais ferido, em proporção.
func heal_wounded(amount: int) -> void:
	var worst: Node2D = null
	for hero in heroes:
		if not hero.fallen and hero.health < hero.max_health \
				and (worst == null or hero.health * worst.max_health < worst.health * hero.max_health):
			worst = hero
	if worst:
		worst.heal(amount)


func clear_orbs(from: Vector2, reach: float) -> void:
	for orb in orbs.duplicate():
		if orb.position.distance_to(from) < reach:
			dissolve(orb)


func dissolve(orb: Node2D) -> void:
	spark(orb.position + Vector2(0, -14))
	orbs.erase(orb)
	orb.queue_free()


func break_urns(from: Vector2, reach: float) -> void:
	for urn in room.urns():
		if urn.position.distance_to(from) < reach + 8.0:
			urn.shatter()
			sounds.play("break", -8.0)
			burst(urn.position + Vector2(0, -8), 8, Color("#be7456"))
			if rng.randf() < 0.45:
				drop_heart(urn.position)


func shoot(from: Vector2, velocity: Vector2) -> void:
	var shot := add_shot(from, velocity, 1)
	orbs.append(shot)


## "traits" preenche as propriedades de shot.gd, como "pierce" ou "blast".
func hero_shot(source: Node2D, from: Vector2, velocity: Vector2, damage: int, traits := {}) -> Shot:
	var shot := add_shot(from + velocity.normalized() * 8.0, velocity, damage)
	shot.hostile = false
	shot.owner_hero = source
	for trait_name: String in traits:
		shot.set(trait_name, traits[trait_name])
	bolts.append(shot)
	return shot


func add_shot(at: Vector2, velocity: Vector2, damage: int) -> Shot:
	var shot := Shot.new()
	shot.serial = next_id()
	shot.position = at
	shot.velocity = velocity
	shot.damage = damage
	shot.material = clear_light
	room.actors.add_child(shot)
	return shot


func toss_bomb(from: Vector2, direction: Vector2, source: Node2D = null) -> void:
	var to := from
	for index in 13:
		if not room.is_free(to + direction * 5.0, 3.0):
			break
		to += direction * 5.0
	var bomb := add_pickup(from)
	bomb.bomb = true
	bomb.from = from
	bomb.to = to
	bomb.thrower = source
	bombs.append(bomb)


func drop_heart(at: Vector2) -> void:
	hearts.append(add_pickup(at))


## Divide o valor em até cinco moedas espalhadas.
func drop_coins(at: Vector2, value: int) -> void:
	var pieces := mini(value, 5)
	for index in pieces:
		var spot := at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 14.0)
		var coin := add_pickup(spot if room.is_free(spot, 2.0) else at)
		coin.coins = value / pieces + int(index < value % pieces)
		treasure.append(coin)


func add_pickup(at: Vector2) -> Pickup:
	var item := Pickup.new()
	item.serial = next_id()
	item.position = at
	item.material = clear_light
	room.actors.add_child(item)
	return item


func shockwave(from: Vector2, limit: float) -> void:
	note(&"shockwave", [from, limit])
	waves.append({"at": from, "radius": 30.0, "limit": limit, "warm": false, "spent": []})


func advance_orbs(delta: float) -> void:
	for orb in orbs.duplicate():
		orb.time += delta
		orb.position += orb.velocity * delta
		orb.queue_redraw()
		if orb.time > 6.0 or room.stops_shot(orb.position):
			dissolve(orb)
			continue
		for hero in heroes:
			if orb.position.distance_to(hero.position) < 9.0 and hero.take_hit(1, orb.position - orb.velocity * 0.1):
				if orbs.has(orb):
					dissolve(orb)
				break


func advance_bolts(delta: float) -> void:
	for bolt: Shot in bolts.duplicate():
		bolt.time += delta
		if bolt.homing:
			steer(bolt, delta)
		if bolt.returns and not bolt.turned and (bolt.time > bolt.lifetime or room.stops_shot(bolt.position + bolt.velocity * delta)):
			bolt.turned = true
			bolt.struck.clear()
		if bolt.turned:
			var home: Vector2 = bolt.owner_hero.position - bolt.position
			if home.length() < 12.0 or bolt.time > 3.0:
				remove_bolt(bolt)
				continue
			bolt.velocity = home.normalized() * bolt.velocity.length()
		bolt.position += bolt.velocity * delta
		bolt.queue_redraw()
		var spent: bool = not bolt.turned and (bolt.time > bolt.lifetime or room.stops_shot(bolt.position))
		for foe in foes.duplicate():
			if spent and not bolt.pierce:
				break
			if foe.can_be_hit() and not bolt.struck.has(foe) \
					and foe.position.distance_to(bolt.position) < foe.radius + 6.0 + bolt.size:
				touch(bolt, foe)
				spent = spent or not bolt.pierce
		if bolt.holy:
			for ally in heroes:
				if ally != bolt.owner_hero and not bolt.struck.has(ally) and ally.position.distance_to(bolt.position) < 13.0:
					bolt.struck.append(ally)
					ally.heal(1)
		if spent:
			finish_bolt(bolt)


## Vira aos poucos para o inimigo mais próximo ainda não atingido.
func steer(bolt: Shot, delta: float) -> void:
	for foe: Node2D in foes_near(bolt.position, 150.0):
		if not bolt.struck.has(foe):
			var turn := bolt.velocity.angle_to(foe.position - bolt.position)
			bolt.velocity = bolt.velocity.rotated(clampf(turn, -7.0 * delta, 7.0 * delta))
			return


func touch(bolt: Shot, foe: Node2D) -> void:
	bolt.struck.append(foe)
	# O que explode fere só pela explosão, para não contar duas vezes.
	if bolt.blast > 0.0:
		return
	var source := bolt.owner_hero
	harm(foe, bolt.damage, bolt.velocity.normalized(), 90.0, source, bolt.kind)
	quake(1.2, source)
	if bolt.kind == "basic":
		source.powers.struck([foe])
	if bolt.pull:
		foe.afflict("stun", 0.7, source)
		var gap: Vector2 = source.position - foe.position
		# Velocidade exata para o empurrão, que freia sozinho, parar ao lado do herói.
		if not foe.is_massive():
			foe.push = gap.normalized() * sqrt(maxf(0.0, 2.0 * 620.0 * (gap.length() - 22.0)))
	if bolt.guarding and source.position.distance_to(foe.position) < 70.0:
		source.shield(1, 5.0, 3)
	if bolt.holy:
		source.powers.siphon(1, 4)
	for index in bolt.splits:
		var course := bolt.velocity.rotated(1.2 if index % 2 else -1.2)
		var shard := hero_shot(source, bolt.position, course, maxi(1, bolt.damage - 1),
			{"look": bolt.look, "homing": true, "lifetime": 1.0, "size": 0.7})
		shard.struck.append(foe)


func finish_bolt(bolt: Shot) -> void:
	var at := bolt.position
	break_urns(at, 8.0)
	if bolt.blast > 0.0:
		ring_wave(at, bolt.blast, Color("#c46aff"))
		effect("magic", at + Vector2(0, -8))
		sounds.play("burst")
		quake(3.5, bolt.owner_hero)
		strike_ring(at, bolt.blast, bolt.damage, 170.0, bolt.owner_hero, "power")
	elif bolt.look == "bolt":
		effect("magic", at + Vector2(0, -14))
		sounds.play("burst", -6.0)
	else:
		spark(at + Vector2(0, -14))
		if not bolt.struck.is_empty():
			sounds.play("hit", -6.0)
	remove_bolt(bolt)


func remove_bolt(bolt: Shot) -> void:
	bolts.erase(bolt)
	bolt.queue_free()


# --- Áreas ------------------------------------------------------------------

## Área com duração. Chaves: "owner", "at" ou "follow", "radius", "life", "style", "tint",
## "every" + "act" (a cada intervalo), "touch" (a cada passo) e "finish" (no fim).
func add_zone(zone: Dictionary) -> void:
	zone.merge({"time": 0.0, "every": 1.0, "wait": 0.0, "beat": 0, "style": "", "tint": Color.WHITE})
	if zone.has("follow"):
		zone.at = zone.follow.position
	zones.append(zone)


func advance_zones(delta: float) -> void:
	for zone: Dictionary in zones.duplicate():
		if zone.has("follow"):
			zone.at = zone.follow.position
			if zone.follow.fallen:
				zones.erase(zone)
				continue
		zone.time += delta
		zone.wait -= delta
		if zone.has("swing"):
			zone.swing = maxf(0.0, zone.swing - delta)
		if zone.has("touch"):
			zone.touch.call(zone)
		if zone.has("act") and zone.wait <= 0.0 and zone.time < zone.life:
			zone.wait += zone.every
			zone.beat += 1
			zone.act.call(zone)
		if zone.time >= zone.life:
			zones.erase(zone)
			if zone.has("finish"):
				zone.finish.call(zone)


## Onda que só enfeita: o dano é de quem a chamou.
func ring_wave(at: Vector2, limit: float, tint: Color) -> void:
	note(&"ring_wave", [at, limit, tint])
	waves.append({"at": at, "radius": 10.0, "limit": limit, "warm": true, "spent": [], "tint": tint})


## Raio quebrado entre dois pontos; "straight" faz um risco de estrela.
func lightning(from: Vector2, to: Vector2, tint: Color, straight := false) -> void:
	note(&"lightning", [from, to, tint, straight])
	var points := PackedVector2Array([from])
	var side := (to - from).orthogonal().normalized()
	for index in range(1, 6):
		points.append((from.lerp(to, index / 6.0) + side * (0.0 if straight else randf_range(-7.0, 7.0))).round())
	points.append(to)
	strands.append({"points": points, "time": 0.0, "life": 0.22, "tint": tint})


func advance_bombs(delta: float) -> void:
	for bomb in bombs.duplicate():
		bomb.advance(delta)
		if bomb.time < Pickup.FUSE:
			continue
		bombs.erase(bomb)
		bomb.queue_free()
		sounds.play("slam")
		quake(6.0)
		rumble(0.7, 0.25)
		burst(bomb.to + Vector2(0, -8), 34, Color("#ffb04a"))
		ring_wave(bomb.to, BOMB_RADIUS, Color(1.0, 0.62, 0.25))
		strike_ring(bomb.to, BOMB_RADIUS, BOMB_DAMAGE, 220.0, bomb.thrower, "bomb")


func advance_waves(delta: float) -> void:
	for ring in waves.duplicate():
		var before: float = ring.radius
		ring.radius += delta * (260.0 if ring.warm else 135.0)
		if not ring.warm:
			for hero in heroes:
				var gap: Vector2 = hero.position - ring.at
				var reach := Vector2(gap.x, gap.y / 0.7).length()
				# Pilares protegem da onda, e a esquiva a atravessa.
				if not ring.spent.has(hero) and reach > before - 5.0 and reach <= ring.radius + 3.0 \
						and not room.sheltered(ring.at, hero.position) and hero.take_hit(1, ring.at):
					ring.spent.append(hero)
		if ring.radius >= ring.limit:
			waves.erase(ring)


func advance_hearts(delta: float) -> void:
	for heart in hearts.duplicate():
		heart.advance(delta)
		for hero in heroes:
			if heart.time > 0.35 and not hero.fallen and hero.health < hero.max_health \
					and heart.position.distance_to(hero.position) < 15.0:
				hero.heal(1)
				hearts.erase(heart)
				heart.queue_free()
				break


## Moedas voam até o herói que chegar perto.
func advance_treasure(delta: float) -> void:
	for coin in treasure.duplicate():
		coin.advance(delta)
		if coin.time < 0.35:
			continue
		for hero in heroes:
			var gap: Vector2 = hero.position - coin.position
			if hero.fallen or gap.length() > COIN_PULL:
				continue
			coin.position += gap.limit_length(190.0 * delta)
			if gap.length() < 9.0:
				# O que um acha vale para o grupo inteiro.
				for ally in heroes:
					ally.bag.earn(coin.coins)
				sounds.play("coin", -8.0)
				treasure.erase(coin)
				coin.queue_free()
				break


# --- Efeitos ----------------------------------------------------------------

func effect(kind: String, at: Vector2) -> void:
	note(&"effect", [kind, at])
	effects.append({"kind": kind, "at": at, "time": 0.0, "life": EFFECTS[kind][3]})


func spark(at: Vector2) -> void:
	effect("spark", at)


func burst(at: Vector2, amount: int, tint: Color) -> void:
	note(&"burst", [at, amount, tint])
	if Profile.reduced_motion:
		amount /= 3
	for index in amount:
		sparks.append({"at": at, "velocity": Vector2.from_angle(randf() * TAU) * randf_range(25.0, 120.0) + Vector2(0, -30),
			"time": 0.0, "life": randf_range(0.3, 0.75), "tint": tint.lightened(randf() * 0.4)})


func damage_text(amount: int, at: Vector2) -> void:
	note(&"damage_text", [amount, at])
	if amount < 100:
		numbers.append({"tint": Color("#ffe896"), "text": str(amount), "at": at + Vector2(randf_range(-5, 5), 0), "time": 0.0, "life": 0.6})


func word(value: String, at: Vector2, tint: Color) -> void:
	note(&"word", [value, at, tint])
	numbers.append({"tint": tint, "text": value, "at": at - Vector2(value.length() * 3.0 - 3.0, 0), "time": 0.0, "life": 1.3})


## Com "who", só a tela daquele jogador treme.
func quake(power: float, who: Node2D = null) -> void:
	if who == null or not who.mine:
		note(&"quake", [power, who.seat if who else 0])
	if who == null or who.mine:
		camera.shake(power)


func rumble(strength: float, duration: float, who: Node2D = null) -> void:
	if who == null or not who.mine:
		note(&"rumble", [strength, duration, who.seat if who else 0])
	if who and not who.mine:
		return
	if Profile.using_pad and not Profile.reduced_motion:
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, strength * 0.5, strength, duration)


func advance_effects(delta: float) -> void:
	for list: Array in [effects, sparks, numbers, strands]:
		for index in range(list.size() - 1, -1, -1):
			var item: Dictionary = list[index]
			item.time += delta
			if item.has("velocity"):
				item.velocity += Vector2(0, 190.0 * delta)
				item.at += item.velocity * delta
			if item.time >= item.life:
				list.remove_at(index)
	queue_redraw()
	floor_marks.queue_redraw()


func _draw() -> void:
	for foe in foes:
		if foe.alive and not foe.ailments.is_empty():
			draw_ailments(foe)
	for zone in zones:
		Fx.draw_zone_top(self, zone, elapsed)
	for strand in strands:
		var glow: float = 1.0 - strand.time / strand.life
		draw_polyline(strand.points, Color(strand.tint, glow * 0.7), 3.0)
		draw_polyline(strand.points, Color(1, 1, 1, glow), 1.0)
	for item in effects:
		var info: Array = EFFECTS[item.kind]
		var extent: int = info[1]
		var frame := mini(floori(item.time / info[3] * info[2]), info[2] - 1)
		draw_texture_rect_region(info[0], Rect2(item.at.round() - Vector2.ONE * extent / 2.0, Vector2.ONE * extent),
			Rect2(frame * extent, 0, extent, extent))
	for item in sparks:
		draw_rect(Rect2(item.at.round(), Vector2.ONE * (2.0 if item.time < item.life * 0.6 else 1.0)), item.tint)
	if heroes.size() > 1:
		for hero in heroes:
			draw_mate(hero)
	for item in numbers:
		var spot: Vector2 = (item.at - Vector2(3, item.time * 26.0)).round()
		draw_string(FONT, spot + Vector2.ONE, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#0d0b16"))
		draw_string(FONT, spot, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, item.tint)


## Nome dos aliados e, sobre quem caiu, o quanto falta para levantar.
func draw_mate(hero: Node2D) -> void:
	var top: Vector2 = (hero.position + Vector2(0, -26.0 if hero.fallen else -47.0)).round()
	if not hero.mine:
		var left := roundf(FONT.get_string_size(hero.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x / 2.0)
		draw_string(FONT, top + Vector2(1 - left, 1), hero.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#0d0b16"))
		draw_string(FONT, top - Vector2(left, 0), hero.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
			Color("#ff8a94") if hero.fallen else hero.class_info.tint.lightened(0.45))
	if hero.fallen:
		var center := hero.position.round() + Vector2(0, -8)
		draw_arc(center, 15.0, 0.0, TAU, 32, Color(0.05, 0.04, 0.09, 0.8), 3.0)
		draw_arc(center, 15.0, -PI / 2.0, -PI / 2.0 + TAU * hero.revive, 32, Color("#7fe3a0"), 2.0)


## Símbolos sobre a cabeça: mira, condenação, lentidão, atordoado, fogo e sangue.
func draw_ailments(foe: Node2D) -> void:
	var top: Vector2 = (foe.position + Vector2(0, -98.0 if foe.is_massive() else -54.0)).round()
	if foe.ailments.has("mark") or foe.ailments.has("doom"):
		var tint := Color("#ffd880") if foe.ailments.has("doom") else Color("#ff5a5a")
		draw_arc(top, 5.0, 0.0, TAU, 16, tint, 1.0)
		for turn in 4:
			var spoke := Vector2.from_angle(turn * PI / 2.0)
			draw_line(top + spoke * 3.0, top + spoke * 8.0, tint, 1.0)
	if foe.ailments.has("stun"):
		for star in 3:
			var turn := elapsed * 6.0 + star * TAU / 3.0
			draw_rect(Rect2((top + Vector2(cos(turn) * 9.0, 8.0 + sin(turn) * 3.0)).round(), Vector2(2, 2)), Color("#ffe896"))
	for entry: Array in [["burn", Color("#ff9a3c")], ["bleed", Color("#e8344a")], ["slow", Color("#7fe8ff")], ["curse", Color("#c46aff")]]:
		if foe.ailments.has(entry[0]):
			for drop in 3:
				var life := fposmod(elapsed * 1.4 + drop * 0.37, 1.0)
				var rise := -30.0 * life if entry[0] != "bleed" else 14.0 * life - 16.0
				draw_rect(Rect2((foe.position + Vector2((drop - 1) * foe.radius * 0.8, rise)).round(), Vector2(2, 2)),
					Color(entry[1], 1.0 - life * 0.6))


## Avisos e ondas ficam no chão, sob os personagens.
func paint_marks() -> void:
	for zone in zones:
		Fx.draw_zone_floor(floor_marks, zone, elapsed)
	for foe in foes:
		if foe.alive and foe.has_method("paint_warning"):
			foe.paint_warning(floor_marks)
	for ring in waves:
		floor_marks.draw_set_transform(ring.at.round(), 0.0, Vector2(1, 0.7))
		var fade: float = 1.0 - ring.radius / ring.limit * 0.6
		var tint := Color(ring.get("tint", Color(1.0, 0.62, 0.25)), fade) if ring.warm else Color(0.84, 0.5, 1.0, fade)
		floor_marks.draw_arc(Vector2.ZERO, ring.radius, 0.0, TAU, 48, tint, 5.0)
		floor_marks.draw_arc(Vector2.ZERO, ring.radius + 2.0, 0.0, TAU, 48, Color(1, 0.95, 1, fade), 1.5)
	floor_marks.draw_set_transform(Vector2.ZERO)
