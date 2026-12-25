extends RefCounted
## Desenho dos golpes de cada classe, usado no santuário e na Cripta.

const SLASH := preload("res://assets/sprites/slash_warrior.png")
const CUTS := preload("res://assets/sprites/slash_assassin.png")
const ARM := preload("res://assets/sprites/sword_arm.png")
const CIRCLE := preload("res://assets/sprites/cast_circle.png")
const BOLT := preload("res://assets/sprites/magic_bolt.png")
const MACE := preload("res://assets/sprites/mace_arm.png")
const SHOTS := {
	"arrow": preload("res://assets/sprites/shot_arrow.png"),
	"light": preload("res://assets/sprites/shot_light.png"),
	"star": preload("res://assets/sprites/shot_star.png"),
	"spear": preload("res://assets/sprites/shot_spear.png"),
	"axe": preload("res://assets/sprites/shot_axe.png"),
}
const CHEST := Vector2(0, -13)
const FRAME := Vector2(48, 40)
const FEET := Vector2(24, 38)
const SLASH_SIZE := Vector2(72, 72)


## Quadro do corpo durante o golpe: preparo, dois de ataque e recuo.
static func body_cell(back: bool, progress: float) -> Vector2:
	var frame := 0
	if progress > 0.72:
		frame = 3
	elif progress > 0.4:
		frame = 2
	elif progress > 0.14:
		frame = 1
	return Vector2(frame, 6 if back else 5)


## Folhas com as linhas 7 e 8 têm vista de lado para parado e andando; as outras usam a de frente.
static func side_cell(sheet: Texture2D, cell: Vector2, direction: Vector2) -> Vector2:
	if cell.y < 2.0 and absf(direction.x) > 0.5 and sheet.get_height() >= 9 * int(FRAME.y):
		return cell + Vector2(0, 7)
	return cell


## Folhas com a linha 9 têm quadros próprios de dano, caído e giro (frente, direita, costas, esquerda).
static func has_extras(sheet: Texture2D) -> bool:
	return sheet.get_height() >= 10 * int(FRAME.y)


static func draw_body(canvas: CanvasItem, sheet: Texture2D, point: Vector2, cell: Vector2,
		tint: Color, left: bool) -> void:
	# Espelha em torno do pixel central para o herói não pular ao virar.
	canvas.draw_set_transform(point.round() + Vector2(1.0 if left else 0.0, 0), 0.0,
		Vector2(-1.0 if left else 1.0, 1))
	canvas.draw_texture_rect_region(sheet, Rect2(-FEET, FRAME), Rect2(cell * FRAME, FRAME), tint)
	canvas.draw_set_transform(Vector2.ZERO)


static func draw_shadow(canvas: CanvasItem, point: Vector2, width := 23.0) -> void:
	var tint := Color(0.1, 0.09, 0.17, 0.62)
	var half := floorf(width / 2.0)
	canvas.draw_rect(Rect2(point + Vector2(2 - half, -3), Vector2(width - 4, 1)), tint)
	canvas.draw_rect(Rect2(point + Vector2(-half, -2), Vector2(width, 3)), tint)
	canvas.draw_rect(Rect2(point + Vector2(3 - half, 1), Vector2(width - 6, 1)), tint)


## combo: 0 desce, 1 sobe e 2 é o golpe final, maior e dourado.
static func draw_swing(canvas: CanvasItem, class_id: String, point: Vector2, direction: Vector2,
		left: bool, progress: float, combo := 0) -> void:
	var origin := point.round() + CHEST
	var angle := direction.angle()
	var side := -1.0 if left else 1.0
	match class_id:
		"mage":
			draw_cast(canvas, origin, direction, progress)
		"deadeye":
			pass
		"berserker":
			for blow in 2:
				var phase := progress * 1.35 - blow * 0.35
				if phase >= 0.0 and phase < 1.0:
					draw_sweep(canvas, null, origin, angle, side * (1.0 if blow == 0 else -1.0), phase, 1,
						Color(1.0, 0.62, 0.4))
		"templar":
			draw_sweep(canvas, MACE, origin, angle, -side if combo == 1 else side, progress, 1, Color(1.0, 0.95, 0.75))
		"assassin":
			for cut in 2:
				draw_cut(canvas, origin, angle, side * (1.0 if cut == 0 else -1.0),
					progress * 1.45 - cut * 0.45)
		_:
			if combo == 1:
				side = -side
			draw_sweep(canvas, ARM, origin, angle, side, progress, 1 if combo == 2 else 0, Color.WHITE)
	canvas.draw_set_transform(Vector2.ZERO)


## Arco do golpe com o braço e a arma varrendo junto. Sem "arm", só o rastro: a arma já está no corpo.
static func draw_sweep(canvas: CanvasItem, arm: Texture2D, origin: Vector2, angle: float, side: float,
		progress: float, row: int, tint: Color) -> void:
	var frame := clampi(floori(progress * 6.0), 0, 5)
	canvas.draw_set_transform(origin, angle, Vector2(1, side))
	canvas.draw_texture_rect_region(SLASH, Rect2(-SLASH_SIZE / 2.0, SLASH_SIZE),
		Rect2(Vector2(frame, row) * SLASH_SIZE, SLASH_SIZE), tint)
	if arm == null:
		return
	# A arma recua um instante antes de varrer.
	var sweep := -1.9 if progress < 0.12 else lerpf(-1.8, 1.35, minf((progress - 0.12) * 1.9, 1.0))
	var blade := angle + side * sweep
	canvas.draw_set_transform(origin + Vector2(0, 2) + Vector2.from_angle(blade) * 5.0, blade, Vector2(1, side))
	canvas.draw_texture(arm, Vector2(-3, -floorf(arm.get_height() / 2.0)))


## Só o rastro: as adagas já estão nos quadros de ataque do corpo.
static func draw_cut(canvas: CanvasItem, origin: Vector2, angle: float, side: float, phase: float) -> void:
	if phase < 0.0 or phase >= 1.0:
		return
	canvas.draw_set_transform(origin, angle, Vector2(1, side))
	canvas.draw_texture_rect_region(CUTS, Rect2(-SLASH_SIZE / 2.0, SLASH_SIZE),
		Rect2(Vector2(floori(phase * 6.0), 0) * SLASH_SIZE, SLASH_SIZE))


static func draw_cast(canvas: CanvasItem, origin: Vector2, direction: Vector2, progress: float) -> void:
	var frame := clampi(floori(progress * 6.0), 0, 5)
	# Visto de lado, o círculo rúnico fica achatado na direção do disparo.
	canvas.draw_set_transform(origin + direction * 15.0, direction.angle(), Vector2(0.5, 0.85))
	canvas.draw_texture_rect_region(CIRCLE, Rect2(-24, -24, 48, 48), Rect2(frame * 48, 0, 48, 48))


static func draw_bolt(canvas: CanvasItem, place: Vector2, angle: float, time: float, look := "bolt", size := 1.0) -> void:
	if SHOTS.has(look):
		var picture: Texture2D = SHOTS[look]
		var half := Vector2(picture.get_size()) / 2.0
		canvas.draw_set_transform(place.round(), time * 22.0 if look == "axe" else angle, Vector2.ONE * size)
		canvas.draw_texture(picture, -half if look == "axe" else Vector2(6.0 - half.x * 2.0, -half.y).round())
	else:
		var frame := posmod(floori(time * 26.0), 4)
		canvas.draw_set_transform(place.round(), angle, Vector2.ONE * size)
		canvas.draw_texture_rect_region(BOLT, Rect2(-24, -8, 32, 16), Rect2(frame * 32, 0, 32, 16))
	canvas.draw_set_transform(Vector2.ZERO)


## Parte da área que fica no chão, sob os personagens.
static func draw_zone_floor(canvas: CanvasItem, zone: Dictionary, elapsed: float) -> void:
	if zone.style in ["", "clone", "whirl", "blade", "charge"]:
		return
	var fade := minf(minf(zone.time * 5.0, 1.0), (zone.life - zone.time) * 3.0)
	if fade <= 0.0:
		return
	var tint: Color = zone.tint
	var radius: float = zone.radius
	canvas.draw_set_transform(zone.at.round(), 0.0, Vector2(1, 0.7))
	canvas.draw_circle(Vector2.ZERO, radius, Color(tint, 0.13 * fade))
	canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(tint, 0.8 * fade), 1.5)
	match zone.style:
		"clock":
			for hour in 12:
				var spoke := Vector2.from_angle(hour * TAU / 12.0)
				canvas.draw_line(spoke * (radius - 7.0), spoke * (radius - 2.0), Color(tint, fade), 1.5)
			canvas.draw_line(Vector2.ZERO, Vector2.from_angle(elapsed * 0.9) * radius * 0.8, Color(tint, fade), 1.5)
			canvas.draw_line(Vector2.ZERO, Vector2.from_angle(elapsed * 0.2) * radius * 0.5, Color(tint, fade), 2.0)
		"rift":
			canvas.draw_circle(Vector2.ZERO, 13.0, Color(0.08, 0.02, 0.16, fade))
			for ring in 3:
				canvas.draw_arc(Vector2.ZERO, 13.0 - ring * 4.0, elapsed * (3.0 + ring), elapsed * (3.0 + ring) + 4.2, 20, Color(tint, fade), 1.5)
		"aura", "banner", "stars":
			for turn in 2:
				var points := PackedVector2Array()
				for corner in 4:
					points.append(Vector2.from_angle(elapsed * 0.4 + turn * PI + corner * TAU / 3.0) * radius * 0.92)
				canvas.draw_polyline(points, Color(tint, 0.35 * fade), 1.0)
	canvas.draw_set_transform(Vector2.ZERO)


## Parte da área que aparece por cima: chamas, lâminas, clones e estandarte.
static func draw_zone_top(canvas: CanvasItem, zone: Dictionary, elapsed: float) -> void:
	var at: Vector2 = zone.at.round()
	var tint: Color = zone.tint
	match zone.style:
		"flame":
			for flame in 14:
				var life := fposmod(elapsed * 1.6 + flame * 0.37, 1.0)
				var spot: Vector2 = Vector2.from_angle(flame * 2.4) * zone.radius * (0.35 + 0.6 * fposmod(flame * 0.618, 1.0))
				var tip := (at + Vector2(spot.x, spot.y * 0.7 - life * 16.0)).round()
				var width := roundf(4.0 * (1.0 - life))
				canvas.draw_rect(Rect2(tip - Vector2(width / 2.0, 0), Vector2(width, width + 2.0)), Color(tint, 0.85 * (1.0 - life)))
				canvas.draw_rect(Rect2(tip, Vector2.ONE), Color(1, 1, 0.85, 1.0 - life))
		"whirl":
			var frame := posmod(floori(elapsed * 18.0), 3) + 1
			for half in 2:
				canvas.draw_set_transform(at + CHEST, elapsed * 15.0 + half * PI, Vector2.ONE * zone.radius / 34.0)
				canvas.draw_texture_rect_region(SLASH, Rect2(-SLASH_SIZE / 2.0, SLASH_SIZE),
					Rect2(Vector2(frame, 1) * SLASH_SIZE, SLASH_SIZE), tint.lightened(0.35))
		"blade":
			var frame := clampi(floori(zone.time / zone.life * 6.0), 0, 5)
			canvas.draw_set_transform(at + CHEST, zone.aim.angle(), Vector2.ONE * zone.radius / 36.0)
			canvas.draw_texture_rect_region(SLASH, Rect2(-SLASH_SIZE / 2.0, SLASH_SIZE),
				Rect2(Vector2(frame, 0) * SLASH_SIZE, SLASH_SIZE), Color(1.3, 0.6, 1.6))
		"clone":
			var fade := minf((zone.life - zone.time) * 2.0, 1.0) * 0.7
			var hero: Node2D = zone.owner
			var swinging: bool = zone.swing > 0.0
			var back: bool = zone.aim.y < -0.5
			var cell := body_cell(back, 1.0 - zone.swing / 0.2) if swinging else Vector2(posmod(floori(elapsed * 4.0), 4), 2 if back else 0)
			var sheet := Profile.hero_sheet(hero.class_id)
			draw_body(canvas, sheet, at, side_cell(sheet, cell, zone.aim), Color(tint, fade), zone.aim.x < 0.0)
			if swinging:
				draw_swing(canvas, hero.class_id, at, zone.aim, zone.aim.x < 0.0, 1.0 - zone.swing / 0.2)
		"charge":
			var grow: float = zone.time / zone.life
			canvas.draw_arc(at + CHEST, 22.0 * (1.0 - grow) + 3.0, 0.0, TAU, 24, Color(tint, grow), 1.5)
		"banner":
			var wave := roundf(sin(elapsed * 4.0) * 1.5)
			canvas.draw_rect(Rect2(at + Vector2(-1, -44), Vector2(3, 45)), Color("#0d0b16"))
			canvas.draw_rect(Rect2(at + Vector2(0, -43), Vector2(1, 43)), Color("#dea454"))
			canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(2, -43), at + Vector2(20, -41 + wave),
				at + Vector2(15, -33 + wave), at + Vector2(20, -25 + wave), at + Vector2(2, -26)]), Color("#aa2836"))
			canvas.draw_rect(Rect2(at + Vector2(6, -37 + wave), Vector2(1, 7)), Color("#ffe28c"))
			canvas.draw_rect(Rect2(at + Vector2(4, -35 + wave), Vector2(5, 1)), Color("#ffe28c"))
	canvas.draw_set_transform(Vector2.ZERO)
