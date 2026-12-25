extends "res://scripts/crypt/crypt_hud.gd"
## Interface da fronteira: mapa, ferramentas, materiais e moedas.

const MAP := preload("res://assets/sprites/wilds/minimap.png")
const PICK := preload("res://assets/sprites/icon_pick.png")
const SICKLE := preload("res://assets/sprites/icon_sickle.png")
const COPPER := preload("res://assets/sprites/icon_copper.png")
const LAVENDER := preload("res://assets/sprites/icon_lavender.png")

var wilds: Node2D


func _draw() -> void:
	draw_vitals()
	draw_texture(TITLE, Vector2(256 - TITLE.get_width() / 2, 2))
	text("THE WITHERED FRONTIER", Vector2(256, 10), VIOLET)
	draw_map()
	draw_purse(Vector2(504, 56))
	draw_materials()
	if wilds.region_time > 0.0:
		var fade := minf(minf(wilds.region_time * 2.0, (2.6 - wilds.region_time) * 4.0), 1.0)
		big_text(wilds.region.to_upper(), 78, Color(CREAM, fade))
	if wilds.mode == "fallen":
		draw_rect(Rect2(0, 0, 512, 288), Color(0.09, 0.02, 0.07, minf(wilds.mode_clock * 0.6, 0.72)))
		if wilds.mode_clock > 0.7:
			big_text("VOCÊ CAIU", 104, Color("#ff6a78"))
			text("MOEDAS PERDIDAS: %d" % wilds.lost, Vector2(256, 132), GOLD)
		if wilds.notice_time > 0.0:
			panel_text(wilds.notice, Vector2(256, 60))
		return
	if wilds.notice_time > 0.0:
		panel_text(wilds.notice, Vector2(256, 60))
	var hint: String = wilds.hint()
	if not hint.is_empty():
		panel_text(key("E", "Y") + "  " + hint, Vector2(256, 226))


func draw_map() -> void:
	var corner := Vector2(440, 4)
	draw_rect(Rect2(corner - Vector2(2, 2), Vector2(68, 52)), EDGE)
	draw_rect(Rect2(corner - Vector2.ONE, Vector2(66, 50)), VOID)
	draw_texture(MAP, corner)
	var scale: Vector2 = Vector2(64, 48) / wilds.map.size
	mark(corner + wilds.map.portal.position * scale, Color("#d89aff"))
	mark(corner + wilds.map.merchant.position * scale, Color("#ffb04a"))
	mark(corner + game.position * scale, CREAM)


func mark(at: Vector2, tint: Color) -> void:
	var spot := at.round()
	draw_rect(Rect2(spot - Vector2(2, 1), Vector2(5, 3)), VOID)
	draw_rect(Rect2(spot - Vector2(1, 2), Vector2(3, 5)), VOID)
	draw_rect(Rect2(spot - Vector2(1, 0), Vector2(3, 1)), tint)
	draw_rect(Rect2(spot - Vector2(0, 1), Vector2(1, 3)), tint)


func draw_materials() -> void:
	var node: Node2D = wilds.tool_target()
	var y := 74.0
	for entry: Array in [["copper", COPPER, PICK], ["lavender", LAVENDER, SICKLE]]:
		var amount := "x%d" % game.bag.materials[entry[0]]
		draw_texture(entry[1], Vector2(480 - entry[1].get_width(), y))
		text(amount, Vector2(494, y + 1), CREAM)
		if node and node.kind == entry[0]:
			draw_slot(Vector2(382, 252), entry[2], key("E", "Y"), true)
		y += 17.0
