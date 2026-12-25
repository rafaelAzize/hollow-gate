extends CanvasLayer
## Painel de pausa com volumes, usado em todas as salas.

const Menu := preload("res://scripts/main_menu.gd")

var overlay := ColorRect.new()
var frame := NinePatchRect.new()
var actions := VBoxContainer.new()
var status := Label.new()
var music_button: Button
var effects_button: Button
var sounds: Node


func build(audio: Node) -> void:
	sounds = audio
	overlay.color = Color("#0c0919c9")
	overlay.size = Vector2(512, 288)
	overlay.theme = Menu.menu_theme()
	add_child(overlay)
	frame.texture = Menu.PANEL
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_patch_margin(side, 10)
	overlay.add_child(frame)
	actions.custom_minimum_size.x = 172
	overlay.add_child(actions)
	var title := Label.new()
	title.text = "PAUSA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	actions.add_child(title)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	actions.add_child(status)
	overlay.hide()


func add_button(title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 23
	button.pressed.connect(callback)
	actions.add_child(button)
	return button


func add_volumes() -> void:
	music_button = add_button("", change_music)
	effects_button = add_button("", change_effects)
	show_volumes()


## Centraliza o painel depois que todos os botões entraram.
func fit() -> void:
	var extent := actions.get_combined_minimum_size()
	actions.position = ((overlay.size - extent) / 2.0).round()
	frame.position = actions.position - Vector2(14, 12)
	frame.size = extent + Vector2(28, 26)


func show_volumes() -> void:
	music_button.text = "Música: " + Menu.volume_text(Profile.music_volume)
	effects_button.text = "Efeitos: " + Menu.volume_text(Profile.effects_volume)


## Ao mexer no volume a música volta ao nível real, para dar para comparar.
func change_music() -> void:
	Profile.music_volume = Menu.next_volume(Profile.music_volume)
	sounds.set_paused(false)
	store_volumes()


func change_effects() -> void:
	Profile.effects_volume = Menu.next_volume(Profile.effects_volume)
	sounds.attack(Profile.active_class)
	store_volumes()


func store_volumes() -> void:
	show_volumes()
	if Profile.save_settings() != OK:
		status.text = "Falha ao salvar o volume."


## Alterna o painel e devolve se ficou aberto.
func toggle() -> bool:
	overlay.visible = not overlay.visible
	sounds.play("pause")
	sounds.set_paused(overlay.visible)
	if overlay.visible:
		overlay.find_children("*", "Button", true, false)[0].grab_focus()
	return overlay.visible
