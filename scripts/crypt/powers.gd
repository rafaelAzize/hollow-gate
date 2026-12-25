extends RefCounted
## Habilidade especial e efeitos passivos de um herói, conforme a classe e a subclasse.
## Trabalha só com o herói dono e o campo de batalha; "aliados" são todos em field.heroes.

const Classes := preload("res://scripts/classes.gd")
const COST := 50.0
## Pares que fogem do custo padrão.
const COSTS := {"templar": 65.0, "assassin/deadeye": 60.0, "warrior/templar": 60.0, "deadeye": 40.0,
	"templar/mage": 65.0, "templar/deadeye": 60.0, "templar/warrior": 50.0, "templar/berserker": 40.0}
const VIOLET := Color("#c46aff")
const GOLD := Color("#ffd880")
const RED := Color("#ff5a5a")
const FIRE := Color("#ff9a3c")
const CYAN := Color("#7fe8ff")

var hero: Node2D
var field: Node2D:
	get:
		return hero.field
var main_id := ""
var sub_id := ""
## "classe" ou "classe/subclasse".
var pair := ""
## Pilhas com prazo: {"count", "time"}. Usadas por fúria, pressa, runas e feitiços em sequência.
var stacks: Dictionary = {}
var remainder := 0.0
var stealth := 0.0
var leech := 0
var soul_rest := 0.0
var rift_rest := 0.0
var spells := 0


func setup(owner: Node2D, main: String, sub: String) -> void:
	hero = owner
	main_id = main
	sub_id = sub
	pair = main + "/" + sub if not sub.is_empty() else main


func reset() -> void:
	stacks.clear()
	stealth = 0.0
	leech = 0


func step(delta: float) -> void:
	stealth = maxf(0.0, stealth - delta)
	soul_rest = maxf(0.0, soul_rest - delta)
	rift_rest = maxf(0.0, rift_rest - delta)
	for id: String in stacks.keys():
		stacks[id].time -= delta
		if stacks[id].time <= 0.0:
			stacks.erase(id)


func stack(id: String) -> int:
	return stacks[id].count if stacks.has(id) else 0


func pile(id: String, amount: int, limit: int, duration: float) -> void:
	stacks[id] = {"count": mini(stack(id) + amount, limit), "time": duration}


# --- Consultas --------------------------------------------------------------

func cost() -> float:
	if pair == "mage/berserker":
		return COST - 7.0 * stack("chaos")
	return COSTS.get(pair, COST if not sub_id.is_empty() else COSTS.get(main_id, COST))


func speed_scale() -> float:
	return 1.0 + 0.06 * stack("fury") + 0.08 * stack("haste") + (0.15 if hero.rally > 0.0 else 0.0)


func swing_scale() -> float:
	return 1.0 / (1.0 + 0.05 * stack("fury") + 0.14 * stack("haste"))


## Aplica nível, reforços e condições do alvo a um golpe.
func amplify(amount: int, foe: Node2D, kind: String) -> int:
	var scale: float = 1.0 + Classes.LEVEL_POWER * (hero.level - 1) + 0.12 * stack("fury") \
		+ 0.08 * hero.bag.tier("blade")
	if hero.banner > 0.0:
		scale += 0.4
	if hero.rally > 0.0:
		scale += 0.5
	if foe.ailments.has("mark"):
		scale *= 1.5
	if foe.ailments.has("curse"):
		scale *= 1.25
	if foe.ailments.has("doom"):
		scale *= 1.0 + 0.15 * foe.doom
		foe.doom = mini(foe.doom + 1, 10)
	if stealth > 0.0 and kind != "burn" and kind != "bleed":
		stealth = 0.0
		if pair == "assassin/deadeye":
			scale *= 3.0 if foe.ailments.has("mark") else 1.5
	# A fração fica guardada, para bônus pequenos contarem em golpes pequenos.
	var total := amount * scale + remainder
	var result := maxi(1, floori(total))
	remainder = clampf(total - result, 0.0, 1.0)
	return result


## O que mostrar na interface: [texto, contagem] ou vazio.
func meter() -> Array:
	if stealth > 0.0:
		return ["INVISÍVEL", ceili(stealth)]
	for entry: Array in [["runes", "RUNAS"], ["haste", "PRESSA"], ["chaos", "CAOS"], ["fury", "FÚRIA"]]:
		if stack(entry[0]) > 0:
			return [entry[1], stack(entry[0])]
	return []


# --- Reações ----------------------------------------------------------------

## Um golpe comum acertou estes inimigos.
func struck(foes: Array) -> void:
	if foes.is_empty():
		return
	match pair:
		"warrior/mage":
			add_runes(1)
		"assassin/templar":
			siphon(foes.size(), 7)
		"berserker/mage":
			chain(foes[0], 2, 2)


## Chamado no instante de todo golpe comum, acerte ou não.
func swung(direction: Vector2) -> void:
	if pair != "assassin/mage":
		return
	for zone: Dictionary in field.zones:
		if zone.style == "clone" and zone.owner == hero:
			zone.swing = 0.2
			var near: Array = field.foes_near(zone.at, 60.0)
			zone.aim = (near[0].position - zone.at).normalized() if not near.is_empty() else direction
			field.strike_arc(zone.at, zone.aim, 34.0, 1, 60.0, hero, 0.1, "clone")


func killed(foe: Node2D, kind: String) -> void:
	if main_id == "berserker":
		pile("fury", 1, 5, 6.0)
	match pair:
		"warrior/assassin":
			if kind == "power":
				refund()
		"assassin/warrior", "deadeye/berserker":
			pile("haste", 1, 5, 5.0)
		"berserker/assassin":
			pile("haste", 1, 5, 4.0)
		"assassin/templar":
			if soul_rest <= 0.0:
				soul_rest = 4.0
				field.heal_wounded(1)
		"assassin/berserker":
			if kind == "bleed":
				refund()
	if foe.ailments.has("doom"):
		field.ring_wave(foe.position, 60.0, GOLD)
		field.strike_ring(foe.position, 60.0, 4, 120.0, hero, "power")
		for ally: Node2D in field.heroes:
			if ally.position.distance_to(foe.position) < 150.0:
				ally.heal(1)
	if hero.martyr > 0:
		hero.martyr -= 1
		hero.heal(1)


func refund() -> void:
	hero.energy = minf(hero.max_energy, hero.energy + cost())
	field.burst(hero.position + Vector2(0, -14), 8, CYAN)


## A cada tantos acertos, devolve um coração.
func siphon(amount: int, every: int) -> void:
	leech += amount
	if leech >= every:
		leech = 0
		if hero.health < hero.max_health:
			hero.heal(1)


func add_runes(amount: int) -> void:
	pile("runes", amount, 5, 12.0)
	if stack("runes") < 5:
		return
	stacks.erase("runes")
	field.ring_wave(hero.position, 56.0, VIOLET)
	field.sounds.play("burst")
	field.quake(2.5, hero)
	field.strike_ring(hero.position, 56.0, 5, 160.0, hero, "power")


# --- Habilidade especial ----------------------------------------------------

func cast() -> void:
	var at: Vector2 = hero.position
	var aim: Vector2 = hero.aim_assist()
	hero.special_time = 0.3
	match pair:
		"warrior":
			hero.rush(aim, 0.28, 300.0, 4)
			hero.shield(2, 6.0)
		"assassin":
			hero.rush(aim, 0.24, 360.0, 5)
		"deadeye":
			mark_target(aim)
		"mage":
			field.hero_shot(hero, at, aim * 190.0, 6, {"blast": 50.0, "size": 1.5})
		"templar":
			sacred_flame(at)
		"berserker":
			pile("fury", 2, 5, 7.0)
			field.sounds.play("roar", -6.0)
			field.ring_wave(at, 42.0, FIRE)
			field.strike_ring(at, 42.0, 3, 180.0, hero, "power")
		"warrior/assassin":
			void_chain()
		"warrior/deadeye":
			field.hero_shot(hero, at, aim * 330.0, 6, {"look": "spear", "pull": true, "lifetime": 0.6})
		"warrior/mage":
			hero.rush(aim, 0.26, 300.0, 3, add_runes.bind(5))
			hero.shield(1, 5.0)
		"warrior/templar":
			guard_aura()
		"warrior/berserker":
			hero.rush(aim, 0.28, 300.0, 3, slam.bind(5, 2))
		"assassin/warrior":
			whirl(2.4, 0.26, 40.0, 2, RED)
		"assassin/deadeye":
			for foe: Node2D in field.foes_near(at, 220.0).slice(0, 1):
				foe.afflict("mark", 8.0, hero)
			stealth = 4.0
			field.effect("dust", at + Vector2(0, -8))
		"assassin/mage":
			leave_clones(at)
		"assassin/templar":
			reap(at)
		"assassin/berserker":
			hero.rush(aim, 0.24, 360.0, 3, Callable(), "bleed")
		"deadeye/warrior":
			fan_volley()
		"deadeye/assassin":
			ghost_shot(aim)
		"deadeye/mage":
			for index in 5:
				field.hero_shot(hero, at, aim.rotated((index - 2) * 0.35) * 210.0, 2,
					{"look": "star", "homing": true, "splits": 2, "lifetime": 1.6})
		"deadeye/templar":
			for index in 5:
				field.hero_shot(hero, at, aim.rotated((index - 2) * 0.2) * 280.0, 3,
					{"look": "light", "pierce": true, "holy": true})
			field.sounds.play("holy")
		"deadeye/berserker":
			pile("haste", 3, 5, 6.0)
			field.sounds.play("roar", -8.0)
		"mage/warrior":
			arcane_blade(aim)
		"mage/assassin":
			open_rifts(at, aim)
		"mage/deadeye":
			call_storm(at)
		"mage/templar":
			slow_time(at)
		"mage/berserker":
			chaos_bolt(at, aim)
		"templar/warrior":
			hero.rush(aim, 0.26, 290.0, 4, slam.bind(3, 0), "stun")
			shield_allies(at, 2)
		"templar/assassin":
			condemn(aim)
		"templar/deadeye":
			plant_banner(at, aim)
		"templar/mage":
			star_rain(aim)
		"templar/berserker":
			martyrdom()
		"berserker/warrior":
			leap(aim)
		"berserker/assassin":
			whirl(3.0, 0.32, 44.0, 2, FIRE)
		"berserker/deadeye":
			for side: float in [-0.14, 0.14]:
				field.hero_shot(hero, at, aim.rotated(side) * 250.0, 4,
					{"look": "axe", "pierce": true, "returns": true, "lifetime": 0.5})
			field.sounds.play("axes")
		"berserker/mage":
			var first: Array = field.foes_near(at, 150.0)
			if not first.is_empty():
				chain(first[0], 5, 6)
			field.sounds.play("thunder")
		"berserker/templar":
			burning_aura()


func pick(aim: Vector2, reach: float) -> Node2D:
	var best: Node2D = null
	var score := -INF
	for foe: Node2D in field.foes_near(hero.position, reach):
		var gap: Vector2 = foe.position - hero.position
		var value := aim.dot(gap.normalized()) * 120.0 - gap.length()
		if value > score:
			score = value
			best = foe
	return best


func mark_target(aim: Vector2) -> void:
	var foe := pick(aim, 260.0)
	if foe:
		foe.afflict("mark", 10.0, hero)
	field.hero_shot(hero, hero.position, aim * 330.0, 4, {"look": "arrow", "pierce": true})


func sacred_flame(at: Vector2) -> void:
	field.sounds.play("holy")
	field.add_zone({"owner": hero, "at": at, "radius": 46.0, "life": 4.0, "every": 0.5, "style": "flame",
		"tint": GOLD, "act": func(zone: Dictionary) -> void:
			for foe: Node2D in field.foes_near(zone.at, zone.radius):
				foe.afflict("burn", 1.6, hero)
				field.harm(foe, 1, Vector2.ZERO, 0.0, hero, "power")
			if zone.beat == 3:
				heal_inside(zone.at, zone.radius)})


func heal_inside(at: Vector2, radius: float) -> void:
	for ally: Node2D in field.heroes:
		if not ally.fallen and ally.health < ally.max_health and ally.position.distance_to(at) < radius + 6.0:
			ally.heal(1)


## Fim de uma investida: impacto no chão e, se pedido, barreira por alvo.
func slam(damage: int, barrier: int) -> void:
	var at: Vector2 = hero.position
	var hits: int = field.foes_near(at, 48.0).size()
	field.ring_wave(at, 48.0, FIRE)
	field.sounds.play("slam", -4.0)
	field.quake(4.0, hero)
	field.strike_ring(at, 48.0, damage, 200.0, hero, "power")
	if barrier > 0:
		hero.shield(mini(barrier - 1 + hits, 5), 7.0)


func void_chain() -> void:
	var visited: Array = []
	hero.invulnerable = maxf(hero.invulnerable, 0.8)
	field.add_zone({"owner": hero, "follow": hero, "radius": 0.0, "life": 0.5, "every": 0.09,
		"act": func(zone: Dictionary) -> void:
			for foe: Node2D in field.foes_near(hero.position, 130.0):
				if visited.has(foe.get_instance_id()):
					continue
				visited.append(foe.get_instance_id())
				hero.blink_to(foe)
				field.sounds.play("daggers", -4.0)
				field.harm(foe, 5, hero.facing, 90.0, hero, "power")
				return
			if visited.is_empty():
				hero.rush(hero.facing, 0.2, 300.0, 4)
			zone.time = zone.life})


func guard_aura() -> void:
	field.sounds.play("holy")
	field.add_zone({"owner": hero, "follow": hero, "radius": 64.0, "life": 8.0, "every": 0.2, "style": "aura",
		"tint": GOLD, "kills": field.kills, "healed": 0, "act": func(zone: Dictionary) -> void:
			for ally: Node2D in field.heroes:
				if ally.position.distance_to(zone.at) < zone.radius:
					ally.guard = 0.35
			if field.kills > zone.kills and zone.healed < 3:
				zone.healed += 1
				heal_inside(zone.at, zone.radius)
			zone.kills = field.kills})


## Turbilhão que acompanha o herói; a pressa encurta o intervalo entre cortes.
func whirl(life: float, every: float, radius: float, damage: int, tint: Color) -> void:
	field.add_zone({"owner": hero, "follow": hero, "radius": radius, "life": life, "every": every, "style": "whirl",
		"tint": tint, "act": func(zone: Dictionary) -> void:
			zone.every = every * swing_scale()
			field.sounds.play("axes" if main_id == "berserker" else "daggers", -9.0)
			field.strike_ring(hero.position, radius, damage, 60.0, hero, "power")})


func leave_clones(at: Vector2) -> void:
	for index in 3:
		var spot: Vector2 = at + Vector2.from_angle(-PI / 2.0 + index * TAU / 3.0) * 30.0
		if not field.room.is_free(spot, 6.0):
			spot = at
		field.add_zone({"owner": hero, "at": spot, "radius": 0.0, "life": 6.0, "style": "clone",
			"tint": Color(0.55, 0.3, 0.9, 0.7), "swing": 0.0, "aim": hero.facing})
		field.effect("dust", spot + Vector2(0, -8))


func reap(at: Vector2) -> void:
	field.ring_wave(at, 58.0, RED)
	var hits: int = field.foes_near(at, 58.0).size()
	field.strike_ring(at, 58.0, 5, 120.0, hero, "power")
	if hits > 0:
		hero.heal(1)


func fan_volley() -> void:
	field.add_zone({"owner": hero, "follow": hero, "radius": 0.0, "life": 0.75, "every": 0.24,
		"act": func(_zone: Dictionary) -> void:
			var aim: Vector2 = hero.aim_assist()
			field.sounds.play("bow")
			for index in 5:
				field.hero_shot(hero, hero.position, aim.rotated((index - 2) * 0.17) * 300.0, 2,
					{"look": "arrow", "lifetime": 0.5, "guarding": true})})


func ghost_shot(aim: Vector2) -> void:
	hero.rush(-aim, 0.2, 340.0, 0)
	stealth = 0.9
	field.effect("dust", hero.position + Vector2(0, -8))
	field.add_zone({"owner": hero, "follow": hero, "radius": 16.0, "life": 0.6, "style": "charge", "tint": CYAN,
		"finish": func(_zone: Dictionary) -> void:
			var course: Vector2 = hero.aim_assist() if hero.facing.dot(aim) > 0.0 else aim
			field.sounds.play("bow", 2.0)
			field.quake(3.0, hero)
			field.hero_shot(hero, hero.position, course * 460.0, 12, {"look": "light", "pierce": true, "size": 1.5})})


func arcane_blade(aim: Vector2) -> void:
	hero.shield(1, 6.0, 3)
	field.sounds.play("sword")
	field.add_zone({"owner": hero, "follow": hero, "radius": 58.0, "life": 0.3, "style": "blade", "tint": VIOLET, "aim": aim})
	field.strike_arc(hero.position, aim, 58.0, 7, 150.0, hero, -0.1, "power")
	field.quake(2.5, hero)


func open_rifts(at: Vector2, aim: Vector2) -> void:
	for zone: Dictionary in field.zones:
		if zone.style == "rift" and zone.owner == hero:
			zone.time = zone.life
	var to: Vector2 = field.room.safe_spot(at + aim * 110.0, 9.0, at)
	var pair_of := {"a": at, "b": to}
	for spot: Vector2 in [at, to]:
		field.add_zone({"owner": hero, "at": spot, "radius": 40.0, "life": 8.0, "every": 0.5, "style": "rift",
			"tint": VIOLET, "act": func(zone: Dictionary) -> void:
				for foe: Node2D in field.foes_near(zone.at, zone.radius):
					foe.afflict("curse", 2.0, hero)
					foe.afflict("slow", 1.0, hero)
					field.harm(foe, 1, Vector2.ZERO, 0.0, hero, "power"),
			"touch": func(zone: Dictionary) -> void:
				if rift_rest <= 0.0 and hero.position.distance_to(zone.at) < 9.0:
					hero.arrive(pair_of.b if zone.at == pair_of.a else pair_of.a)
					rift_rest = 1.2})
	hero.arrive(to)
	rift_rest = 1.2


func call_storm(at: Vector2) -> void:
	for foe: Node2D in field.foes_near(at, 180.0):
		foe.afflict("mark", 4.0, hero)
	field.add_zone({"owner": hero, "follow": hero, "radius": 0.0, "life": 1.7, "every": 0.5, "wait": 0.35,
		"act": func(_zone: Dictionary) -> void:
			var targets: Array = field.foes.filter(func(foe: Node2D) -> bool:
				return foe.can_be_hit() and foe.ailments.has("mark"))
			for foe: Node2D in targets:
				field.lightning(foe.position + Vector2(field.rng.randf_range(-20, 20), -150), foe.position + Vector2(0, -12), CYAN)
				field.harm(foe, 2, Vector2.ZERO, 0.0, hero, "power")
			if not targets.is_empty():
				field.sounds.play("thunder", -3.0)
				field.quake(2.0, hero)})


func slow_time(at: Vector2) -> void:
	field.sounds.play("holy", -2.0)
	field.add_zone({"owner": hero, "at": at, "radius": 78.0, "life": 5.0, "every": 0.25, "style": "clock",
		"tint": CYAN, "act": func(zone: Dictionary) -> void:
			for foe: Node2D in field.foes_near(zone.at, zone.radius):
				foe.afflict("slow", 0.5, hero)
			for orb: Node2D in field.orbs:
				if orb.position.distance_to(zone.at) < zone.radius and not orb.slowed:
					orb.slowed = true
					orb.velocity *= 0.4
			for ally: Node2D in field.heroes:
				if ally.position.distance_to(zone.at) < zone.radius:
					ally.energy = minf(ally.max_energy, ally.energy + 2.0)})


func chaos_bolt(at: Vector2, aim: Vector2) -> void:
	var force := stack("chaos")
	spells = spells + 1 if force > 0 else 1
	pile("chaos", 1, 4, 4.5)
	field.hero_shot(hero, at, aim * (190.0 + force * 35.0), 5 + force * 2,
		{"blast": 44.0 + force * 5.0, "size": 1.2 + force * 0.2})
	# O preço vem no terceiro feitiço de cada sequência e nunca derruba.
	if spells % 3 == 0 and hero.health > 1:
		hero.health -= 1
		hero.hurt_time = 0.2
		field.burst(at + Vector2(0, -14), 10, RED)


func shield_allies(at: Vector2, amount: int) -> void:
	for ally: Node2D in field.heroes:
		if ally.position.distance_to(at) < 100.0:
			ally.shield(amount, 6.0)


func condemn(aim: Vector2) -> void:
	var foe := pick(aim, 220.0)
	if foe == null:
		refund()
		return
	foe.doom = maxi(foe.doom, 1) if foe.ailments.has("doom") else 1
	foe.afflict("doom", 10.0, hero)
	field.lightning(hero.position + Vector2(0, -16), foe.position + Vector2(0, -16), GOLD)
	field.harm(foe, 4, Vector2.ZERO, 0.0, hero, "power")
	field.sounds.play("holy")


func plant_banner(at: Vector2, aim: Vector2) -> void:
	field.sounds.play("holy")
	field.add_zone({"owner": hero, "at": field.room.safe_spot(at + aim * 60.0, 9.0, at), "radius": 84.0, "life": 9.0,
		"every": 0.2, "style": "banner", "tint": GOLD, "act": func(zone: Dictionary) -> void:
			for ally: Node2D in field.heroes:
				if ally.position.distance_to(zone.at) < zone.radius:
					ally.banner = 0.35})


func star_rain(aim: Vector2) -> void:
	var foe := pick(aim, 230.0)
	var center: Vector2 = foe.position if foe else hero.position + aim * 70.0
	field.add_zone({"owner": hero, "at": center, "radius": 66.0, "life": 2.4, "every": 0.17, "style": "stars",
		"tint": GOLD, "act": func(zone: Dictionary) -> void:
			var near: Array = field.foes_near(zone.at, zone.radius)
			var spot: Vector2 = zone.at + Vector2.from_angle(field.rng.randf() * TAU) * zone.radius * sqrt(field.rng.randf())
			if zone.beat % 2 == 0 and not near.is_empty():
				spot = near[field.rng.randi() % near.size()].position
			field.lightning(spot + Vector2(30, -130), spot, GOLD, true)
			field.strike_ring(spot, 18.0, 3, 40.0, hero, "power")
			field.burst(spot, 5, GOLD),
		"finish": func(zone: Dictionary) -> void:
			heal_inside(zone.at, zone.radius)
			if hero.position.distance_to(zone.at) > zone.radius:
				heal_inside(hero.position, 20.0)})


func martyrdom() -> void:
	if hero.health <= 1:
		refund()
		return
	hero.health -= 1
	hero.martyr = 1
	field.burst(hero.position + Vector2(0, -14), 14, RED)
	field.ring_wave(hero.position, 100.0, GOLD)
	for ally: Node2D in field.heroes:
		ally.rally = 9.0


func leap(aim: Vector2) -> void:
	var foe := pick(aim, 150.0)
	var goal: Vector2 = foe.position if foe else hero.position + aim * 90.0
	var gap: Vector2 = goal - hero.position
	var distance := maxf(gap.length() - 12.0, 10.0)
	hero.rush(gap.normalized(), distance / 330.0, 330.0, 0, slam.bind(6, 1))
	hero.leaping = true


## Raio que salta de inimigo em inimigo.
func chain(first: Node2D, damage: int, jumps: int) -> void:
	var from: Vector2 = hero.position + Vector2(0, -16)
	var visited: Array = []
	var foe := first
	for jump in jumps:
		visited.append(foe)
		field.lightning(from, foe.position + Vector2(0, -14), CYAN)
		from = foe.position + Vector2(0, -14)
		var spot: Vector2 = foe.position
		if foe.can_be_hit():
			field.harm(foe, damage, Vector2.ZERO, 0.0, hero, "power")
		var next: Array = field.foes_near(spot, 95.0).filter(func(other: Node2D) -> bool: return not visited.has(other))
		if next.is_empty():
			return
		foe = next[0]


func burning_aura() -> void:
	field.add_zone({"owner": hero, "follow": hero, "radius": 46.0, "life": 6.0, "every": 0.4, "style": "flame",
		"tint": FIRE, "act": func(zone: Dictionary) -> void:
			var burning: Array = field.foes_near(zone.at, zone.radius)
			for foe: Node2D in burning:
				foe.afflict("burn", 2.0, hero)
				field.harm(foe, 1, Vector2.ZERO, 0.0, hero, "power")
			siphon(burning.size(), 12)})
