extends Control

const GAME := "res://scenes/hollow_gate.tscn"
const MENU_THEME := preload("res://assets/audio/menu_theme.wav")
const VOLUME_STEPS: Array[int] = [0, 20, 40, 60, 80, 100]
const SAMPLE := preload("res://assets/audio/sfx_sword.wav")
const Backdrop := preload("res://scripts/menu_backdrop.gd")
const FONT := preload("res://assets/fonts/hollow_pixel.fnt")
const LOGO := preload("res://assets/sprites/logo.png")
const SHADE := preload("res://assets/sprites/menu_shade.png")
const PANEL := preload("res://assets/sprites/panel.png")
const HEART := preload("res://assets/sprites/heart.png")
const LOCK := preload("res://assets/sprites/icon_lock.png")
const TRASH := preload("res://assets/sprites/icon_trash.png")
const BUTTON_STYLES := {
	"normal": preload("res://assets/sprites/button.png"),
	"hover": preload("res://assets/sprites/button_focus.png"),
	"focus": preload("res://assets/sprites/button_focus.png"),
	"pressed": preload("res://assets/sprites/button_pressed.png"),
	"disabled": preload("res://assets/sprites/button_disabled.png"),
}
const ICONS := {
	"play": preload("res://assets/sprites/icon_play.png"),
	"sword": preload("res://assets/sprites/icon_sword_small.png"),
	"online": preload("res://assets/sprites/icon_online.png"),
	"heroes": preload("res://assets/sprites/icon_heroes.png"),
	"gear": preload("res://assets/sprites/icon_gear.png"),
	"door": preload("res://assets/sprites/icon_door.png"),
}
const Story := preload("res://scripts/story.gd")
const Classes := preload("res://scripts/classes.gd")
const Wipe := preload("res://scripts/portal_wipe.gd")
const SHINE := preload("res://scripts/logo_shine.gdshader")
const FIELD := preload("res://assets/sprites/field.png")
const CREAM := Color("#f4e8d3")
const GOLD := Color("#e8c07c")
const MUTED := Color("#b3a6c9")
const WIDTH := 188.0
const LEFT := 20.0
const TITLE_SIZE := 20

var page := "home"
var body: VBoxContainer
var panel: NinePatchRect
var logo: TextureRect
var scenery: Backdrop
var marker: Control
var hint: Label
var leaving := false
var sample := AudioStreamPlayer.new()

@onready var music: AudioStreamPlayer = $MenuMusic

var clock := 0.0
var notice := ""
var chosen_slot := 0
var shown_class := "warrior"
var address := "127.0.0.1"
var port := Online.DEFAULT_PORT


func _ready() -> void:
	start_music()
	sample.stream = SAMPLE
	add_child(sample)
	theme = menu_theme()
	# A cena começa em x = 130; o resto continua no mesmo escuro dela.
	var night := ColorRect.new()
	night.color = Color("#0a0913")
	night.size = Vector2(512, 288)
	night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(night)
	scenery = Backdrop.new()
	scenery.position.x = Backdrop.HOME_X
	add_child(scenery)
	picture(SHADE, Vector2.ZERO)
	logo = picture(LOGO, Vector2(24, 12))
	logo.material = ShaderMaterial.new()
	logo.material.shader = SHINE
	panel = NinePatchRect.new()
	panel.texture = PANEL
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		panel.set_patch_margin(side, 10)
	panel.position = Vector2(8, 6)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	footer("PRÉ-ALFA", 261, GOLD)
	footer("Enter together. Survive the darkness.", 273, MUTED)
	hint = Label.new()
	hint.position = Vector2(27, 273)
	hint.add_theme_color_override("font_color", MUTED)
	add_child(hint)
	marker = Control.new()
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.z_index = 1
	marker.draw.connect(draw_marker)
	add_child(marker)
	Online.changed.connect(lobby_changed)
	Profile.device_changed.connect(device_changed)
	Online.disconnected.connect(connection_ended)
	Online.match_started.connect(open_game)
	notice = Profile.last_notice
	Profile.last_notice = ""
	show_page("home")
	if not Profile.reduced_motion:
		var rest := logo.position.y
		logo.position.y = -70
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
			.tween_property(logo, "position:y", rest, 0.55)


func start_music() -> void:
	var track: AudioStreamWAV = MENU_THEME
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	track.loop_begin = 0
	track.loop_end = roundi(track.get_length() * track.mix_rate)
	music.stream = track
	music.volume_db = Profile.music_level()
	music.play()


func fade_music(level: float, duration: float) -> void:
	create_tween().tween_property(music, "volume_db", level, duration)


func change_music() -> void:
	Profile.music_volume = next_volume(Profile.music_volume)
	music.volume_db = Profile.music_level()
	store_settings()


## Toca uma espada de amostra no volume escolhido.
func change_effects() -> void:
	Profile.effects_volume = next_volume(Profile.effects_volume)
	if Profile.effects_volume > 0:
		sample.volume_db = linear_to_db(Profile.effects_volume / 100.0)
		sample.play()
	store_settings()


static func next_volume(current: int) -> int:
	for step in VOLUME_STEPS:
		if step > current:
			return step
	return VOLUME_STEPS[0]


static func volume_text(value: int) -> String:
	return "%d%%" % value if value > 0 else "Desligado"


## O marcador desliza até o item em foco.
func _process(delta: float) -> void:
	clock += delta
	logo.material.set_shader_parameter("animate", not Profile.reduced_motion)
	var target := get_viewport().gui_get_focus_owner()
	marker.visible = target is Button and body.is_ancestor_of(target) and not leaving
	if marker.visible:
		var place: Vector2 = target.global_position + Vector2(-6, floorf(target.size.y / 2.0))
		var near := marker.position.distance_to(place) < 1.0 or Profile.reduced_motion
		marker.position = place if near else marker.position.lerp(place, 1.0 - exp(-delta * 24.0))
	marker.queue_redraw()


func draw_marker() -> void:
	var beat := 0 if Profile.reduced_motion else roundi(0.5 + 0.5 * sin(clock * 5.0))
	var shift := (-marker.position + marker.position.round()) + Vector2(beat, 0)
	for row in range(-4, 5):
		var half := 4 - absi(row)
		marker.draw_rect(Rect2(shift + Vector2(-half, row), Vector2(half * 2 + 1, 1)), Color("#0c0914"))
		if half > 0:
			marker.draw_rect(Rect2(shift + Vector2(-half + 1, row), Vector2(half * 2 - 1, 1)),
				Color("#ffe08a") if row < 1 else GOLD)


func _unhandled_input(event: InputEvent) -> void:
	if leaving:
		return
	if event.is_action_pressed("ui_cancel") and page != "home":
		get_viewport().set_input_as_handled()
		match page:
			"class", "delete":
				navigate("offline")
			"lobby":
				leave_lobby()
			_:
				navigate("home")


static func slab(texture: Texture2D, side := 6.0) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.set_texture_margin_all(4)
	style.content_margin_left = side
	style.content_margin_right = side
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


static func menu_theme() -> Theme:
	var result := Theme.new()
	result.default_font = FONT
	result.default_font_size = 10
	result.set_color("font_color", "Label", CREAM)
	result.set_constant("line_spacing", "Label", -1)
	result.set_color("font_color", "Button", CREAM)
	for state in ["hover", "focus", "pressed", "hover_pressed"]:
		result.set_color("font_%s_color" % state, "Button", Color("#ffe9b0"))
	result.set_color("font_disabled_color", "Button", Color("#6f6580"))
	for state: String in BUTTON_STYLES:
		result.set_stylebox(state, "Button", slab(BUTTON_STYLES[state]))
	result.set_stylebox("normal", "LineEdit", slab(FIELD))
	var field_focus := slab(FIELD)
	field_focus.modulate_color = Color(1.9, 1.6, 1.2)
	result.set_stylebox("focus", "LineEdit", field_focus)
	result.set_color("font_color", "LineEdit", CREAM)
	result.set_color("caret_color", "LineEdit", GOLD)
	return result


func picture(texture: Texture2D, point: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.position = point
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


func footer(value: String, height: float, color: Color) -> void:
	var item := Label.new()
	item.text = value
	item.add_theme_color_override("font_color", color)
	item.position = Vector2(502 - FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x, height)
	add_child(item)


func show_page(next: String) -> void:
	var same_page := next == page and is_instance_valid(body)
	var focused := focused_index() if same_page else 0
	page = next
	if is_instance_valid(body):
		remove_child(body)
		body.queue_free()
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	add_child(body)
	logo.visible = page == "home"
	panel.visible = page != "home"
	scenery.highlight = ""
	scenery.preview = {}
	body.position = Vector2(LEFT, 86 if page == "home" else 16)
	body.custom_minimum_size.x = WIDTH
	match page:
		"home":
			body.position.x = 27
			body.custom_minimum_size.x = 160
			home_menu()
		"offline":
			offline_menu()
		"class":
			class_menu()
		"heroes":
			heroes_menu()
		"delete":
			delete_menu()
		"online":
			online_menu()
		"lobby":
			lobby_menu()
		"settings":
			settings_menu()
	if not notice.is_empty():
		label(notice, GOLD)
	body.reset_size()
	panel.size = Vector2(212, minf(body.get_combined_minimum_size().y + 21.0, 276.0))
	focus_button(focused)
	hint.visible = page == "home" or panel.position.y + panel.size.y < 270.0
	show_hint()
	if not same_page and not Profile.reduced_motion:
		var target := body.position.x
		body.position.x -= 10
		body.modulate.a = 0.0
		var tween := body.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(body, "position:x", target, 0.14)
		tween.tween_property(body, "modulate:a", 1.0, 0.14)


func show_hint() -> void:
	var confirm := "A confirma" if Profile.using_pad else "Enter confirma"
	var leave := "B volta" if Profile.using_pad else "Esc volta"
	hint.text = confirm if page == "home" else confirm + " · " + leave


func device_changed() -> void:
	if leaving:
		return
	show_hint()
	if page == "settings":
		show_page("settings")


func page_buttons() -> Array[Node]:
	return body.find_children("*", "Button", true, false)


func focused_index() -> int:
	return maxi(page_buttons().find(get_viewport().gui_get_focus_owner()), 0)


## Foca o botão pedido ou, se estiver desativado, o primeiro disponível.
func focus_button(index: int) -> void:
	var buttons := page_buttons()
	if index < buttons.size() and not buttons[index].disabled:
		buttons[index].grab_focus()
		return
	for item: Button in buttons:
		if not item.disabled:
			item.grab_focus()
			return


func heading(value: String) -> void:
	var title := label(value.to_upper(), GOLD)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	if FONT.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE).x <= WIDTH:
		title.add_theme_font_size_override("font_size", TITLE_SIZE)


func label(value: String, tint := MUTED) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.custom_minimum_size.x = WIDTH
	item.size.x = WIDTH
	item.add_theme_color_override("font_color", tint)
	body.add_child(item)
	return item


func button(value: String, callback: Callable, parent: Container, width := 0, height := 24) -> Button:
	var item := Button.new()
	item.text = value
	item.custom_minimum_size = Vector2(width, height)
	if callback.is_valid():
		item.pressed.connect(callback)
	# Mouse e teclado compartilham o destaque, mas só o movimento o muda:
	# um mouse parado não rouba o foco quando a página troca embaixo dele.
	item.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and not event.relative.is_zero_approx() \
				and not item.disabled and not item.has_focus():
			item.grab_focus()
	)
	parent.add_child(item)
	return item


func action(value: String, callback: Callable, height := 24) -> Button:
	return button(value, callback, body, 0, height)


func back(destination := "home") -> void:
	action("Voltar", navigate.bind(destination))


func navigate(destination: String) -> void:
	notice = ""
	show_page(destination)


## Escreve em pixels inteiros dentro de um cartão desenhado à mão.
func write(item: Control, value: String, point: Vector2, tint: Color) -> void:
	item.draw_string(FONT, point + Vector2(0, 10), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tint)


func portrait(item: Control, id: String, point: Vector2) -> void:
	paint_portrait(item, id, point)


static func paint_portrait(item: Control, id: String, point: Vector2) -> void:
	var corner: Vector2 = {"warrior": Vector2(12, 5), "assassin": Vector2(10, 1)}.get(id, Vector2(10, 2))
	var source := Rect2(corner, Vector2(28, 24))
	item.draw_rect(Rect2(point - Vector2.ONE, source.size + Vector2(2, 2)), Color("#0c0914"))
	item.draw_rect(Rect2(point, source.size), Color("#3a2f55"))
	item.draw_texture_rect_region(Profile.hero_sheet(id), Rect2(point, source.size), source)


func home_menu() -> void:
	var recent := latest_slot()
	if recent > 0:
		var data := Profile.read_slot(recent)
		var card := action("", continue_game.bind(recent), 34)
		card.draw.connect(func() -> void:
			portrait(card, data["class"], Vector2(5, 5))
			write(card, "CONTINUAR", Vector2(39, 4), GOLD)
			write(card, Profile.run_title(data), Vector2(39, 16), CREAM)
		)
	menu_item("sword", "MODO OFFLINE", navigate.bind("offline"))
	menu_item("online", "MODO ONLINE", navigate.bind("online"))
	menu_item("heroes", "PERSONAGENS", navigate.bind("heroes"))
	menu_item("gear", "CONFIGURAÇÕES", navigate.bind("settings"))
	menu_item("door", "SAIR DO JOGO", get_tree().quit)


func menu_item(icon: String, value: String, callback: Callable) -> void:
	var item := action(value, callback, 25)
	item.icon = ICONS[icon]
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.add_theme_constant_override("h_separation", 9)
	for state: String in BUTTON_STYLES:
		item.add_theme_stylebox_override(state, slab(BUTTON_STYLES[state], 13.0))


## Save válido gravado por último, ou 0 se não houver nenhum.
func latest_slot() -> int:
	var best := 0
	var newest := -1
	for index in range(1, Profile.SAVE_COUNT + 1):
		if Profile.read_slot(index).is_empty():
			continue
		var stamp := FileAccess.get_modified_time(Profile.slot_path(index))
		if stamp > newest:
			newest = stamp
			best = index
	return best


func offline_menu() -> void:
	heading("Modo offline")
	for index in range(1, Profile.SAVE_COUNT + 1):
		var data := Profile.read_slot(index)
		if data.is_empty() and not Profile.occupied(index):
			action("+ Nova partida · Save %d" % index, choose_slot.bind(index), 34)
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		body.add_child(row)
		var card := button("", continue_game.bind(index), row, 0, 34)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.disabled = data.is_empty()
		card.draw.connect(draw_save.bind(card, index, data))
		var remove := button("", ask_delete.bind(index), row, 25, 34)
		remove.icon = TRASH
		remove.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		remove.tooltip_text = "Excluir save %d" % index
	back()


func draw_save(card: Button, index: int, data: Dictionary) -> void:
	if data.is_empty():
		write(card, "Save %d" % index, Vector2(8, 4), MUTED)
		write(card, "Arquivo incompatível", Vector2(8, 16), MUTED)
		return
	portrait(card, data["class"], Vector2(5, 5))
	var area := "Santuário" if data.get("sanctuary", true) else "Treino"
	var crypt: Dictionary = data.get("crypt", {})
	if crypt.get("inside", false):
		area = "Sala 1-%d" % (int(crypt.get("stage", 0)) + 1)
	elif data.get("wilds", {}).get("inside", false):
		area = "Fronteira"
	elif crypt.get("done", false) or crypt.get("victories", 0) > 0:
		area = "Fase 1 ✓"
	write(card, Profile.run_title(data), Vector2(38, 4), CREAM)
	write(card, "%s · %s" % [area, play_time(data)], Vector2(38, 16), MUTED)


func play_time(data: Dictionary) -> String:
	var minutes := floori(float(data.get("seconds", 0.0)) / 60.0)
	return "%d min" % minutes if minutes < 60 else "%dh %02d" % [minutes / 60, minutes % 60]


func class_menu() -> void:
	heading("Sua classe")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	body.add_child(grid)
	var about := Control.new()
	about.custom_minimum_size = Vector2(WIDTH, 52)
	about.draw.connect(func() -> void: draw_skill(about, scenery.highlight))
	for id: String in Profile.CLASSES:
		var card := button("", new_game.bind(id), grid, 92, 44)
		card.draw.connect(draw_class.bind(card, id))
		card.focus_entered.connect(func() -> void:
			scenery.highlight = id
			about.queue_redraw()
		)
	body.add_child(about)
	back("offline")


func draw_class(card: Button, id: String) -> void:
	var info: Dictionary = Profile.CLASSES[id]
	portrait(card, id, Vector2(4, 4))
	for index in range(info.hearts):
		card.draw_rect(Rect2(38 + index * 9, 7, 7, 6), Color("#0c0914"))
		card.draw_rect(Rect2(39 + index * 9, 8, 5, 4), Color("#e2344a"))
	card.draw_rect(Rect2(38, 18, 48, 5), Color("#0c0914"))
	card.draw_rect(Rect2(39, 19, floorf(46.0 * info.energy / 125.0), 3), Color("#1fd6e6"))
	var width := FONT.get_string_size(info.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	write(card, info.name, Vector2(floorf((card.size.x - width) / 2.0), 30), GOLD)


## Função, arma e habilidade da classe em foco.
func draw_skill(item: Control, id: String) -> void:
	if not Profile.CLASSES.has(id):
		return
	var info: Dictionary = Profile.CLASSES[id]
	write(item, "%s · %s" % [info.role, info.weapon], Vector2(0, 0), CREAM)
	write(item, info.skill, Vector2(0, 13), GOLD)
	var y := 25.0
	for line in Story.break_lines(info.text, WIDTH):
		write(item, line, Vector2(0, y), MUTED)
		y += 12.0


func choose_slot(index: int) -> void:
	chosen_slot = index
	navigate("class")


func heroes_menu() -> void:
	heading("Personagens")
	var tabs := GridContainer.new()
	tabs.columns = 6
	tabs.add_theme_constant_override("h_separation", 2)
	body.add_child(tabs)
	for id: String in Profile.CLASSES:
		var tab := button("", show_hero.bind(id), tabs, 29, 28)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.tooltip_text = Profile.CLASSES[id].name
		tab.draw.connect(draw_tab.bind(tab, id, id == shown_class))
	var info: Dictionary = Profile.CLASSES[shown_class]
	label(info.name, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for skin: Dictionary in Profile.SKINS[shown_class]:
		var card := action("", choose_skin.bind(skin), 42)
		card.draw.connect(draw_skin.bind(card, skin))
		card.focus_entered.connect(func() -> void: scenery.preview = {shown_class: skin.sheet})
	scenery.highlight = shown_class
	back()


func show_hero(id: String) -> void:
	shown_class = id
	navigate("heroes")


func choose_skin(skin: Dictionary) -> void:
	if Profile.wear(shown_class, skin.id):
		notice = "" if Profile.save_settings() == OK else "Não foi possível salvar a escolha."
	else:
		notice = "Skin ainda bloqueada."
	show_page("heroes")


func draw_tab(tab: Button, id: String, selected: bool) -> void:
	# Seis abas na mesma linha: só o rosto, sem a moldura do retrato.
	var corner: Vector2 = {"warrior": Vector2(13, 6), "assassin": Vector2(13, 4)}.get(id, Vector2(13, 4))
	tab.draw_texture_rect_region(Profile.hero_sheet(id), Rect2(3, 4, 23, 19), Rect2(corner, Vector2(23, 19)))
	if selected:
		tab.draw_rect(Rect2(6, tab.size.y, tab.size.x - 12, 2), GOLD)


func draw_skin(card: Button, skin: Dictionary) -> void:
	var tint := Color.WHITE if skin.unlocked else Color(0.5, 0.47, 0.6)
	card.draw_texture_rect_region(skin.sheet, Rect2(4, 1, 48, 40), Rect2(0, 0, 48, 40), tint)
	write(card, skin.name, Vector2(56, 9), CREAM if skin.unlocked else MUTED)
	if not skin.unlocked:
		card.draw_texture(LOCK, Vector2(56, 24))
		write(card, "Bloqueada", Vector2(71, 23), Color("#d88a72"))
	elif Profile.worn_skin(shown_class).id == skin.id:
		write(card, "✓ Em uso", Vector2(56, 23), Color("#7fe3a0"))
	else:
		write(card, "Liberada", Vector2(56, 23), MUTED)


func new_game(id: String) -> void:
	if leaving:
		return
	var result := Profile.start_offline(chosen_slot, id)
	if result == OK:
		open_game()
	else:
		notice = "Não foi possível criar o save."
		show_page("class")


func continue_game(index: int) -> void:
	if leaving:
		return
	if Profile.continue_offline(index):
		open_game()
	else:
		notice = "Não foi possível abrir o save."
		show_page("offline")


func ask_delete(index: int) -> void:
	chosen_slot = index
	navigate("delete")


func delete_menu() -> void:
	heading("Excluir save")
	var data := Profile.read_slot(chosen_slot)
	var owner_name: String = "" if data.is_empty() else " (%s)" % Profile.CLASSES[data["class"]].name
	label("O save %d%s será apagado para sempre." % [chosen_slot, owner_name], CREAM)
	action("Cancelar", navigate.bind("offline"))
	action("Excluir partida", delete_slot.bind(chosen_slot))


func delete_slot(index: int) -> void:
	var path := ProjectSettings.globalize_path(Profile.slot_path(index))
	notice = "Save excluído." if DirAccess.remove_absolute(path) == OK else "Não foi possível excluir o save."
	show_page("offline")


func online_menu() -> void:
	heading("Modo online")
	label("Até quatro jogadores enfrentam a cripta. Uma pessoa hospeda e as outras entram pelo endereço dela.")
	var title := LineEdit.new()
	title.text = Profile.player_name
	title.placeholder_text = "Seu nome"
	title.max_length = Online.NAME_LENGTH
	title.text_changed.connect(func(value: String) -> void: Profile.player_name = Online.clean_name(value))
	body.add_child(title)
	var row := HBoxContainer.new()
	body.add_child(row)
	var host_ip := LineEdit.new()
	host_ip.text = address
	host_ip.placeholder_text = "IP do anfitrião"
	host_ip.max_length = 253
	host_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_ip.text_changed.connect(func(value: String) -> void: address = value.strip_edges())
	row.add_child(host_ip)
	var port_field := LineEdit.new()
	port_field.text = str(port)
	port_field.placeholder_text = "Porta"
	port_field.max_length = 5
	port_field.custom_minimum_size = Vector2(47, 24)
	port_field.text_changed.connect(func(value: String) -> void:
		port = int(value) if value.is_valid_int() else 0
	)
	row.add_child(port_field)
	action("Hospedar sala", connect_online.bind(true))
	action("Entrar por endereço", connect_online.bind(false))
	back()


func connect_online(as_host: bool) -> void:
	# Aceita o endereço colado inteiro, como "192.168.0.5:7000".
	if address.count(":") == 1 and address.get_slice(":", 1).is_valid_int():
		port = int(address.get_slice(":", 1)) if not as_host else port
		address = address.get_slice(":", 0)
	if port < 1 or port > 65535 or (not as_host and address.is_empty()):
		notice = "Informe um endereço e uma porta válida."
		show_page("online")
		return
	Profile.save_settings()
	var result := Online.host(port) if as_host else Online.join(address, port)
	if result != OK:
		notice = "Não foi possível abrir a conexão (%s)." % error_string(result)
		show_page("online")
		return
	navigate("lobby")


func lobby_menu() -> void:
	heading("Sala cooperativa")
	if not Online.connected:
		label("Conectando a %s…" % Online.endpoint)
	elif Online.hosting:
		var copy := button("Endereço: " + Online.endpoint, Callable(), body, 0, 20)
		copy.pressed.connect(func() -> void:
			DisplayServer.clipboard_set(Online.endpoint)
			copy.text = "Endereço copiado"
		)
		copy.tooltip_text = "Copiar o endereço para enviar aos amigos"
	else:
		label("Sala em " + Online.endpoint + (" · partida em curso" if Online.started_there() else ""))
	if Online.connected:
		var my_id := multiplayer.get_unique_id()
		var mine: Dictionary = Online.roster.get(my_id, {})
		for player_id: int in Online.roster:
			var identity := Online.player_name(player_id) + (" (você)" if player_id == my_id else "")
			var seat := Control.new()
			seat.custom_minimum_size = Vector2(WIDTH, 26)
			seat.draw.connect(draw_seat.bind(seat, identity, Online.roster[player_id]))
			body.add_child(seat)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		body.add_child(row)
		for id: String in Profile.CLASSES:
			var selected: bool = mine.get("class", "") == id
			var select_button := button("", Online.select.bind(id, false, 0), row, 29, 28)
			select_button.tooltip_text = Profile.CLASSES[id].name
			select_button.draw.connect(draw_tab.bind(select_button, id, selected))
			select_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			select_button.disabled = mine.is_empty()
		var ready: bool = mine.get("ready", false)
		var choice := HBoxContainer.new()
		choice.add_theme_constant_override("separation", 2)
		body.add_child(choice)
		var origin := button("Herói: novo" if Online.source_slot == 0 else "Herói: save %d" % Online.source_slot,
			next_origin, choice)
		origin.tooltip_text = "Um herói de save leva seu nível e guarda o que ganhar"
		origin.disabled = mine.is_empty() or next_save(Online.source_slot) == Online.source_slot
		var confirm := button("Cancelar" if ready else "Entrar" if Online.started_there() else "Estou pronto",
			Online.select.bind(mine.get("class", ""), not ready), choice)
		confirm.disabled = mine.get("class", "").is_empty()
		for item: Button in [origin, confirm]:
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if Online.hosting:
			var host_row := HBoxContainer.new()
			body.add_child(host_row)
			var start := button("Iniciar", Online.start_match, host_row)
			start.disabled = not Online.can_start()
			var leave := button("Sair da sala", leave_lobby, host_row)
			for item: Button in [start, leave]:
				item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			return
	action("Sair da sala", leave_lobby)


## Próximo save que serve de origem; depois do último, volta a um herói novo.
func next_save(from: int) -> int:
	for step in range(1, Profile.SAVE_COUNT + 1):
		var index := (from + step) % (Profile.SAVE_COUNT + 1)
		if index == 0 or not Profile.read_slot(index).is_empty():
			return index
	return from


func next_origin() -> void:
	var index := next_save(Online.source_slot)
	var mine: Dictionary = Online.roster.get(multiplayer.get_unique_id(), {})
	var id: String = Profile.read_slot(index).get("class", mine.get("class", ""))
	if id.is_empty():
		id = "warrior"
	Online.select(id, false, index)


func draw_seat(seat: Control, identity: String, info: Dictionary) -> void:
	var id: String = info["class"]
	if Profile.CLASSES.has(id):
		portrait(seat, id, Vector2(1, 1))
	else:
		seat.draw_rect(Rect2(0, 0, 30, 26), Color("#0c0914"))
		seat.draw_rect(Rect2(1, 1, 28, 24), Color("#241d36"))
		write(seat, "?", Vector2(12, 7), MUTED)
	write(seat, identity, Vector2(36, 1), CREAM)
	var line := "Escolhendo classe"
	if Profile.CLASSES.has(id):
		var hero := Classes.clean(id, info.get("hero"))
		line = "%s nv %d" % [Classes.title(id, hero.subclass), hero.level]
	write(seat, line, Vector2(36, 13), MUTED)
	if info.get("playing", false):
		write(seat, "Jogando", Vector2(138, 13), GOLD)
	elif info.ready:
		write(seat, "✓ Pronto", Vector2(138, 7), Color("#7fe3a0"))


func lobby_changed() -> void:
	if page == "lobby" and not Online.started:
		show_page("lobby")


func leave_lobby() -> void:
	Online.leave()
	navigate("online")


func connection_ended(reason: String) -> void:
	notice = reason
	show_page("online")


func settings_menu() -> void:
	heading("Configurações")
	action("Tela cheia: " + ("Sim" if Profile.fullscreen else "Não"), toggle_setting.bind(true))
	action("Reduzir animações: " + ("Sim" if Profile.reduced_motion else "Não"), toggle_setting.bind(false))
	action("Volume da música: " + volume_text(Profile.music_volume), change_music)
	action("Volume dos efeitos: " + volume_text(Profile.effects_volume), change_effects)
	label("CONTROLES", GOLD)
	var keys := GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 10)
	keys.add_theme_constant_override("v_separation", 1)
	body.add_child(keys)
	var controls := [["WASD / setas", "Mover"], ["J / clique", "Atacar"], ["Espaço", "Esquivar"],
		["Z · X · C", "Itens e especial"], ["E", "Portal e baú"], ["Esc", "Pausa"]]
	if Profile.using_pad:
		controls = [["Analógico", "Mover"], ["X", "Atacar"], ["A", "Esquivar"],
			["B · LB · RB", "Itens e especial"], ["Y", "Portal e baú"], ["Start", "Pausa"]]
	for line in controls:
		for column in 2:
			var item := Label.new()
			item.text = line[column]
			item.add_theme_color_override("font_color", CREAM if column == 0 else MUTED)
			keys.add_child(item)
	back()


func toggle_setting(display: bool) -> void:
	if display:
		Profile.fullscreen = not Profile.fullscreen
	else:
		Profile.reduced_motion = not Profile.reduced_motion
	store_settings()


func store_settings() -> void:
	var result := Profile.save_settings()
	notice = "" if result == OK else "Não foi possível salvar as configurações."
	show_page("settings")


func open_game() -> void:
	if leaving:
		return
	leaving = true
	var online := Online.started
	var destination: String = Profile.next_scene()
	if online:
		destination = Profile.CRYPT if Online.place == "crypt" else GAME
	if Profile.reduced_motion:
		get_tree().change_scene_to_file(destination)
		return
	fade_music(-50.0, 0.4 if online else 1.2)
	get_viewport().gui_release_focus()
	for item: Button in page_buttons():
		item.disabled = true
	var wipe := Wipe.new()
	get_tree().root.add_child(wipe)
	# No online todos entram logo; sozinho, o herói caminha até o portal.
	if not online:
		scenery.traveller = Profile.active_class
		var walk := create_tween().set_parallel()
		walk.tween_property(scenery, "journey", 1.0, 0.9)
		for item: CanvasItem in [body, panel, logo, hint]:
			walk.tween_property(item, "modulate:a", 0.0, 0.2)
		await walk.finished
	await wipe.close(scenery.position + Vector2(256, 82), 0.4)
	if online and not Online.started:
		# A sala caiu durante a transição: fica no menu, já com o aviso.
		leaving = false
		fade_music(Profile.music_level(), 0.4)
		wipe.open(Vector2(256, 144), 0.3)
		return
	get_tree().change_scene_to_file(destination)
	wipe.open(Vector2(256, 200), 0.5)
