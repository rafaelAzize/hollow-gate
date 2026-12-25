extends Node2D
## Interface: vida, energia, título, minimapa e atalhos.

const FONT := preload("res://assets/fonts/hollow_pixel.fnt")
const TITLE := preload("res://assets/sprites/title.png")
const HEART := preload("res://assets/sprites/heart.png")
const GEM := preload("res://assets/sprites/gem.png")
const BAR := preload("res://assets/sprites/bar_frame.png")
const MINIMAP := preload("res://assets/sprites/minimap.png")
const SLOT := preload("res://assets/sprites/slot.png")
const SWORD := preload("res://assets/sprites/icon_sword.png")
const STAFF := preload("res://assets/sprites/icon_staff.png")
const DAGGERS := preload("res://assets/sprites/icon_daggers.png")
const WEAPONS := {"warrior": SWORD, "mage": STAFF, "assassin": DAGGERS,
	"deadeye": preload("res://assets/sprites/icon_bow.png"),
	"templar": preload("res://assets/sprites/icon_mace.png"),
	"berserker": preload("res://assets/sprites/icon_axes.png")}
const DASH := preload("res://assets/sprites/icon_dash.png")
const CREAM := Color("#eee2cf")
const VIOLET := Color("#c08cf5")
const EDGE := Color("#7d7396")
const PANEL := Color(0.055, 0.047, 0.086, 0.92)
const BAR_WIDTH := 46.0

@onready var game: Node2D = get_parent()


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	for index in range(game.class_info.hearts):
		draw_texture(HEART, Vector2(7 + index * 15, 5))
	draw_energy()
	draw_texture(TITLE, Vector2(256 - TITLE.get_width() / 2, 2))
	text("THE HOLLOW GATE" if game.sanctuary else "CÂMARA DE TREINO", Vector2(256, 10), VIOLET)
	draw_minimap()
	draw_slot(Vector2(434, 252), WEAPONS[Profile.active_class], key("J", "X"), game.swing_time <= 0.0)
	draw_slot(Vector2(460, 252), DASH, key("ESPAÇO", "A"), game.energy >= game.dash_cost)
	if game.near_portal():
		var target := "ENTRAR NA CRIPTA ESQUECIDA" if game.leads_to_crypt() else "ENTRAR NA CÂMARA DE TREINO" \
			if game.sanctuary else "VOLTAR AO SANTUÁRIO"
		if Online.departure <= 0.0:
			panel_text("%s  %s" % [key("E", "Y"), target], Vector2(256, 150))
	elif game.near_table():
		panel_text(key("E", "Y") + "  TREINAR", Vector2(98, 172))
	elif game.sanctuary and game.position_on_floor.x > 420.0:
		panel_text("FRONTEIRA" if game.leads_to_wilds() else "CÂMARA DE TREINO", Vector2(440, 146))
	if Online.departure > 0.0:
		panel_text("%s CHAMOU O GRUPO PARA A CRIPTA · %d" % [Online.caller.to_upper(), ceili(Online.departure)], Vector2(256, 60))
	if not game.has_moved:
		panel_text(key("WASD OU SETAS", "ANALÓGICO") + " PARA MOVER", Vector2(256, 252))
	text(key("ESC", "START") + "  MENU", Vector2(49, 271), CREAM)


func key(keyboard: String, pad: String) -> String:
	return pad if Profile.using_pad else keyboard


func draw_energy() -> void:
	draw_texture(GEM, Vector2(7, 17))
	draw_texture(BAR, Vector2(17, 19))
	var width := floorf(BAR_WIDTH * game.energy / game.max_energy)
	var area := Rect2(19, 21, width, 3)
	var ready_to_dash: bool = game.energy >= game.dash_cost
	draw_rect(area, Color("#1fd6e6") if ready_to_dash else Color("#23788c"))
	draw_rect(Rect2(area.position, Vector2(width, 1)),
		Color("#5cf4fa") if ready_to_dash else Color("#3a9bab"))
	for mark in [12, 23, 35]:
		if mark < width:
			draw_rect(Rect2(19 + mark, 21, 1, 3), Color("#0f4a5c"))


func draw_minimap() -> void:
	draw_texture(MINIMAP, Vector2(452, 3))
	var feet: Vector2 = game.position_on_floor
	var dot := Vector2(remap(clampf(feet.x, 30, 470), 30, 470, 471, 488),
		remap(clampf(feet.y, 112, 250), 112, 250, 21, 34)).round()
	if feet.x > 470.0:
		dot.x = remap(feet.x, 470, 508, 489, 502)
		dot.y = 28
	elif feet.y > 252.0:
		dot = Vector2(480, 39)
	draw_rect(Rect2(dot + Vector2(-1, 0), Vector2(3, 1)), CREAM)
	draw_rect(Rect2(dot + Vector2(0, -1), Vector2(1, 3)), CREAM)


func draw_slot(point: Vector2, icon: Texture2D, key: String, available: bool) -> void:
	draw_texture(SLOT, point)
	var tint := Color.WHITE if available else Color(0.45, 0.45, 0.55)
	draw_texture(icon, (point + (SLOT.get_size() - icon.get_size()) / 2.0).round(), tint)
	var width := maxf(9.0, text_width(key) + 5.0)
	var tag := Rect2(point.x + 11 - floorf(width / 2.0), point.y + 22, width, 11)
	draw_rect(tag, EDGE)
	draw_rect(tag.grow(-1), Color("#2c2840"))
	text(key, Vector2(tag.position.x + floorf(width / 2.0), tag.position.y - 1), CREAM)


func panel_text(value: String, center: Vector2) -> void:
	var width := text_width(value) + 12.0
	var area := Rect2(center.x - floorf(width / 2.0), center.y, width, 15)
	draw_rect(area, EDGE)
	draw_rect(area.grow(-1), PANEL)
	text(value, center + Vector2(0, 1), CREAM)


func text_width(value: String) -> float:
	return FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x - 1.0


## Centraliza em point.x; point.y é o topo da linha.
func text(value: String, point: Vector2, tint: Color) -> void:
	var origin := Vector2(point.x - floorf(text_width(value) / 2.0), point.y + 10)
	draw_string(FONT, origin + Vector2(0, 1), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#0d0b16"))
	draw_string(FONT, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tint)
