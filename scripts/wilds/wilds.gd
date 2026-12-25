extends Node2D
## Fronteira: mundo aberto para ganhar experiência, moedas e materiais.
## O combate é o mesmo da Cripta (battlefield.gd e hero.gd).

const Battlefield := preload("res://scripts/crypt/battlefield.gd")
const PlayerInput := preload("res://scripts/crypt/player_input.gd")
const WildsCamera := preload("res://scripts/crypt/crypt_camera.gd")
const Hud := preload("res://scripts/wilds/wilds_hud.gd")
const Shop := preload("res://scripts/wilds/shop_panel.gd")
const HERO := preload("res://scenes/crypt/hero.tscn")
const MatchAudio := preload("res://scripts/match_audio.gd")
const Pause := preload("res://scripts/pause_panel.gd")
const Wipe := preload("res://scripts/portal_wipe.gd")
const Menu := preload("res://scripts/main_menu.gd")
const Sanctuary := preload("res://scripts/hollow_gate.gd")
const Chooser := preload("res://scripts/crypt/subclass_panel.gd")
const Classes := preload("res://scripts/classes.gd")
const MAIN_MENU := "res://scenes/main_menu.tscn"
const SCREEN := Vector2(512, 288)
const AUTOSAVE := 8.0
## Inimigos desistem a esta distância e somem bem longe da tela.
const LEASH := 235.0
const FORGET := 620.0
const REST_BEAT := 1.4

## "play", "fallen" ou "leave".
var mode := "play"
var mode_clock := 0.0
var field := Battlefield.new()
var camera := WildsCamera.new()
var controls := PlayerInput.new()
var hero: Node2D
var sounds := MatchAudio.new()
var pause_panel := Pause.new()
var pause_menu: Control
var chooser := Chooser.new()
var chooser_button: Button
var shop := Shop.new()
var hud := Hud.new()
var fall_panel: Control
var notice := ""
var notice_time := 0.0
var region := ""
var region_time := 0.0
var seconds := 0.0
var save_clock := AUTOSAVE
var rest_clock := 0.0
## Moedas perdidas na última queda.
var lost := 0
## Coleta em curso.
var gathering: Node2D = null
var gather_time := 0.0
var gather_beat := 0
var offered := false

@onready var map: Node2D = $Map


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color("#0b1014"))
	sounds.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sounds)
	add_child(controls)
	add_child(camera)
	field.sounds = sounds
	field.camera = camera
	field.hero_down.connect(fell)
	add_child(field)
	hero = HERO.instantiate()
	hero.prepare(Profile.active_class)
	hero.carry(Profile.hero_bag())
	hero.restore(Profile.hero_progress())
	field.add_hero(hero)
	field.enter_room(map)
	field.rng.randomize()
	field.refuge = map.camp
	field.active = true
	seconds = float(Profile.saved_run.get("seconds", 0.0))
	offered = hero.can_choose()
	build_interface()
	place(map.entry_point())
	resume()
	camera.frame_room(map.size)
	camera.make_current()
	camera.snap_to(hero.position)
	sounds.enter_room("wilds")
	save_progress(true)


func place(at: Vector2) -> void:
	hero.settle(at)
	hero.facing = Vector2.DOWN
	hero.refresh()


## Quem continua dentro da Fronteira volta com a vida que tinha; as esperas correm mesmo fora dela.
func resume() -> void:
	var saved: Dictionary = Profile.saved_run.get("wilds", {})
	var stamp: Variant = saved.get("time")
	if stamp is float or stamp is int:
		map.restore_waits(saved.get("waits"), maxf(0.0, Time.get_unix_time_from_system() - stamp))
	var health: Variant = saved.get("health")
	if saved.get("inside", false) and (health is int or health is float):
		hero.health = clampi(health, 1, hero.max_health)


# --- Progresso --------------------------------------------------------------

func save_progress(inside: bool) -> Error:
	save_clock = AUTOSAVE
	var data: Dictionary = Profile.saved_run.duplicate(true)
	data["seconds"] = seconds
	data["position"] = Sanctuary.PASSAGE_SPAWN
	data["sanctuary"] = true
	data["hero"] = hero.progress()
	data["bag"] = hero.bag.snapshot()
	data["wilds"] = {"inside": inside, "time": Time.get_unix_time_from_system(), "waits": map.waits(),
		"health": hero.max_health if hero.fallen else hero.health}
	if Profile.slot == 0:
		Profile.saved_run = data
		return OK
	return Profile.save_run(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		save_progress(true)


# --- Entrada ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if mode != "play" or chooser.is_open() or shop.is_open():
		return
	var pad: int = event.button_index if event is InputEventJoypadButton and event.pressed else -1
	var key: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else -1
	if key == KEY_ESCAPE or pad == JOY_BUTTON_START or (pad == JOY_BUTTON_B and pause_menu.visible):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if pause_menu.visible:
		return
	var action := controls.action_of(event)
	if action == &"interact":
		interact()
	elif action in [&"attack", &"special", &"bomb"] and map.camp.has_point(hero.position):
		show_notice("ARMAS GUARDADAS NO ACAMPAMENTO", 1.2)
	elif action != &"":
		stop_gathering()
		hero.request(action)


func interact() -> void:
	if gathering:
		return
	if map.merchant.near(hero.position):
		shop.open()
		return
	var node: Node2D = map.harvest_near(hero.position)
	if node and hero.swing_time <= 0.0 and hero.dash_time <= 0.0 and hero.rush_time <= 0.0:
		gathering = node
		gather_time = 0.0
		gather_beat = 0
		hero.facing = hero.position.direction_to(node.position)
		hero.looking_left = node.position.x < hero.position.x


## Convite para a tecla de ação, ou vazio.
func hint() -> String:
	if gathering or mode != "play":
		return ""
	if map.merchant.near(hero.position):
		return "FALAR COM O MERCADOR"
	var node: Node2D = map.harvest_near(hero.position)
	if node:
		return "MINERAR COBRE" if node.kind == "copper" else "COLHER LAVANDA"
	return ""


func tool_target() -> Node2D:
	return gathering if gathering else map.harvest_near(hero.position)


# --- Laço principal ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	if pause_menu.visible or chooser.is_open() or shop.is_open():
		return
	mode_clock += delta
	notice_time = maxf(0.0, notice_time - delta)
	region_time = maxf(0.0, region_time - delta)
	if mode == "play":
		play_step(delta)
	elif mode == "fallen":
		fall_panel.visible = mode_clock > 1.2
		if fall_panel.visible and get_viewport().gui_get_focus_owner() == null:
			fall_panel.find_children("*", "Button", true, false)[0].grab_focus()
	field.advance_effects(delta)
	camera.focus = hero.position + Vector2(0, -10)
	camera.advance(delta)


func play_step(delta: float) -> void:
	seconds += delta
	save_clock -= delta
	if save_clock <= 0.0 and save_progress(true) != OK:
		show_notice("FALHA AO SALVAR O PROGRESSO", 2.0)
	hero.wish = controls.direction()
	if gathering:
		gather(delta)
	map.advance(delta, hero.position)
	field.step(delta)
	if mode != "play":
		return
	populate(delta)
	rest_at_camp(delta)
	name_region()
	if hero.can_choose() and not offered and field.foes.all(func(foe: Node2D) -> bool:
			return not foe.alive or foe.position.distance_to(hero.position) > LEASH):
		offered = true
		sounds.play("level")
		chooser.open()
	elif map.at_portal(hero.position):
		leave_by_portal()


## Traz bandos para perto, faz desistir quem ficou para trás e protege o acampamento.
func populate(delta: float) -> void:
	# A câmera para nas bordas do mapa, então a tela nem sempre está centrada no herói.
	var view := Rect2(hero.position.clamp(SCREEN / 2.0, map.size - SCREEN / 2.0) - SCREEN / 2.0, SCREEN).grow(40.0)
	for point: Node in map.spawns:
		if point.advance(delta, hero.position, view):
			for index: int in point.amount:
				var foe: Node2D = field.spawn(point.kind, point.position + Vector2.from_angle(index * 2.4) * 18.0 * mini(index, 1))
				foe.state = "wait"
				point.pack.append(foe)
	var safe: bool = map.camp.has_point(hero.position)
	for foe: Node2D in field.foes.duplicate():
		if not foe.alive or foe.state in ["rise", "wait"]:
			pass
		elif safe or foe.position.distance_to(hero.position) > LEASH:
			foe.enter("wait")
		if foe.alive and foe.position.distance_to(hero.position) > FORGET:
			# Quem só ficou longe volta sem espera.
			for point: Node in map.spawns:
				point.pack.erase(foe)
			field.foes.erase(foe)
			foe.queue_free()
	for orb: Node2D in field.orbs.duplicate():
		if map.camp.has_point(orb.position):
			field.dissolve(orb)


func rest_at_camp(delta: float) -> void:
	if not map.camp.has_point(hero.position) or hero.health >= hero.max_health:
		rest_clock = 0.0
		return
	rest_clock += delta
	if rest_clock >= REST_BEAT:
		rest_clock = 0.0
		hero.heal(1)


func name_region() -> void:
	var next: String = map.region_at(hero.position)
	if not next.is_empty() and next != region:
		region = next
		region_time = 2.6


# --- Coleta -----------------------------------------------------------------

func gather(delta: float) -> void:
	if not hero.wish.is_zero_approx() or hero.hurt_time > 0.0:
		stop_gathering()
		return
	gather_time += delta
	gathering.show_tool(minf(gather_time / gathering.BEAT, 1.0), 1.0 if gathering.position.x >= hero.position.x else -1.0)
	if gather_time < gathering.BEAT:
		return
	gather_time = 0.0
	gather_beat += 1
	var copper: bool = gathering.kind == "copper"
	var at := gathering.position + Vector2(0, -8)
	sounds.play("pick" if copper else "reap")
	field.burst(at, 7, Color("#ffa05c") if copper else Color("#c08cf5"))
	if gather_beat < gathering.beats():
		return
	var amount := field.rng.randi_range(1, 2) if copper else field.rng.randi_range(1, 3)
	hero.bag.gather(gathering.kind, amount)
	hero.gain(1)
	field.word("+%d %s" % [amount, "COBRE" if copper else "LAVANDA"], at + Vector2(0, -16), Color("#ffd880"))
	gathering.exhaust()
	gathering = null


func stop_gathering() -> void:
	if gathering:
		gathering.show_tool(-1.0, 1.0)
		gathering = null


# --- Queda e saída ----------------------------------------------------------

func fell() -> void:
	stop_gathering()
	lost = hero.bag.coins / 5
	hero.bag.coins -= lost
	mode = "fallen"
	mode_clock = 0.0
	field.active = false
	sounds.play("fall")
	save_progress(true)


func wake_at_camp() -> void:
	fall_panel.hide()
	for foe in field.foes:
		foe.queue_free()
	for point: Node in map.spawns:
		point.pack.clear()
	# O mapa é o mesmo: o que ficou no chão precisa sair com as listas.
	for list: Array[Node2D] in [field.orbs, field.bolts, field.bombs, field.hearts, field.treasure]:
		field.remove_all(list)
	field.enter_room(map)
	hero.health = hero.max_health
	place(map.camp_point())
	camera.snap_to(hero.position)
	mode = "play"
	field.active = true
	save_progress(true)


func leave_by_portal() -> void:
	if save_progress(false) != OK:
		show_notice("FALHA AO SALVAR. TENTE NOVAMENTE.", 3.0)
		place(map.entry_point())
		return
	mode = "leave"
	field.active = false
	sounds.play("portal")
	if not Profile.reduced_motion:
		var wipe := Wipe.new()
		get_tree().root.add_child(wipe)
		await wipe.close(hero.get_global_transform_with_canvas().origin + Vector2(0, -12), 0.4)
		if not is_inside_tree():
			wipe.queue_free()
			return
		wipe.open(Vector2(440, 170), 0.45)
	get_tree().change_scene_to_file(Profile.SANCTUARY)


func leave_to(scene: String, inside: bool) -> void:
	if save_progress(inside) != OK:
		pause_panel.status.text = "Falha ao salvar. Tente novamente."
		show_notice("FALHA AO SALVAR. TENTE NOVAMENTE.", 3.0)
		return
	get_tree().change_scene_to_file(scene)


func show_notice(value: String, duration: float) -> void:
	notice = value
	notice_time = duration


# --- Menus ------------------------------------------------------------------

func build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.wilds = self
	hud.crypt = self
	var holder := Node2D.new()
	layer.add_child(holder)
	holder.add_child(hud)
	hud.game = hero
	add_child(pause_panel)
	pause_panel.build(sounds)
	pause_panel.add_button("Retomar", toggle_pause)
	chooser_button = pause_panel.add_button("Escolher subclasse", choose_from_pause)
	pause_panel.add_volumes()
	pause_panel.add_button("Voltar ao santuário", leave_to.bind(Profile.SANCTUARY, false))
	pause_panel.add_button("Salvar e sair", leave_to.bind(MAIN_MENU, true))
	pause_menu = pause_panel.overlay
	build_fall_panel()
	add_child(shop)
	shop.build(hero.bag, sounds)
	shop.traded.connect(func() -> void:
		var hearts: int = hero.max_health
		hero.wear_gear()
		hero.health += hero.max_health - hearts
		save_progress(true)
	)
	add_child(chooser)
	chooser.build(hero.class_id)
	chooser.chosen.connect(func(id: String) -> void:
		hero.take_subclass(id)
		field.burst(hero.position + Vector2(0, -14), 40, Color("#ffd880"))
		sounds.play("holy")
		show_notice("VOCÊ AGORA É %s" % Classes.title(hero.class_id, id).to_upper(), 3.0)
		save_progress(true)
	)


func toggle_pause() -> void:
	chooser_button.visible = hero.can_choose()
	if pause_panel.toggle():
		pause_panel.status.text = "%s nv %d\n%d moedas" % [Classes.title(hero.class_id, hero.subclass), hero.level, hero.bag.coins]
		pause_panel.fit()


func choose_from_pause() -> void:
	toggle_pause()
	chooser.open()


func build_fall_panel() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	fall_panel = Control.new()
	fall_panel.size = SCREEN
	fall_panel.theme = Menu.menu_theme()
	layer.add_child(fall_panel)
	var choices := VBoxContainer.new()
	choices.position = Vector2(166, 160)
	choices.custom_minimum_size.x = 180
	fall_panel.add_child(choices)
	for entry: Array in [["Acordar no acampamento", wake_at_camp], ["Voltar ao santuário", leave_to.bind(Profile.SANCTUARY, false)]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size.y = 24
		button.pressed.connect(entry[1])
		choices.add_child(button)
	fall_panel.hide()
