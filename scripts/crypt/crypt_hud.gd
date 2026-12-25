extends "res://scripts/hud.gd"
## Interface da Cripta: vida real, progresso das salas, itens, chefe e avisos.

const POTION := preload("res://assets/sprites/icon_potion.png")
const BARRIER := preload("res://assets/sprites/heart_barrier.png")
const COIN := preload("res://assets/sprites/wilds/coin.png")
const BOMB_ICON := preload("res://assets/sprites/icon_bomb.png")
const SPECIAL_ICONS := {
	"warrior": preload("res://assets/sprites/icon_charge.png"),
	"mage": preload("res://assets/sprites/icon_nova.png"),
	"assassin": preload("res://assets/sprites/icon_shadow.png"),
	"deadeye": preload("res://assets/sprites/icon_mark.png"),
	"templar": preload("res://assets/sprites/icon_flame.png"),
	"berserker": preload("res://assets/sprites/icon_rage.png"),
}
const Classes := preload("res://scripts/classes.gd")
const GOLD := Color("#ffd880")
const VOID := Color("#0a0913")

var crypt: Node2D
var results := false


func _draw() -> void:
	if crypt.room == null:
		draw_rect(Rect2(0, 0, 512, 288), VOID)
		text("ESPERANDO O ANFITRIÃO...", Vector2(256, 138), CREAM)
		return
	if results:
		draw_results()
		return
	if crypt.mode != "scene":
		draw_status()
	if crypt.letterbox > 0.0:
		var bar := roundf(26.0 * crypt.letterbox)
		draw_rect(Rect2(0, 0, 512, bar), VOID)
		draw_rect(Rect2(0, 288 - bar, 512, bar), VOID)
	if crypt.mode == "scene":
		draw_boss_card()
	elif crypt.mode == "fallen":
		draw_rect(Rect2(0, 0, 512, 288), Color(0.09, 0.02, 0.07, minf(crypt.mode_clock * 0.6, 0.72)))
		if crypt.mode_clock > 0.7:
			big_text("O GRUPO CAIU" if crypt.party else "VOCÊ CAIU", 104, Color("#ff6a78"))
			text("A CRIPTA GUARDA MAIS UM NOME. AINDA NÃO O SEU.", Vector2(256, 132), CREAM)
			if crypt.guest:
				text("O ANFITRIÃO DECIDE SE O GRUPO TENTA DE NOVO", Vector2(256, 146), GOLD)
	elif crypt.room.clock < 2.2 and crypt.mode in ["enter", "play"]:
		draw_room_card()
	if crypt.notice_time > 0.0:
		panel_text(crypt.notice, Vector2(256, 232 if crypt.mode == "scene" else 60))


func draw_status() -> void:
	draw_vitals()
	draw_heading()
	draw_purse(Vector2(504, 33))
	if crypt.near_chest() and crypt.room.chest.state == "ready":
		panel_text(key("E", "Y") + "  ABRIR O BAÚ", Vector2(256, 226))
	elif crypt.dungeon.current == 0 and crypt.dungeon.seconds < 9.0 and crypt.mode == "play":
		panel_text(key("J ATACA · ESPAÇO ESQUIVA · C ESPECIAL", "X ATACA · A ESQUIVA · RB ESPECIAL"), Vector2(256, 226))
	if crypt.boss and crypt.boss.alive and crypt.mode in ["play", "fallen"]:
		draw_boss_bar()
	if crypt.party and crypt.mode in ["enter", "play"]:
		draw_party()


## Aliados: vida de cada um na lateral e, fora da tela, uma seta na borda.
func draw_party() -> void:
	var top := 60.0
	var view: Vector2 = crypt.camera.smooth + crypt.camera.offset - Vector2(256, 144)
	for ally: Node2D in crypt.field.heroes:
		if ally == game:
			continue
		var tint: Color = ally.class_info.tint.lightened(0.3)
		var gone: bool = ally.fallen
		draw_rect(Rect2(8, top + 3, 3, 8), Color("#ff6a78") if gone else tint)
		draw_string(FONT, Vector2(15, top + 11), ally.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#0d0b16"))
		draw_string(FONT, Vector2(14, top + 10), ally.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ff8a94") if gone else CREAM)
		draw_rect(Rect2(14, top + 13, 50, 4), VOID)
		draw_rect(Rect2(15, top + 14, ceilf(48.0 * ally.health / ally.max_health), 2), Color("#e2525a"))
		top += 21.0
		var spot: Vector2 = ally.position + Vector2(0, -16) - view
		if not Rect2(0, 0, 512, 288).has_point(spot):
			var edge := spot.clamp(Vector2(10, 46), Vector2(502, 240))
			var way := (spot - edge).normalized()
			draw_colored_polygon(PackedVector2Array([edge + way * 6.0, edge + way.orthogonal() * 5.0 - way * 3.0,
				edge - way.orthogonal() * 5.0 - way * 3.0]), Color("#ff6a78") if gone else tint)
	if crypt.mode != "play":
		return
	if game.fallen:
		panel_text("VOCÊ CAIU · UM ALIADO AO SEU LADO PODE LEVANTAR VOCÊ", Vector2(256, 226))
	elif crypt.gathering > 0.0:
		panel_text("REÚNAM-SE NO PORTÃO · SEGUINDO EM %d" % ceili(crypt.gathering), Vector2(256, 210))
	elif crypt.field.heroes.any(func(ally: Node2D) -> bool: return ally.fallen):
		panel_text("FIQUE AO LADO DO ALIADO CAÍDO PARA LEVANTÁ-LO", Vector2(256, 210))


func draw_heading() -> void:
	draw_texture(TITLE, Vector2(256 - TITLE.get_width() / 2, 2))
	text("%s · %s" % [crypt.room.code, crypt.room.title.to_upper()], Vector2(256, 10), CREAM)
	draw_progress()


## Moedas, alinhadas à direita do ponto.
func draw_purse(corner: Vector2) -> void:
	var amount := str(game.bag.coins)
	var left := corner.x - text_width(amount)
	text(amount, Vector2(left + floorf(text_width(amount) / 2.0), corner.y), GOLD)
	draw_texture_rect_region(COIN, Rect2(left - 14, corner.y + 1, 11, 12), Rect2(0, 0, 11, 12))


## Vida, energia, nível, itens e especial: iguais em qualquer lugar.
func draw_vitals() -> void:
	# Com muitos corações, eles se aproximam para não chegar ao título.
	var gap := minf(15.0, floorf(170.0 / (game.max_health + game.barrier)))
	for index: int in game.max_health:
		var tint := Color.WHITE if index < game.health else Color(0.22, 0.17, 0.3)
		draw_texture(HEART, Vector2(7 + index * gap, 5), tint)
	for index: int in game.barrier:
		draw_texture(BARRIER, Vector2(7 + (game.max_health + index) * gap, 5))
	draw_energy()
	draw_level()
	draw_item(Vector2(408, 252), POTION, key("Z", "B"), game.potions)
	draw_item(Vector2(434, 252), BOMB_ICON, key("X", "LB"), game.bombs)
	draw_slot(Vector2(460, 252), SPECIAL_ICONS[game.class_id], key("C", "RB"), game.energy >= game.powers.cost())
	if not game.subclass.is_empty():
		var spot := Vector2(476, 252)
		draw_rect(Rect2(spot, Vector2(6, 6)), VOID)
		draw_rect(Rect2(spot + Vector2.ONE, Vector2(4, 4)), Classes.MAIN[game.subclass].tint)
	text(key("ESC", "START") + "  MENU", Vector2(49, 271), CREAM)


## Nível, experiência e o efeito em curso, sob a energia.
func draw_level() -> void:
	var label := "NV %d" % game.level
	draw_string(FONT, Vector2(8, 40), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, GOLD)
	var start := 12.0 + text_width(label)
	var full: bool = game.level >= Classes.MAX_LEVEL
	draw_rect(Rect2(start, 33, 34, 4), Color("#0d0b16"))
	draw_rect(Rect2(start + 1, 34, 32.0 if full else floorf(32.0 * game.xp / Classes.needed(game.level)), 2), GOLD)
	var meter: Array = game.powers.meter()
	if not meter.is_empty():
		draw_string(FONT, Vector2(8, 52), "%s %d" % meter, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, VIOLET)


func draw_item(point: Vector2, icon: Texture2D, letter: String, amount: int) -> void:
	draw_slot(point, icon, letter, amount > 0)
	text(str(amount), point + Vector2(18, 11), GOLD if amount > 0 else EDGE)


## Salas ligadas em linha: atual em destaque, concluídas acesas.
func draw_progress() -> void:
	draw_rect(Rect2(422, 3, 86, 27), EDGE)
	draw_rect(Rect2(423, 4, 84, 25), PANEL)
	draw_rect(Rect2(430, 16, 68, 1), EDGE)
	for index in 5:
		var area := Rect2(427 + index * 16, 12, 11, 9)
		var current: bool = index == crypt.dungeon.current
		if current:
			area = area.grow(1)
		draw_rect(area, CREAM if current else EDGE)
		var fill := Color("#6a55b8") if current else Color("#4a3f78") if crypt.dungeon.rooms[index] == crypt.CLEARED else Color("#1d1930")
		draw_rect(area.grow(-1), fill)
	draw_rect(Rect2(496, 15, 2, 3), Color("#ff6a78"))
	var arrow: int = 432 + crypt.dungeon.current * 16
	draw_rect(Rect2(arrow, 23, 1, 1), CREAM)
	draw_rect(Rect2(arrow - 1, 24, 3, 1), CREAM)


func draw_boss_bar() -> void:
	text("THE HOLLOW GUARDIAN", Vector2(256, 252), CREAM)
	var bar := Rect2(136, 266, 240, 8)
	draw_rect(bar, EDGE)
	draw_rect(bar.grow(-1), Color("#1a1020"))
	var width := ceilf(238.0 * maxf(crypt.boss.health, 0) / crypt.boss.max_health)
	draw_rect(Rect2(137, 267, width, 6), Color("#c03a68") if crypt.boss.furious else Color("#9a4ae0"))
	draw_rect(Rect2(137, 267, width, 2), Color("#ff8aa0") if crypt.boss.furious else Color("#d89aff"))
	draw_rect(Rect2(256, 267, 1, 6), VOID)


func draw_room_card() -> void:
	var time: float = crypt.room.clock if crypt.mode == "play" else 0.4
	var fade := minf(time * 4.0, 1.0) * minf((2.2 - time) * 3.0, 1.0)
	if fade <= 0.0:
		return
	draw_rect(Rect2(0, 106, 512, 44), Color(0.04, 0.035, 0.075, 0.78 * fade))
	draw_rect(Rect2(0, 106, 512, 1), Color(0.75, 0.55, 0.96, fade))
	draw_rect(Rect2(0, 149, 512, 1), Color(0.75, 0.55, 0.96, fade))
	text("FASE %s" % crypt.room.code, Vector2(256, 110), Color(VIOLET, fade))
	big_text(crypt.room.title.to_upper(), 121, Color(CREAM, fade))


func draw_boss_card() -> void:
	if crypt.mode_clock > 3.1:
		var fade := clampf(minf((crypt.mode_clock - 3.1) * 4.0, (crypt.INTRO_LENGTH - crypt.mode_clock) * 3.0), 0.0, 1.0)
		big_text("THE HOLLOW GUARDIAN", 214, Color(1.0, 0.85, 0.5, fade))
		text("O ÚLTIMO VIGIA DA CRIPTA", Vector2(256, 238), Color(CREAM, fade))
	text(key("ESPAÇO", "A") + "  PULAR", Vector2(476, 272), EDGE)


func draw_results() -> void:
	var title := "%s · NÍVEL %d" % [Classes.title(game.class_id, game.subclass).to_upper(), game.level]
	draw_rect(Rect2(0, 0, 512, 288), VOID)
	big_text("FASE 1 CONCLUÍDA", 58, GOLD)
	text("A CRIPTA ESQUECIDA DESCANSA", Vector2(256, 86), VIOLET)
	var seconds := floori(crypt.dungeon.seconds)
	var lines := [["TEMPO NA CRIPTA", "%d:%02d" % [seconds / 60, seconds % 60]],
		["INIMIGOS DERROTADOS", str(crypt.dungeon.kills)], ["QUEDAS", str(crypt.dungeon.deaths)]]
	for index in lines.size():
		var y := 118.0 + index * 20.0
		draw_rect(Rect2(146, y + 14, 220, 1), Color("#2c2840"))
		draw_string(FONT, Vector2(150, y + 10), lines[index][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, CREAM)
		draw_string(FONT, Vector2(150, y + 10), lines[index][1], HORIZONTAL_ALIGNMENT_RIGHT, 212, 10, GOLD)
	text(title, Vector2(256, 186), CREAM)
	text("PRESSIONE QUALQUER BOTÃO PARA VOLTAR AO SANTUÁRIO", Vector2(256, 214), EDGE)


func big_text(value: String, top: float, tint: Color) -> void:
	var width := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var origin := Vector2(roundf(256.0 - width / 2.0), top + 20)
	draw_string(FONT, origin + Vector2(0, 2), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.05, 0.04, 0.09, tint.a))
	draw_string(FONT, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, tint)
