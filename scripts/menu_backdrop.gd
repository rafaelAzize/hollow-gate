extends Node2D
## Santuário animado atrás do menu principal.

const Art := preload("res://scripts/chamber_art.gd")
const Lights := preload("res://scripts/lights.gd")
const PORTAL_SHADER := preload("res://scripts/portal.gdshader")
const PORTAL_MASK := preload("res://assets/sprites/portal_mask.png")
const FIRE := preload("res://assets/sprites/campfire.png")
const FLAME := preload("res://assets/sprites/candle_flame.png")
const FOG := preload("res://assets/sprites/fog.png")
const SLASH := preload("res://assets/sprites/slash.png")
const SWORD := preload("res://assets/sprites/sword.png")
## Onde cada classe espera; o segundo valor diz se olha para a esquerda.
const PLACES := {
	"assassin": [Vector2(182, 204), false],
	"deadeye": [Vector2(330, 206), true],
	"warrior": [Vector2(232, 214), false],
	"mage": [Vector2(284, 220), true],
	"templar": [Vector2(206, 240), false],
	"berserker": [Vector2(258, 246), true],
}
const FRAME := Vector2(48, 40)
const GATE := Vector2(256, 114)
const HOME_X := 130.0
const POSE_CYCLE := 2.0
const POSE_TIME := 0.3

## Classe em destaque; vazio ilumina todas.
var highlight := "":
	set(value):
		if value != highlight:
			pose_clock = POSE_CYCLE - 0.35
		highlight = value
## Classe que está entrando no portal, e quanto já andou (0 a 1).
var traveller := ""
var journey := 0.0
## Skin em exibição na tela de personagens, por classe.
var preview: Dictionary = {}
var pose_clock := 0.0
var drift := 0.0
var elapsed := 0.0
var actors := Node2D.new()
var portal_material := ShaderMaterial.new()


func _ready() -> void:
	add_child(Art.new())
	var portal := Sprite2D.new()
	portal.texture = PORTAL_MASK
	portal.centered = false
	portal.position = Vector2(225, 45)
	portal_material.shader = PORTAL_SHADER
	portal.material = portal_material
	add_child(portal)
	actors.draw.connect(draw_actors)
	add_child(actors)
	var lights := Lights.new()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	lights.material = additive
	add_child(lights)


func _process(delta: float) -> void:
	portal_material.set_shader_parameter("animate", not Profile.reduced_motion)
	if not Profile.reduced_motion:
		elapsed += delta
		pose_clock = fmod(pose_clock + delta, POSE_CYCLE)
		# O cenário acompanha o mouse de leve, sempre em pixels inteiros.
		var aim := clampf(get_viewport().get_mouse_position().x / 256.0 - 1.0, -1.0, 1.0)
		drift = lerpf(drift, aim, 1.0 - exp(-delta * 4.0))
	else:
		drift = 0.0
	position.x = HOME_X - roundf(drift * 5.0)
	actors.queue_redraw()


func draw_actors() -> void:
	for candle in Lights.CANDLES:
		var flame := posmod(floori(elapsed * 9.0 + candle.x * 1.7), 4)
		actors.draw_texture_rect_region(FLAME, Rect2(candle.x - 2, candle.y - 6, 5, 7),
			Rect2(flame * 5, 0 if candle.z > 0.0 else 7, 5, 7))
	var fire := posmod(floori(elapsed * 11.0), 8)
	actors.draw_texture_rect_region(FIRE, Rect2(85, 170, 32, 48), Rect2(fire * 32, 0, 32, 48))
	for index in range(12):
		var life := fposmod(elapsed * 0.16 + index * 0.381, 1.0)
		var mote := Vector2(170 + (index * 53) % 175 + sin(elapsed + index) * 5.0, 240 - life * 150.0)
		actors.draw_rect(Rect2(mote.round(), Vector2.ONE), Color(0.85, 0.55, 1.0, sin(life * PI) * 0.8))
	for id: String in PLACES:
		draw_hero(id)
	for band in 2:
		var slide := fposmod(elapsed * (7.0 + band * 6.0) + band * 90.0 + drift * 6.0, 256.0)
		for tile in range(-1, 3):
			actors.draw_texture(FOG, Vector2(roundf(tile * 256.0 - slide), 206 + band * 28),
				Color(1, 1, 1, 0.55 + band * 0.25))


func sheet(id: String) -> Texture2D:
	return preview.get(id, Profile.hero_sheet(id))


func draw_hero(id: String) -> void:
	var feet: Vector2 = PLACES[id][0]
	var left: bool = PLACES[id][1]
	var chosen := highlight == id
	if traveller == id:
		draw_traveller(id, feet)
		return
	var cell := Vector2(posmod(floori(elapsed * 4.0), 4), 0)
	var posing := chosen and pose_clock > POSE_CYCLE - POSE_TIME
	if posing:
		cell = Vector2(0, 4)
	actors.draw_rect(Rect2(feet + Vector2(-11, -2), Vector2(23, 3)), Color(0.1, 0.09, 0.17, 0.62))
	actors.draw_rect(Rect2(feet + Vector2(-8, -3), Vector2(17, 5)), Color(0.1, 0.09, 0.17, 0.4))
	var tint := Color.WHITE if highlight.is_empty() or chosen else Color(0.35, 0.32, 0.45)
	actors.draw_set_transform(feet + Vector2(1.0 if left else 0.0, 0), 0.0, Vector2(-1 if left else 1, 1))
	actors.draw_texture_rect_region(sheet(id), Rect2(-Vector2(24, 38), FRAME),
		Rect2(cell * FRAME, FRAME), tint)
	if posing and id == "warrior":
		draw_strike(feet)
	actors.draw_set_transform(Vector2.ZERO)
	if chosen:
		var top := feet + Vector2(0, -46 + roundf(sin(elapsed * 4.0)))
		for row in 4:
			actors.draw_rect(Rect2(top + Vector2(row - 3, row), Vector2(7 - row * 2, 1)), Color("#ffe08a"))


func draw_strike(feet: Vector2) -> void:
	var progress := clampf((pose_clock - POSE_CYCLE + POSE_TIME) / POSE_TIME, 0.0, 0.99)
	var origin := feet + Vector2(0, -13)
	actors.draw_set_transform(origin)
	actors.draw_texture_rect_region(SLASH, Rect2(-28, -28, 56, 56),
		Rect2(floori(progress * 4.0) * 56, 0, 56, 56))
	var blade := lerpf(-1.3, 1.1, minf(progress * 1.5, 1.0))
	actors.draw_set_transform(origin + Vector2(0, 2) + Vector2.from_angle(blade) * 5.0, blade)
	actors.draw_texture(SWORD, Vector2(-2, -3))


## De costas, sobe a escadaria e some na luz do portal.
func draw_traveller(id: String, feet: Vector2) -> void:
	var place := feet.lerp(GATE, journey).round()
	var fade := 1.0 - smoothstep(0.82, 1.0, journey)
	actors.draw_rect(Rect2(place + Vector2(-11, -2), Vector2(23, 3)), Color(0.1, 0.09, 0.17, 0.62 * fade))
	actors.draw_texture_rect_region(sheet(id), Rect2(place - Vector2(24, 38), FRAME),
		Rect2(Vector2(posmod(floori(journey * 14.0), 6), 3) * FRAME, FRAME), Color(1, 1, 1, fade))
