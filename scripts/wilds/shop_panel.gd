extends CanvasLayer
## Balcão do mercador: compra itens e melhorias e vende o que foi colhido.

signal traded
signal closed

const Menu := preload("res://scripts/main_menu.gd")
const Bag := preload("res://scripts/bag.gd")
const Pickup := preload("res://scripts/crypt/pickup.gd")
const ICONS := {
	"potion": preload("res://assets/sprites/icon_potion.png"),
	"bomb": preload("res://assets/sprites/icon_bomb.png"),
	"blade": preload("res://assets/sprites/wilds/item_blade.png"),
	"armor": preload("res://assets/sprites/wilds/item_armor.png"),
	"charm": preload("res://assets/sprites/wilds/item_charm.png"),
	"boots": preload("res://assets/sprites/wilds/item_boots.png"),
	"copper": preload("res://assets/sprites/icon_copper.png"),
	"lavender": preload("res://assets/sprites/icon_lavender.png"),
}
const KEEPER := preload("res://assets/sprites/wilds/merchant.png")
const GREEN := Color("#7fe3a0")
const RED := Color("#ff7a7a")

var bag: Bag
var sounds: Node
var shown := "potion"
var message := ""
var message_tint := GREEN
var overlay := ColorRect.new()
var list := VBoxContainer.new()
var page := Control.new()
var sell: Button


func build(owner_bag: Bag, audio: Node) -> void:
	bag = owner_bag
	sounds = audio
	layer = 20
	overlay.color = Color("#0c0919d0")
	overlay.size = Vector2(512, 288)
	overlay.theme = Menu.menu_theme()
	add_child(overlay)
	page.size = overlay.size
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.draw.connect(draw_page)
	overlay.add_child(page)
	list.position = Vector2(20, 44)
	list.custom_minimum_size.x = 226
	list.add_theme_constant_override("separation", 3)
	overlay.add_child(list)
	for id: String in Bag.ITEMS:
		var row := Button.new()
		row.custom_minimum_size.y = 25
		row.draw.connect(draw_row.bind(row, id))
		row.focus_entered.connect(inspect.bind(id))
		row.mouse_entered.connect(row.grab_focus)
		row.pressed.connect(purchase.bind(id))
		list.add_child(row)
	sell = Button.new()
	sell.custom_minimum_size.y = 23
	sell.pressed.connect(sell_all)
	sell.focus_entered.connect(inspect.bind("sell"))
	list.add_child(sell)
	var leave := Button.new()
	leave.text = "Sair da loja"
	leave.custom_minimum_size.y = 23
	leave.pressed.connect(close)
	leave.focus_entered.connect(inspect.bind("leave"))
	list.add_child(leave)
	overlay.hide()


func open() -> void:
	say("", GREEN)
	overlay.show()
	list.get_child(0).grab_focus()
	refresh()


func close() -> void:
	overlay.hide()
	closed.emit()


func is_open() -> bool:
	return overlay.visible


func inspect(id: String) -> void:
	if id != shown:
		say("", GREEN)
	shown = id
	refresh()


func say(value: String, tint: Color) -> void:
	message = value
	message_tint = tint


func purchase(id: String) -> void:
	var cost := bag.price(id)
	if bag.buy(id):
		say("Comprado!", GREEN)
		sounds.play("coin")
		traded.emit()
	elif cost < 0:
		say("Você já tem o máximo.", RED)
	else:
		say("Faltam %d moedas." % (cost - bag.coins), RED)
	refresh()


func sell_all() -> void:
	var total := bag.sell_materials()
	if total > 0:
		say("Vendido por %d moedas." % total, GREEN)
		sounds.play("coin")
		traded.emit()
	else:
		say("Você não tem materiais.", RED)
	refresh()


func refresh() -> void:
	sell.text = "Vender materiais (+%d)" % bag.worth()
	page.queue_redraw()
	for row in list.get_children():
		row.queue_redraw()


func _input(event: InputEvent) -> void:
	if is_open() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func draw_row(row: Button, id: String) -> void:
	var item: Dictionary = Bag.ITEMS[id]
	var icon: Texture2D = ICONS[id]
	var cost := bag.price(id)
	row.draw_texture(icon, (Vector2(14, 12.5) - icon.get_size() / 2.0).round())
	row.draw_string(Menu.FONT, Vector2(28, 16), item.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Menu.CREAM)
	if item.max == 0:
		row.draw_string(Menu.FONT, Vector2(134, 16), "x%d" % bag.amount(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Menu.MUTED)
	for index: int in item.max:
		var pip := Rect2(134 + index * 7, 10, 5, 5)
		row.draw_rect(pip, Color("#0d0b16"))
		row.draw_rect(pip.grow(-1), Menu.GOLD if index < bag.tier(id) else Color("#4a4068"))
	if cost < 0:
		row.draw_string(Menu.FONT, Vector2(180, 16), "Máx.", HORIZONTAL_ALIGNMENT_RIGHT, 38, 10, GREEN)
		return
	var tint: Color = Menu.GOLD if bag.coins >= cost else RED
	row.draw_string(Menu.FONT, Vector2(172, 16), str(cost), HORIZONTAL_ALIGNMENT_RIGHT, 30, 10, tint)
	row.draw_texture_rect_region(Pickup.COIN, Rect2(206, 6, 11, 12), Rect2(0, 0, 11, 12))


func draw_page() -> void:
	write("MERCADOR DA FRONTEIRA", 20, 32, Menu.GOLD)
	var coins := str(bag.coins)
	page.draw_string(Menu.FONT, Vector2(380, 32), coins, HORIZONTAL_ALIGNMENT_RIGHT, 98, 10, Menu.GOLD)
	page.draw_texture_rect_region(Pickup.COIN, Rect2(482, 22, 11, 12), Rect2(0, 0, 11, 12))
	page.draw_rect(Rect2(262, 44, 232, 214), Color("#5a4a80"))
	page.draw_rect(Rect2(263, 45, 230, 212), Color("#171226"))
	page.draw_texture_rect_region(KEEPER, Rect2(330, 54, 96, 88), Rect2(0, 0, 48, 44))
	var title := "Até a próxima"
	var body := "Volte com moedas. Ou com histórias."
	if Bag.ITEMS.has(shown):
		title = Bag.ITEMS[shown].name
		body = Bag.ITEMS[shown].text
	elif shown == "sell":
		title = "Vender materiais"
		body = "Cobre vale %d moedas e lavanda vale %d." % [Bag.MATERIALS.copper, Bag.MATERIALS.lavender]
	write(title, 274, 160, Menu.GOLD)
	var y := 175.0
	for line in Menu.Story.break_lines(body, 206.0):
		write(line, 274, y, Menu.CREAM)
		y += 13.0
	var x := 274.0
	for id: String in Bag.MATERIALS:
		page.draw_texture(ICONS[id], Vector2(x, 212))
		write("x%d" % bag.materials[id], x + 20, 223, Menu.CREAM)
		x += 60.0
	write(message, 274, 247, message_tint)


func write(value: String, x: float, y: float, tint: Color) -> void:
	page.draw_string(Menu.FONT, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tint)
