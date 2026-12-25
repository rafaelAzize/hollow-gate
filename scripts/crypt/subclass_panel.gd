extends CanvasLayer
## Escolha da subclasse no nível 10. O primeiro toque seleciona e o segundo confirma.

signal chosen(id: String)
signal closed

## Tempo sem apertar nada para a tela aceitar toques: quem vinha esquivando não escolhe sem querer.
const CALM := 0.5

const Menu := preload("res://scripts/main_menu.gd")
const Classes := preload("res://scripts/classes.gd")

var main_id := "warrior"
var picked := ""
var shown := ""
var calm := 0.0
var overlay := ColorRect.new()
var list := VBoxContainer.new()
var page := Control.new()


func build(id: String) -> void:
	main_id = id
	layer = 20
	overlay.color = Color("#0c0919e6")
	overlay.size = Vector2(512, 288)
	overlay.theme = Menu.menu_theme()
	add_child(overlay)
	page.size = overlay.size
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.draw.connect(draw_page)
	overlay.add_child(page)
	list.position = Vector2(20, 58)
	list.custom_minimum_size.x = 190
	list.add_theme_constant_override("separation", 4)
	overlay.add_child(list)
	for sub: String in Classes.HYBRIDS[main_id]:
		var card := Button.new()
		card.custom_minimum_size.y = 32
		card.set_meta("sub", sub)
		card.draw.connect(draw_card.bind(card, sub))
		card.focus_entered.connect(show_pair.bind(sub))
		card.mouse_entered.connect(card.grab_focus)
		card.pressed.connect(press.bind(sub))
		list.add_child(card)
	var later := Button.new()
	later.text = "Decidir depois"
	later.custom_minimum_size.y = 23
	later.pressed.connect(close)
	later.focus_entered.connect(show_pair.bind(""))
	list.add_child(later)
	overlay.hide()


func _process(delta: float) -> void:
	calm = maxf(0.0, calm - delta)


## Um toque cedo demais é ignorado e recomeça a espera.
func too_soon() -> bool:
	if calm <= 0.0:
		return false
	calm = CALM
	return true


func open() -> void:
	picked = ""
	calm = CALM
	overlay.show()
	list.get_child(0).grab_focus()


func close() -> void:
	overlay.hide()
	closed.emit()


func is_open() -> bool:
	return overlay.visible


func show_pair(sub: String) -> void:
	shown = sub
	if picked != sub:
		picked = ""
	refresh()


func press(sub: String) -> void:
	if too_soon():
		return
	if picked != sub:
		picked = sub
		refresh()
		return
	overlay.hide()
	chosen.emit(sub)


func refresh() -> void:
	page.queue_redraw()
	for card in list.get_children():
		card.queue_redraw()


func _input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if picked.is_empty():
			close()
		else:
			picked = ""
			refresh()


func draw_card(card: Button, sub: String) -> void:
	Menu.paint_portrait(card, sub, Vector2(4, 4))
	var waiting := picked == sub
	card.draw_string(Menu.FONT, Vector2(38, 14), Classes.title(main_id, sub).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Menu.GOLD)
	card.draw_string(Menu.FONT, Vector2(38, 26), "Confirmar?" if waiting else "+ " + String(Classes.MAIN[sub].name),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#7fe3a0") if waiting else Menu.MUTED)


func draw_page() -> void:
	centered("NÍVEL 10 · ESCOLHA SUA SUBCLASSE", 30, Menu.GOLD)
	centered("A escolha vale para sempre nesta partida.", 44, Menu.MUTED)
	page.draw_rect(Rect2(226, 58, 266, 200), Color("#5a4a80"))
	page.draw_rect(Rect2(227, 59, 264, 198), Color("#171226"))
	var hero := Profile.hero_sheet(main_id)
	page.draw_texture_rect_region(hero, Rect2(236, 70, 96, 80), Rect2(0, 0, 48, 40))
	if shown.is_empty():
		write("Você pode escolher depois", 344, 100, Menu.CREAM)
		write("pelo menu de pausa.", 344, 113, Menu.CREAM)
		return
	page.draw_texture_rect_region(Profile.hero_sheet(shown), Rect2(386, 70, 96, 80), Rect2(0, 0, 48, 40), Color(0.75, 0.7, 0.95))
	write("+", 356, 116, Menu.GOLD)
	var pair: Array = Classes.HYBRIDS[main_id][shown]
	var title := String(pair[0]).to_upper()
	var width := Menu.FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	page.draw_string(Menu.FONT, Vector2(roundf(359.0 - width / 2.0), 176), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Menu.GOLD)
	var y := 196.0
	for line in Menu.Story.break_lines(pair[1], 240.0):
		write(line, 238, y, Menu.CREAM)
		y += 13.0
	write("A sobre Confirmar" if Profile.using_pad else "Enter duas vezes confirma", 238, 249, Menu.MUTED)


func write(value: String, x: float, y: float, tint: Color) -> void:
	page.draw_string(Menu.FONT, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tint)


func centered(value: String, y: float, tint: Color) -> void:
	write(value, roundf(256.0 - Menu.FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x / 2.0), y, tint)
