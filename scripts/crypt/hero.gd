extends "res://scripts/crypt/actor.gd"
## O jogador dentro da Cripta: movimento, combo, especial, bombas e vida.
## Recebe só intenções (direção e pedidos), venham do teclado ou da rede.

signal fallen_down(hero: Node2D)

const Gate := preload("res://scripts/hollow_gate.gd")
const Classes := preload("res://scripts/classes.gd")
const Powers := preload("res://scripts/crypt/powers.gd")
const Bag := preload("res://scripts/bag.gd")
const STRIDE := 23.0
const EXTRA_HEARTS := 2
const HEAL := 2
## Duração, dano e alcance de cada classe.
const FIGHT := {
	"warrior": {"time": 0.26, "finish": 0.4, "damage": 2, "reach": 34.0},
	"assassin": {"time": 0.23, "finish": 0.23, "damage": 2, "reach": 32.0},
	"mage": {"time": 0.32, "finish": 0.32, "damage": 2, "reach": 0.0},
	"deadeye": {"time": 0.3, "finish": 0.36, "damage": 2, "reach": 0.0},
	"templar": {"time": 0.36, "finish": 0.48, "damage": 3, "reach": 33.0},
	"berserker": {"time": 0.32, "finish": 0.4, "damage": 2, "reach": 35.0},
}
const SPECIAL_POSE := 0.3

## Direção desejada, preenchida por quem controla este herói.
var wish := Vector2.ZERO
## Jogador dono deste herói na sala online, o nome dele e se é o desta tela.
var seat := 0
var title := ""
var mine := true
var look: Texture2D
## Quanto um aliado já fez para levantar este herói, de 0 a 1.
var revive := 0.0
var class_id := "warrior"
var class_info: Dictionary
var facing := Vector2.UP
var looking_left := false
var walking := false
var health := 6
var max_health := 6
var energy := 100.0
var max_energy := 100.0
var dash_cost := 30.0
var walk_speed := 79.0
## Moedas, materiais e melhorias; as poções e bombas também ficam nela.
var bag := Bag.new()
var potions: int:
	get:
		return bag.potions
	set(value):
		bag.potions = value
var bombs: int:
	get:
		return bag.bombs
	set(value):
		bag.bombs = value
var dash_time := 0.0
var dash_direction := Vector2.UP
var swing_time := 0.0
var swing_length := 0.26
var swing_landed := true
var combo := 0
var combo_window := 0.0
var queued := false
var special_time := 0.0
## Investida em curso: direção, velocidade, dano, condição aplicada e o que fazer no fim.
var rush_time := 0.0
var rush_course := Vector2.ZERO
var rush_speed := 0.0
var rush_damage := 0
var rush_ailment := ""
var rush_end := Callable()
var rushed: Array[Node2D] = []
var leaping := false
## Pontos que absorvem golpes por um tempo.
var barrier := 0
var barrier_time := 0.0
## Reforços vindos de qualquer aliado, em segundos.
var guard := 0.0
var guarded := false
var banner := 0.0
var rally := 0.0
var martyr := 0
var level := 1
var xp := 0
var subclass := ""
var powers := Powers.new()
var invulnerable := 0.0
var hurt_time := 0.0
var stride := 0.0
var fallen := false


func prepare(id: String) -> void:
	class_id = id
	look = Profile.hero_sheet(id)
	class_info = Profile.CLASSES[id]
	max_health = class_info.hearts + EXTRA_HEARTS
	health = max_health
	max_energy = class_info.energy
	energy = max_energy
	dash_cost = class_info.get("dash_cost", dash_cost)
	walk_speed = Gate.WALK_SPEED * float(class_info.get("speed", 1.0))
	powers.setup(self, class_id, subclass)


## Recebe a mochila salva e aplica as melhorias. Vem logo depois de prepare().
func carry(saved: Variant) -> void:
	bag.restore(saved)
	wear_gear()
	health = max_health
	energy = max_energy


## Recalcula os atributos da classe com as melhorias compradas.
func wear_gear() -> void:
	max_health = class_info.hearts + EXTRA_HEARTS + bag.tier("armor")
	max_energy = class_info.energy + 12.0 * bag.tier("charm")
	walk_speed = Gate.WALK_SPEED * float(class_info.get("speed", 1.0)) * (1.0 + 0.05 * bag.tier("boots"))


## Aplica o progresso salvo, já validado por Classes.clean().
func restore(progress: Dictionary) -> void:
	level = progress.level
	xp = progress.xp
	take_subclass(progress.subclass)


func progress() -> Dictionary:
	return {"level": level, "xp": xp, "subclass": subclass}


func can_choose() -> bool:
	return level >= Classes.SUBCLASS_LEVEL and subclass.is_empty()


func take_subclass(id: String) -> void:
	subclass = id
	powers.setup(self, class_id, id)


func gain(amount: int) -> void:
	if level >= Classes.MAX_LEVEL:
		return
	xp += amount
	while level < Classes.MAX_LEVEL and xp >= Classes.needed(level):
		xp -= Classes.needed(level)
		level += 1
		field.word("NÍVEL %d" % level, position + Vector2(0, -46), Color("#7fe8ff"))
		field.burst(position + Vector2(0, -14), 18, Color("#7fe8ff"))
		field.sounds.play("level")


## Volta ao estado neutro ao entrar numa sala.
func settle(at: Vector2) -> void:
	point = at
	facing = Vector2.UP
	dash_time = 0.0
	swing_time = 0.0
	special_time = 0.0
	rush_time = 0.0
	leaping = false
	barrier = 0
	guard = 0.0
	banner = 0.0
	rally = 0.0
	martyr = 0
	powers.reset()
	invulnerable = 0.0
	hurt_time = 0.0
	push = Vector2.ZERO
	queued = false
	fallen = false
	revive = 0.0
	energy = max_energy


## Levanta com metade da vida, sem ser atingido por um instante.
func rise() -> void:
	fallen = false
	revive = 0.0
	health = ceili(max_health / 2.0)
	dash_time = 0.0
	swing_time = 0.0
	special_time = 0.0
	rush_time = 0.0
	leaping = false
	queued = false
	push = Vector2.ZERO
	invulnerable = 2.0
	field.word("DE PÉ", position + Vector2(0, -46), Color("#7fe3a0"))
	field.burst(position + Vector2(0, -14), 18, Color("#7fe3a0"))
	field.sounds.play("holy", -3.0)


## Único ponto de entrada de ações, para poder vir de outro jogador.
func request(action: StringName) -> void:
	if fallen:
		return
	match action:
		&"attack": attack()
		&"dash": dash()
		&"special": special()
		&"bomb": throw_bomb()
		&"potion": drink()


func step(delta: float) -> void:
	if fallen:
		refresh()
		return
	invulnerable = maxf(0.0, invulnerable - delta)
	hurt_time = maxf(0.0, hurt_time - delta)
	combo_window = maxf(0.0, combo_window - delta)
	advance_swing(delta)
	special_time = maxf(0.0, special_time - delta)
	advance_boosts(delta)
	powers.step(delta)
	walking = not wish.is_zero_approx()
	if walking and dash_time <= 0.0 and swing_time <= 0.0 and special_time <= 0.0 and rush_time <= 0.0:
		facing = wish
		if not is_zero_approx(wish.x):
			looking_left = wish.x < 0.0
	var speed := walk_speed * powers.speed_scale()
	if swing_time > 0.0:
		speed *= 0.45
	elif special_time > 0.0:
		speed *= 0.6
	var movement := wish * speed
	if rush_time > 0.0:
		movement = rush_course * rush_speed
		push = Vector2.ZERO
	elif dash_time > 0.0:
		dash_time = maxf(0.0, dash_time - delta)
		movement = dash_direction * Gate.DASH_SPEED * 1.15
	else:
		energy = minf(max_energy, energy + delta * 21.0)
	movement += push
	push = push.move_toward(Vector2.ZERO, 700.0 * delta)
	var walked := travel(movement)
	if rush_time > 0.0:
		advance_rush(delta)
	if walking and dash_time <= 0.0:
		stride += walked
		if stride >= STRIDE:
			stride = 0.0
			if mine:
				field.sounds.play("step", -7.0)
	if field.room.spiked(position):
		take_hit(1, position + facing * 4.0)
	refresh()


func dash() -> void:
	if energy < dash_cost or dash_time > 0.0 or rush_time > 0.0:
		return
	energy -= dash_cost
	dash_direction = facing if wish.is_zero_approx() else wish
	dash_time = 0.17
	invulnerable = maxf(invulnerable, 0.26)
	swing_time = 0.0
	field.sounds.play("dash")
	field.effect("dust", point + Vector2(0, -6))


func attack() -> void:
	if special_time > 0.0 or dash_time > 0.0 or rush_time > 0.0:
		return
	if swing_time > 0.0:
		# Um toque adiantado já deixa o próximo golpe na fila.
		queued = queued or swing_time < swing_length * 0.6
		return
	queued = false
	combo = (combo + 1) % 3 if combo_window > 0.0 else 0
	var fight: Dictionary = FIGHT[class_id]
	swing_length = (fight.finish if combo == 2 else fight.time) * powers.swing_scale()
	swing_time = swing_length
	swing_landed = false
	combo_window = swing_length + 0.35
	field.sounds.attack(class_id, mine)
	field.note(&"swing", [seat])
	if fight.reach > 0.0:
		push += facing * (95.0 if combo == 2 else 45.0)


func advance_swing(delta: float) -> void:
	if swing_time <= 0.0:
		return
	swing_time = maxf(0.0, swing_time - delta)
	if not swing_landed and 1.0 - swing_time / swing_length >= 0.25:
		swing_landed = true
		land_swing()
	if swing_time <= 0.0 and queued:
		attack()


func land_swing() -> void:
	var fight: Dictionary = FIGHT[class_id]
	var last := combo == 2
	if fight.reach == 0.0:
		var course := aim_assist()
		powers.swung(course)
		if class_id == "mage":
			field.hero_shot(self, point, course * 235.0, 4 if last else fight.damage, {"kind": "basic"})
			return
		# No auge da pressa, o Predator dispara três flechas de uma vez.
		var spread: Array = [0.0]
		if subclass == "berserker" and powers.stack("haste") >= 5:
			spread = [0.0, 0.16, -0.16]
		for turn: float in spread:
			field.hero_shot(self, point, course.rotated(turn) * 340.0, 3 if last else fight.damage,
				{"kind": "basic", "look": "arrow", "pierce": last, "lifetime": 0.75})
		return
	powers.swung(facing)
	var heavy := last and class_id in ["warrior", "templar"]
	var damage: int = fight.damage + (2 if heavy else 1 if last else 0)
	var reach: float = fight.reach + (7.0 if heavy else 0.0)
	# Os machados do Berserker abrem um arco bem maior.
	var width := -0.4 if class_id == "berserker" else 0.1
	if field.strike_arc(point, facing, reach, damage, 145.0 if heavy else 100.0, self, width):
		field.quake(2.6 if heavy else 1.4, self)


## Puxa o tiro para o inimigo mais alinhado com a mira.
func aim_assist() -> Vector2:
	var best := facing
	var closest := 0.85
	for foe: Node2D in field.foes:
		var gap: Vector2 = foe.point - point
		if foe.can_be_hit() and gap.length() < 200.0 and facing.dot(gap.normalized()) > closest:
			closest = facing.dot(gap.normalized())
			best = gap.normalized()
	return best


func special() -> void:
	var price: float = powers.cost()
	if energy < price or special_time > 0.0 or dash_time > 0.0 or rush_time > 0.0:
		return
	energy -= price
	swing_time = 0.0
	queued = false
	field.sounds.play("special", -3.0)
	powers.cast()


## Investida: atravessa inimigos, ferindo cada um uma vez, e no fim chama "after".
func rush(course: Vector2, duration: float, speed: float, damage: int, after := Callable(), ailment := "") -> void:
	rush_course = course
	rush_time = duration
	rush_speed = speed
	rush_damage = damage
	rush_end = after
	rush_ailment = ailment
	rushed.clear()
	leaping = false
	swing_time = 0.0
	invulnerable = maxf(invulnerable, duration + 0.2)
	if damage > 0 and not course.is_zero_approx():
		facing = course
		if not is_zero_approx(course.x):
			looking_left = course.x < 0.0
	field.sounds.play("dash")
	field.effect("dust", point + Vector2(0, -6))


func advance_rush(delta: float) -> void:
	rush_time -= delta
	if rush_damage > 0:
		for foe: Node2D in field.foes_near(point, 15.0):
			if not rushed.has(foe):
				rushed.append(foe)
				field.harm(foe, rush_damage, rush_course, 170.0, self, "power")
				field.spark(foe.position + Vector2(0, -16))
				if rush_ailment == "bleed":
					foe.afflict("bleed", 4.0, self)
				elif rush_ailment == "stun":
					foe.afflict("stun", 1.4, self)
		field.clear_orbs(point, 18.0)
		field.break_urns(point, 10.0)
	if rush_time <= 0.0:
		rush_time = 0.0
		leaping = false
		if rush_end.is_valid():
			rush_end.call()


## Surge do lado de um inimigo, num ponto livre em volta dele.
func blink_to(foe: Node2D) -> void:
	var side: Vector2 = (foe.position - point).normalized()
	field.effect("dust", point + Vector2(0, -8))
	for turn: float in [0.0, 0.8, -0.8, 1.6, -1.6, PI]:
		var landing: Vector2 = foe.position + side.rotated(turn) * (foe.radius + 13.0)
		if field.room.is_free(landing, 6.0):
			point = landing
			break
	facing = (foe.position - point).normalized()
	looking_left = facing.x < 0.0


func arrive(at: Vector2) -> void:
	field.effect("dust", point + Vector2(0, -8))
	point = at
	field.effect("dust", point + Vector2(0, -8))
	field.sounds.play("portal", -8.0)


## Soma barreira até "limit"; o prazo recomeça.
func shield(amount: int, seconds: float, limit := 5) -> void:
	barrier = maxi(barrier, mini(barrier + amount, limit))
	barrier_time = seconds


func advance_boosts(delta: float) -> void:
	guard = maxf(0.0, guard - delta)
	banner = maxf(0.0, banner - delta)
	rally = maxf(0.0, rally - delta)
	barrier_time -= delta
	if barrier_time <= 0.0:
		barrier = 0


func throw_bomb() -> void:
	if bombs <= 0 or special_time > 0.0:
		return
	bombs -= 1
	field.sounds.play("dash", -4.0)
	field.toss_bomb(point, facing, self)


func drink() -> void:
	if potions <= 0 or health >= max_health:
		return
	potions -= 1
	heal(HEAL)


func heal(amount: int) -> void:
	health = mini(max_health, health + amount)
	field.sounds.play("heal")
	field.burst(point + Vector2(0, -14), 12, Color("#7fe3a0"))


## A barreira segura um golpe por ponto; a aura do Doomguard segura um a cada dois.
func absorb(from: Vector2) -> bool:
	guarded = guard > 0.0 and not guarded
	if not guarded and barrier <= 0:
		return false
	if not guarded:
		barrier -= 1
	invulnerable = 0.6
	push = (point - from).normalized() * 60.0
	field.spark(point + Vector2(0, -14))
	field.sounds.play("hit", -4.0)
	return true


## Devolve true se o golpe pegou de fato.
func take_hit(amount: int, from: Vector2) -> bool:
	if invulnerable > 0.0 or fallen or not field.active:
		return false
	if absorb(from):
		return true
	health = maxi(0, health - amount)
	invulnerable = 1.0
	hurt_time = 0.22
	swing_time = 0.0
	queued = false
	push = (point - from).normalized() * 150.0
	field.sounds.play("hurt")
	field.quake(3.5, self)
	field.rumble(0.6, 0.2, self)
	if health == 0:
		fallen = true
		fallen_down.emit(self)
	return true


## Verdadeiro enquanto o golpe giratório acompanha este herói.
func whirling() -> bool:
	return field.zones.any(func(zone: Dictionary) -> bool:
		return zone.style == "whirl" and zone.get("follow") == self)


func paint() -> void:
	var canvas := skin
	var sheet := look
	var back := facing.y < -0.5
	var elapsed: float = field.elapsed
	var extras := Fx.has_extras(sheet)
	if fallen:
		Fx.draw_shadow(canvas, Vector2.ZERO, 31.0)
		if extras:
			Fx.draw_body(canvas, sheet, Vector2.ZERO, Vector2(1, 9), Color.WHITE, looking_left)
			return
		var side := -1.0 if looking_left else 1.0
		canvas.draw_set_transform(Vector2(-16 * side, -4), -PI / 2.0 * side, Vector2(side, 1))
		canvas.draw_texture_rect_region(sheet, Rect2(-Fx.FEET + Vector2(0, 8), Fx.FRAME), Rect2(Vector2.ZERO, Fx.FRAME))
		canvas.draw_set_transform(Vector2.ZERO)
		return
	var cell := Vector2(posmod(floori(elapsed * 4.0), 4), 2 if back else 0)
	var progress := 1.0 - swing_time / swing_length
	if special_time > 0.0 or rush_time > 0.0:
		cell = Vector2(2, 6 if back else 5)
	elif swing_time > 0.0:
		cell = Fx.body_cell(back, progress)
	elif walking or dash_time > 0.0:
		cell = Vector2(posmod(floori(elapsed * 11.0), 6), 3 if back else 1)
	cell = Fx.side_cell(sheet, cell, facing)
	if extras and whirling():
		cell = Vector2(2 + posmod(floori(elapsed * 14.0), 4), 9)
	elif extras and hurt_time > 0.0:
		cell = Vector2(0, 9)
	Fx.draw_shadow(canvas, Vector2.ZERO)
	if swing_time > 0.0 and back:
		Fx.draw_swing(canvas, class_id, Vector2.ZERO, facing, looking_left, progress, combo)
	if dash_time > 0.0:
		for step_back: int in [3, 2, 1]:
			Fx.draw_body(canvas, sheet, -dash_direction * 9.0 * step_back, cell,
				Color(0.3, 0.85, 1.0, 0.5 - step_back * 0.12), looking_left)
	var tint := Color.WHITE
	if hurt_time > 0.0:
		tint = Color(2.0, 0.7, 0.7)
	elif invulnerable > 0.0 and special_time <= 0.0 and rush_time <= 0.0 and dash_time <= 0.0 and posmod(floori(invulnerable * 14.0), 2) == 1:
		tint.a = 0.35
	if powers.stealth > 0.0:
		tint = Color(0.6, 0.5, 1.0, 0.4)
	elif rally > 0.0 or powers.stack("fury") >= 3:
		tint = tint * Color(1.25, 1.0, 0.9)
	if rush_time > 0.0 and rush_damage > 0:
		for step_back: int in [3, 2, 1]:
			Fx.draw_body(canvas, sheet, -rush_course * 11.0 * step_back, cell,
				Color(class_info.tint, 0.5 - step_back * 0.12), looking_left)
	var lift := Vector2(0, -18.0 * sin(minf(rush_time * 6.0, PI))) if leaping else Vector2.ZERO
	Fx.draw_body(canvas, sheet, lift, cell, tint, looking_left)
	if barrier > 0 or guard > 0.0:
		var tone := Color("#7fe8ff") if barrier > 0 else Color("#ffd880")
		canvas.draw_arc(Vector2(0, -15), 20.0, 0.0, TAU, 32, Color(tone, 0.55 + 0.2 * sin(elapsed * 6.0)), 1.0)
		canvas.draw_arc(Vector2(0, -15), 20.0, -2.4, -1.2, 12, Color.WHITE, 1.0)
	if swing_time > 0.0 and not back:
		Fx.draw_swing(canvas, class_id, Vector2.ZERO, facing, looking_left, progress, combo)
