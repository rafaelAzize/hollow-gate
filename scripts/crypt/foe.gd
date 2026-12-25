extends "res://scripts/crypt/actor.gd"
## Base de toda criatura da Cripta.

signal fell(foe: Node2D)

const REPATH := 0.18

@export var max_health := 8

## Tipo, como em battlefield.gd, e número igual em todos os jogos do grupo.
var kind := ""
var serial := 0
var health := 1
var state := "rise"
var clock := 0.0
var left := false
var flash := 0.0
var target: Node2D
var repath := 0.0
## Falso assim que é derrotada; "gone" quando a animação acaba.
var alive := true
## Condições em curso: nome → segundos. "mark", "curse", "doom", "burn", "bleed", "slow" e "stun".
var ailments: Dictionary = {}
var doom := 0
var sting := 0.5
var tormentor: Node2D
## Quem deu o último golpe e de que tipo, para creditar a derrota.
var killer: Node2D
var kill_kind := ""
var worth := 0
## Moedas que deixa cair.
var prize := 0
var gone := false

@onready var agent: NavigationAgent2D = $Agent


func _ready() -> void:
	super()
	health = max_health


func enter(next: String) -> void:
	state = next
	clock = 0.0


func step(delta: float) -> void:
	flash = maxf(0.0, flash - delta)
	suffer(delta)
	# Vale também para quem está atordoado: a lança do Dragoon puxa e segura.
	if push.length() > 2.0:
		travel(push)
		push = push.move_toward(Vector2.ZERO, 620.0 * delta)
	if alive and ailments.has("stun"):
		refresh()
		return
	if alive and ailments.has("slow"):
		delta *= slow_rate()
	clock += delta
	target = field.nearest_hero(position)
	# Sem herói à vista, só terminam de surgir ou de cair.
	if target or state in ["rise", "dead"]:
		think(delta)
	refresh()


## Chefes e altares resistem a atordoar e a boa parte da lentidão.
func is_massive() -> bool:
	return radius > 20.0


func slow_rate() -> float:
	return 0.75 if is_massive() else 0.45


func afflict(ailment: String, seconds: float, source: Node2D = null) -> void:
	if not can_be_hit() or (ailment == "stun" and is_massive()):
		return
	ailments[ailment] = maxf(ailments.get(ailment, 0.0), seconds)
	if source:
		tormentor = source


## Conta o tempo das condições; fogo e sangramento ferem a cada meio segundo.
func suffer(delta: float) -> void:
	if ailments.is_empty():
		return
	for ailment: String in ailments.keys():
		ailments[ailment] -= delta
		if ailments[ailment] <= 0.0:
			ailments.erase(ailment)
	sting -= delta
	if sting <= 0.0:
		sting = 0.5
		for ailment: String in ["bleed", "burn"]:
			if ailments.has(ailment) and can_be_hit():
				field.harm(self, 1, Vector2.ZERO, 0.0, tormentor, ailment)


func think(_delta: float) -> void:
	pass


func to_hero() -> Vector2:
	return target.position - position if target else Vector2.DOWN


func face_hero() -> void:
	left = to_hero().x < 0.0


func can_be_hit() -> bool:
	return alive and state != "rise"


func hurt(amount: int, direction: Vector2, force := 110.0) -> void:
	if not can_be_hit():
		return
	health -= amount
	flash = 0.13
	if force > 0.0:
		push = direction * force
	field.damage_text(amount, position + Vector2(0, -36))
	if health <= 0:
		alive = false
		collision_layer = 0
		enter("dead")
		fell.emit(self)
	elif force > 0.0 or is_massive():
		flinch()


func flinch() -> void:
	pass


## Segue a rota da malha de navegação, mantendo distância dos aliados.
func walk_to(goal: Vector2, speed: float, delta: float) -> void:
	repath -= delta
	if repath <= 0.0:
		repath = REPATH
		agent.target_position = goal
	var next := goal
	if NavigationServer2D.map_get_iteration_id(agent.get_navigation_map()) > 0 and not agent.is_navigation_finished():
		next = agent.get_next_path_position()
	walk((next - position).normalized(), speed)


func walk(heading: Vector2, speed: float) -> float:
	for other: Node2D in field.foes:
		if other != self and other.alive:
			var gap: Vector2 = position - other.position
			if gap.length() < radius + other.radius + 4.0:
				heading += gap.normalized() * 0.7
	return travel(heading.limit_length(1.0) * speed * (slow_rate() if ailments.has("slow") else 1.0))


func tint() -> Color:
	return Color(2.2, 2.0, 2.2) if flash > 0.0 else Color.WHITE


func paint_cell(sheet: Texture2D, extent: Vector2, feet: Vector2, cell: Vector2) -> void:
	skin.draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if left else 1.0, 1))
	skin.draw_texture_rect_region(sheet, Rect2(-feet, extent), Rect2(cell * extent, extent), tint())
	skin.draw_set_transform(Vector2.ZERO)


func paint_health(height: float) -> void:
	if health >= max_health or health <= 0:
		return
	var bar := Rect2(Vector2(-10, -height), Vector2(20, 4))
	skin.draw_rect(bar, Color("#0d0b16"))
	skin.draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(ceilf(18.0 * health / max_health), 2)), Color("#e2525a"))
