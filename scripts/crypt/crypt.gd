extends Node2D
## Fase 1: a Cripta Esquecida. Liga salas, jogadores, câmera, cenas e progresso salvo.
## As regras de combate ficam em battlefield.gd e o estado das salas em dungeon_state.gd.

const DungeonState := preload("res://scripts/crypt/dungeon_state.gd")
const Battlefield := preload("res://scripts/crypt/battlefield.gd")
const PlayerInput := preload("res://scripts/crypt/player_input.gd")
const CryptCamera := preload("res://scripts/crypt/crypt_camera.gd")
const Hud := preload("res://scripts/crypt/crypt_hud.gd")
const HERO := preload("res://scenes/crypt/hero.tscn")
const MatchAudio := preload("res://scripts/match_audio.gd")
const Pause := preload("res://scripts/pause_panel.gd")
const Story := preload("res://scripts/story.gd")
const Wipe := preload("res://scripts/portal_wipe.gd")
const Menu := preload("res://scripts/main_menu.gd")
const Art := preload("res://scripts/chamber_art.gd")
const Chooser := preload("res://scripts/crypt/subclass_panel.gd")
const Classes := preload("res://scripts/classes.gd")
const SANCTUARY := "res://scenes/hollow_gate.tscn"
const MAIN_MENU := "res://scenes/main_menu.tscn"
const SCREEN := Vector2(512, 288)
const CLEARED := DungeonState.Room.CLEARED
const INTRO_LENGTH := 5.4
## Penumbra da cripta: escura, mas legível.
const AMBIENT := Color(0.8, 0.77, 0.9)

## "enter", "play", "scene" (cena do chefe), "fallen", "leave" ou "ending".
var mode := "enter"
var mode_clock := 0.0
var dungeon: DungeonState
var room: Node2D
var field := Battlefield.new()
var camera := CryptCamera.new()
var controls := PlayerInput.new()
## O herói desta tela. Os demais, no futuro, entram em field.heroes.
var hero: Node2D
var boss: Node2D = null
var letterbox := 0.0
var notice := ""
var notice_time := 0.0
var base_seconds := 0.0
## Recursos com que a sala atual começou, para recomeçar dela.
var checkpoint: Dictionary = {}
var sounds := MatchAudio.new()
var pause_panel := Pause.new()
var pause_menu: Control
var hud := Hud.new()
var fall_panel: Control
var chooser := Chooser.new()
var chooser_button: Button
var cleared_at := 0.0
## A escolha se abre sozinha só uma vez por sala.
var offered := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	RenderingServer.set_default_clear_color(Color("#090812"))
	var ambient := CanvasModulate.new()
	ambient.color = AMBIENT
	add_child(ambient)
	sounds.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sounds)
	add_child(controls)
	add_child(camera)
	field.sounds = sounds
	field.camera = camera
	field.hero_down.connect(party_fell)
	field.foe_down.connect(func(_foe: Node2D) -> void: dungeon.kills += 1)
	add_child(field)
	hero = HERO.instantiate()
	hero.prepare(Profile.active_class)
	hero.carry(Profile.hero_bag())
	hero.restore(Profile.hero_progress())
	field.add_hero(hero)
	restore_progress()
	var layer := CanvasLayer.new()
	add_child(layer)
	var holder := Node2D.new()
	layer.add_child(holder)
	hud.crypt = self
	holder.add_child(hud)
	hud.game = hero
	build_pause()
	build_fall_panel()
	build_chooser()
	open_room(dungeon.current, "south")


func restore_progress() -> void:
	var saved: Dictionary = Profile.saved_run.get("crypt", {})
	base_seconds = float(Profile.saved_run.get("seconds", 0.0))
	var fresh: bool = saved.is_empty() or saved.get("done", false)
	var old_seed: Variant = saved.get("seed")
	dungeon = DungeonState.new(int(old_seed) if not fresh and (old_seed is int or old_seed is float) else randi())
	if not fresh:
		dungeon.restore(saved)
		# O coração do baú se soma ao da armadura, mesmo comprada depois.
		var armor: int = hero.bag.tier("armor")
		var old_max: int = saved.get("max_health", 0) + armor - saved.get("armor", 0)
		hero.max_health = clampi(old_max, hero.max_health, hero.max_health + 1)
		hero.health = clampi(saved.get("health", hero.max_health), 1, hero.max_health)
		base_seconds = maxf(0.0, base_seconds - dungeon.seconds)
	else:
		# Uma expedição nova nunca começa de mãos vazias.
		hero.potions = maxi(hero.potions, 1)
		hero.bombs = maxi(hero.bombs, 2)
	field.rng.seed = dungeon.plan.run_seed
	for problem in dungeon.plan.problems():
		push_error("Mapa da cripta: " + problem)


## Troca de sala. "side" é a porta por onde se entra nela.
func open_room(index: int, side: String) -> void:
	dungeon.current = index
	var next: Node2D = load(dungeon.plan.rooms[index].scene).instantiate()
	add_child(next)
	move_child(next, 0)
	field.enter_room(next)
	if room:
		room.queue_free()
	room = next
	boss = null
	offered = false
	cleared_at = 0.0
	room.arrange(dungeon.rooms[index], dungeon.chests[index])
	room.state_changed.connect(room_state_changed)
	room.wave_requested.connect(start_wave)
	room.spikes_rose.connect(func(at: Vector2) -> void:
		if at.distance_to(hero.position) < 70.0 and randf() < 0.4:
			sounds.play("spikes", -8.0)
	)
	room.chest.opened.connect(give_reward.bind(index))
	hero.settle(room.entry_point() + Vector2(0, 46) if side == "south" else room.exit_point() + Vector2(0, -20))
	hero.facing = Vector2.UP if side == "south" else Vector2.DOWN
	hero.refresh()
	mark_checkpoint()
	change_mode("enter")
	camera.frame_room(room.size)
	camera.speed = 9.0
	camera.snap_to(hero.position)
	camera.make_current()
	sounds.enter_room("crypt")
	save_progress(true)


func change_mode(next: String) -> void:
	mode = next
	mode_clock = 0.0
	field.active = next == "play"


func mark_checkpoint() -> void:
	checkpoint = {"health": hero.health, "potions": hero.potions, "bombs": hero.bombs, "max_health": hero.max_health,
		"armor": hero.bag.tier("armor")}


## Grava o ponto de retorno: o começo da sala em combate ou a situação atual, se ela já foi vencida.
func save_progress(inside: bool, done := false) -> Error:
	if room.state == CLEARED and not hero.fallen:
		mark_checkpoint()
	var data: Dictionary = Profile.saved_run.duplicate(true)
	var past: Dictionary = Profile.saved_run.get("crypt", {})
	data["seconds"] = base_seconds + dungeon.seconds
	data["position"] = Art.SPAWN
	data["sanctuary"] = true
	var progress := {} if done else dungeon.snapshot()
	progress.merge(checkpoint)
	progress["inside"] = inside
	progress["done"] = done
	progress["victories"] = int(past.get("victories", 0)) + int(done)
	data["crypt"] = progress
	data["hero"] = hero.progress()
	# O retorno devolve poções e bombas; as moedas ganhas ficam.
	data["bag"] = hero.bag.snapshot()
	data.bag.merge({"potions": checkpoint.potions, "bombs": checkpoint.bombs}, true)
	if Profile.slot == 0:
		Profile.saved_run = data
		return OK
	return Profile.save_run(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and mode != "ending":
		save_progress(true)


# --- Entrada ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var pad: int = event.button_index if event is InputEventJoypadButton and event.pressed else -1
	var key: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else -1
	if mode == "scene":
		if key in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_J] or pad in [JOY_BUTTON_START, JOY_BUTTON_A, JOY_BUTTON_X]:
			end_scene()
		return
	if mode in ["fallen", "ending", "leave"] or chooser.is_open():
		return
	if key == KEY_ESCAPE or pad == JOY_BUTTON_START or (pad == JOY_BUTTON_B and pause_menu.visible):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if pause_menu.visible or mode != "play":
		return
	var action := controls.action_of(event)
	if action == &"interact":
		open_chest()
	elif action != &"":
		hero.request(action)


func _input(event: InputEvent) -> void:
	if hud.results and event.is_pressed() and not event.is_echo() \
			and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(SANCTUARY)


# --- Laço principal ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	if pause_menu.visible or chooser.is_open():
		return
	mode_clock += delta
	notice_time = maxf(0.0, notice_time - delta)
	letterbox = move_toward(letterbox, 1.0 if mode == "scene" else 0.0, delta * 3.0)
	match mode:
		"enter":
			walk_in(delta)
		"play":
			play_step(delta)
		"scene":
			boss_scene(delta)
		"fallen":
			fall_panel.visible = mode_clock > 1.2
			if fall_panel.visible and get_viewport().gui_get_focus_owner() == null:
				fall_panel.find_children("*", "Button", true, false)[0].grab_focus()
	field.advance_effects(delta)
	camera.focus = hero.position + Vector2(0, -10)
	if mode == "scene" and boss and mode_clock < INTRO_LENGTH - 0.8:
		camera.focus = boss.position + Vector2(0, -40)
	camera.advance(delta)


## O herói entra andando; só depois a sala se fecha.
func walk_in(delta: float) -> void:
	var goal: Vector2 = room.entry_point() if hero.facing == Vector2.UP else room.exit_point() + Vector2(0, 16)
	field.elapsed += delta
	hero.walking = true
	hero.position = hero.position.move_toward(goal, 75.0 * delta)
	hero.refresh()
	if hero.position == goal:
		hero.walking = false
		change_mode("play")
		room.activate()


func play_step(delta: float) -> void:
	dungeon.seconds += delta
	hero.wish = controls.direction()
	room.advance(delta)
	field.step(delta)
	if mode != "play":
		return
	if room.state == DungeonState.Room.COMBAT and field.living_foes() == 0:
		room.next_wave()
	if room.state == CLEARED and hero.can_choose() and not offered and room.clock > cleared_at + 1.4:
		offered = true
		sounds.play("level")
		chooser.open()
		return
	if room.exit_gate.crossed_by(hero.position):
		leave_by("north")
	elif room.entry_gate.crossed_by(hero.position):
		leave_by("south")


func start_wave(spawns: Array, number: int, total: int) -> void:
	if total > 1:
		show_notice("ONDA %d DE %d" % [number, total], 1.4)
	for marker: Marker2D in spawns:
		var foe: Node2D = field.spawn(marker.get_meta("kind", "skeleton"), marker.position)
		if room.dormant:
			foe.state = "wait"
		if room.boss_room:
			boss = foe
			boss.enraged.connect(guardian_enraged)
			change_mode("scene")


func room_state_changed(state: int) -> void:
	dungeon.set_room(dungeon.current, state)
	if state == DungeonState.Room.COMBAT:
		sounds.play("gate", -8.0)
	elif state == CLEARED:
		cleared_at = room.clock
		sounds.play("gate")
		show_notice("O GUARDIÃO CAIU" if room.boss_room else "SALA CONCLUÍDA · O PORTÃO SE ABRIU", 3.0)
		if room.boss_room:
			sounds.enter_room("crypt")


func near_chest() -> bool:
	return room.chest.near(hero.position)


func open_chest() -> void:
	if near_chest() and not room.chest.open() and room.chest.state == "locked":
		show_notice("TRANCADO ATÉ VENCER TODOS", 1.4)


func give_reward(reward: Dictionary, index: int) -> void:
	dungeon.chests[index] = true
	sounds.play("chest")
	field.burst(room.chest.position + Vector2(0, -26), 22, Color("#ffd880"))
	var gains := PackedStringArray()
	for player in field.heroes:
		if reward.has("heart"):
			player.max_health += 1
		if reward.has("heart") or reward.has("full"):
			player.health = player.max_health
		player.potions = mini(9, player.potions + int(reward.get("potions", 0)))
		player.bombs = mini(9, player.bombs + int(reward.get("bombs", 0)))
	if reward.has("heart"):
		gains.append("+1 CORAÇÃO MÁXIMO")
	if reward.has("full"):
		gains.append("VIDA CHEIA")
	if reward.has("potions"):
		gains.append("+%d %s" % [reward.potions, "POÇÃO" if reward.potions == 1 else "POÇÕES"])
	if reward.has("bombs"):
		gains.append("+%d %s" % [reward.bombs, "BOMBA" if reward.bombs == 1 else "BOMBAS"])
	if reward.has("relic"):
		gains.append("RELÍQUIA: CORAÇÃO DO GUARDIÃO")
	show_notice(" · ".join(gains), 3.0)
	# O que veio do baú já vale para o ponto de retorno.
	mark_checkpoint()
	save_progress(true)


func leave_by(side: String) -> void:
	var next := dungeon.plan.neighbour(dungeon.current, side)
	if next < 0:
		if side == "north":
			finish_phase()
		else:
			change_mode("leave")
			save_progress(false)
			await cover(func() -> void: get_tree().change_scene_to_file(SANCTUARY))
		return
	change_mode("leave")
	sounds.play("portal", -6.0)
	await cover(open_room.bind(next, dungeon.plan.OPPOSITE[side]))


## Fecha o círculo, troca o conteúdo e abre de novo.
func cover(change: Callable) -> void:
	if Profile.reduced_motion:
		change.call()
		return
	var wipe := Wipe.new()
	get_tree().root.add_child(wipe)
	await wipe.close(hero.get_global_transform_with_canvas().origin + Vector2(0, -12), 0.35)
	if not is_inside_tree():
		wipe.queue_free()
		return
	change.call()
	wipe.open(SCREEN / 2.0 + Vector2(0, 40), 0.45)


# --- Cenas ------------------------------------------------------------------

func guardian_enraged() -> void:
	show_notice("O GUARDIÃO DESPERTOU POR COMPLETO", 2.2)
	sounds.play("roar")
	camera.shake(6.0)
	field.summon("skeleton")
	field.summon("shield")


## Apresentação do chefe, controlada pelo relógio para poder ser pulada.
func boss_scene(delta: float) -> void:
	var before := mode_clock - delta
	field.elapsed += delta
	camera.speed = 4.0
	boss.clock += delta
	boss.refresh()
	hero.refresh()
	if before < 1.0 and mode_clock >= 1.0:
		show_notice("QUEM OUSA DESPERTAR OS MORTOS?", 1.6)
		sounds.play("curse")
	if before < 2.0 and mode_clock >= 2.0:
		boss.enter("wake")
	if before < 2.9 and mode_clock >= 2.9:
		sounds.play("roar")
		sounds.enter_room("boss")
		camera.shake(7.0)
		field.burst(boss.position + Vector2(0, -60), 30, Color("#e690ff"))
	if mode_clock >= INTRO_LENGTH:
		end_scene()


func end_scene() -> void:
	if mode != "scene":
		return
	if not sounds.in_room("boss"):
		sounds.enter_room("boss")
	notice_time = 0.0
	camera.speed = 9.0
	boss.enter("chase")
	change_mode("play")


func party_fell() -> void:
	dungeon.deaths += 1
	field.remove_all(field.orbs)
	# Quem cai volta inteiro, seja tentando de novo ou continuando depois.
	checkpoint.health = checkpoint.max_health
	checkpoint.potions = maxi(1, checkpoint.potions)
	checkpoint.bombs = maxi(1, checkpoint.bombs)
	change_mode("fallen")
	sounds.play("fall")
	save_progress(true)


func retry() -> void:
	fall_panel.hide()
	hero.max_health = checkpoint.max_health
	hero.health = checkpoint.health
	hero.potions = checkpoint.potions
	hero.bombs = checkpoint.bombs
	# Sala já vencida continua vencida, com o baú como estava.
	if dungeon.rooms[dungeon.current] != CLEARED:
		dungeon.set_room(dungeon.current, DungeonState.Room.UNVISITED)
	open_room(dungeon.current, "south")


func finish_phase() -> void:
	change_mode("ending")
	save_progress(false, true)
	sounds.enter_room(true)
	var story := Story.new(Story.ENDING, sounds)
	add_child(story)
	await story.finished
	hud.results = true


func show_notice(value: String, duration: float) -> void:
	notice = value
	notice_time = duration


# --- Menus ------------------------------------------------------------------

func build_pause() -> void:
	add_child(pause_panel)
	pause_panel.build(sounds)
	pause_panel.add_button("Retomar", toggle_pause)
	chooser_button = pause_panel.add_button("Escolher subclasse", choose_from_pause)
	pause_panel.add_volumes()
	pause_panel.add_button("Voltar ao santuário", leave_to.bind(SANCTUARY, false))
	pause_panel.add_button("Salvar e sair", leave_to.bind(MAIN_MENU, true))
	pause_panel.fit()
	pause_menu = pause_panel.overlay


func toggle_pause() -> void:
	chooser_button.visible = hero.can_choose()
	if pause_panel.toggle():
		pause_panel.status.text = "%s · %s nv %d" % [room.code, Classes.title(hero.class_id, hero.subclass), hero.level]
		pause_panel.fit()


func choose_from_pause() -> void:
	toggle_pause()
	chooser.open()


func build_chooser() -> void:
	add_child(chooser)
	chooser.build(hero.class_id)
	chooser.chosen.connect(func(id: String) -> void:
		hero.take_subclass(id)
		field.burst(hero.position + Vector2(0, -14), 40, Color("#ffd880"))
		sounds.play("holy")
		show_notice("VOCÊ AGORA É %s" % Classes.title(hero.class_id, id).to_upper(), 3.0)
		save_progress(true)
	)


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
	for entry: Array in [["Tentar de novo", retry], ["Voltar ao santuário", leave_to.bind(SANCTUARY, false)]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size.y = 24
		button.pressed.connect(entry[1])
		choices.add_child(button)
	fall_panel.hide()


func leave_to(scene: String, inside: bool) -> void:
	if save_progress(inside) != OK:
		pause_panel.status.text = "Falha ao salvar. Tente novamente."
		if mode == "fallen":
			show_notice("FALHA AO SALVAR. TENTE NOVAMENTE.", 3.0)
		return
	get_tree().change_scene_to_file(scene)
