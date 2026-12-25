extends "res://scripts/crypt/foe.gd"
## The Hollow Guardian. Abaixo da metade da vida fica mais rápido e chama mortos.

signal enraged

const SHEET := preload("res://assets/sprites/crypt/guardian.png")
const EXTENT := Vector2(136, 104)
const FEET := Vector2(66, 98)
const SLAM_RADIUS := 42.0
const CHARGE_SPEED := 285.0

var aim := Vector2.DOWN
var furious := false
var turn := 0
var released := false


func _ready() -> void:
	super()
	radius = 24.0
	state = "asleep"


func can_be_hit() -> bool:
	return alive and state != "asleep" and state != "wake"


func pace() -> float:
	return 0.72 if furious else 1.0


func slam_spot() -> Vector2:
	return position + aim * Vector2(40, 30)


func think(delta: float) -> void:
	push = Vector2.ZERO
	var gap := to_hero()
	match state:
		"chase":
			face_hero()
			walk_to(target.position, 58.0 if furious else 42.0, delta)
			if clock > 0.9 * pace():
				choose(gap)
		"windup":
			if clock > 0.8 * pace():
				enter("slam")
				field.quake(6.0)
				field.sounds.play("slam")
				field.burst(slam_spot(), 14, Color("#8a80a8"))
				for hero: Node2D in field.heroes:
					if flat_distance(hero.position, slam_spot()) < SLAM_RADIUS:
						hero.take_hit(1, slam_spot())
				field.shockwave(slam_spot(), 170.0 if furious else 120.0)
		"slam":
			if clock > 0.75 * pace():
				enter("chase")
		"cast":
			if clock > 0.85 * pace() and not released:
				released = true
				field.sounds.play("curse", 2.0)
				volley(12, 0.0)
			if furious and clock > 1.15 and clock - delta <= 1.15:
				volley(12, PI / 12.0)
				field.sounds.play("curse", 2.0)
			if clock > (1.7 if furious else 1.3):
				enter("chase")
		"aim":
			if clock < 0.5 * pace():
				aim = gap.normalized()
				face_hero()
			if clock > 0.85 * pace():
				enter("charge")
				field.sounds.play("roar", -8.0)
		"charge":
			charge(delta)
		"stunned":
			if clock > 1.7:
				enter("chase")
		"dead":
			gone = false


func volley(amount: int, twist: float) -> void:
	var base := to_hero().angle() + twist
	for index in amount:
		var direction := Vector2.from_angle(base + index * TAU / amount)
		field.shoot(position + direction * 22.0, direction * (108.0 if furious else 92.0))


## Distância no chão, achatada como as elipses desenhadas nele.
func flat_distance(to: Vector2, from: Vector2) -> float:
	var gap := to - from
	return Vector2(gap.x, gap.y / 0.7).length()


func choose(gap: Vector2) -> void:
	aim = gap.normalized()
	turn += 1
	if gap.length() < 66.0:
		enter("windup")
	elif turn % 2:
		released = false
		enter("cast")
	else:
		enter("aim")


func charge(delta: float) -> void:
	var pillar: Node2D = field.room.pillar_near(position + aim * 14.0, 20.0)
	for hero: Node2D in field.heroes:
		if hero.position.distance_to(position) < 30.0:
			hero.take_hit(1, position)
	if pillar:
		pillar.shatter()
		field.burst(pillar.position + Vector2(0, -24), 24, Color("#8a80a8"))
	var advanced := travel(aim * CHARGE_SPEED)
	if pillar or advanced < CHARGE_SPEED * delta * 0.4 or clock > 1.5:
		field.quake(5.0)
		field.sounds.play("slam")
		enter("stunned")


func flinch() -> void:
	field.sounds.play("hit")
	if not furious and health <= max_health / 2:
		furious = true
		enraged.emit()


func paint() -> void:
	var cell := Vector2.ZERO
	var side := false
	var bob := 0.0
	match state:
		"asleep":
			cell = Vector2(1, 2)
		"wake":
			cell = Vector2(1, 2) if clock < 0.6 else Vector2(0, 2) if clock < 0.9 else Vector2(2, 2)
		"chase":
			# De lado, de costas ou de frente, conforme a direção do herói.
			var gap := to_hero()
			var beat := posmod(floori(clock * 4.0), 2)
			bob = float(beat)
			side = absf(gap.x) > absf(gap.y) * 1.3
			cell = Vector2(1 + beat, 0) if side else Vector2(3, 0) if gap.y < 0.0 else Vector2(3 * beat, 1)
		"windup":
			cell = Vector2(1, 1)
		"slam":
			cell = Vector2(2, 1)
		"cast":
			cell = Vector2(2, 2)
		"aim":
			cell = Vector2(0, 1)
		"charge":
			side = absf(aim.x) > absf(aim.y) * 0.6
			cell = Vector2(1 + posmod(floori(clock * 12.0), 2), 0) if side else Vector2(3, 0) if aim.y < 0.0 else Vector2(3, 1)
		"stunned":
			cell = Vector2(1, 2) if clock > 0.2 else Vector2(0, 2)
		"dead":
			cell = [Vector2(0, 2), Vector2(1, 2), Vector2(3, 2)][clampi(floori(clock / 0.6), 0, 2)]
	Fx.draw_shadow(skin, Vector2.ZERO, 57.0)
	var turned := left
	# Só os quadros de lado são espelhados; a espada não troca de mão nos outros.
	left = side and turned
	paint_cell(SHEET, EXTENT, FEET - Vector2(0, bob), cell)
	left = turned


## Marcas no chão que avisam onde o golpe vai cair.
func paint_warning(canvas: CanvasItem) -> void:
	if state == "windup":
		var grow := minf(clock / (0.8 * pace()), 1.0)
		canvas.draw_set_transform(slam_spot().round(), 0.0, Vector2(1, 0.7))
		canvas.draw_circle(Vector2.ZERO, SLAM_RADIUS, Color(1.0, 0.25, 0.35, 0.16))
		canvas.draw_circle(Vector2.ZERO, SLAM_RADIUS * grow, Color(1.0, 0.25, 0.35, 0.26))
		canvas.draw_arc(Vector2.ZERO, SLAM_RADIUS, 0.0, TAU, 40, Color("#ff5a70"), 1.5)
	elif state == "aim":
		canvas.draw_set_transform(position.round(), aim.angle())
		canvas.draw_rect(Rect2(0, -16, 320, 32), Color(1.0, 0.25, 0.35, 0.18))
		for step in 8:
			var x := fposmod(clock * 160.0, 40.0) + step * 40.0
			canvas.draw_line(Vector2(x, -10), Vector2(x + 9, 0), Color("#ff5a70"), 2.0)
			canvas.draw_line(Vector2(x + 9, 0), Vector2(x, 10), Color("#ff5a70"), 2.0)
	canvas.draw_set_transform(Vector2.ZERO)
