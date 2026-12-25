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
const Link := preload("res://scripts/crypt/party_link.gd")
const SANCTUARY := "res://scenes/hollow_gate.tscn"
const MAIN_MENU := "res://scenes/main_menu.tscn"
const SCREEN := Vector2(512, 288)
const CLEARED := DungeonState.Room.CLEARED
const INTRO_LENGTH := 5.4
## Quanto o grupo espera por quem ficou para trás depois que alguém cruza o portão.
const GATHER_TIME := 4.0
const GATHER_REACH := 100.0
const REVIVE_TIME := 2.5
const REVIVE_REACH := 24.0
## Vida a mais dos inimigos por aliado.
const TOUGHNESS := 0.6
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
## O herói desta tela. No online, os demais também estão em field.heroes.
var hero: Node2D
var boss: Node2D = null
var letterbox := 0.0
var notice := ""
var notice_time := 0.0
var base_seconds := 0.0
## Recursos com que a sala atual começou, para recomeçar dela.
var checkpoint: Dictionary = {}
## O mesmo para os outros heróis do grupo, por jogador.
var checkpoints: Dictionary = {}
## Verdadeiro em uma partida online; "guest" é quem segue o anfitrião.
var party := false
var guest := false
var link := Link.new()
## Porta por onde o grupo entrou na sala atual.
var entered_by := "south"
## Contagem para seguir sem quem ficou para trás; 0 é ninguém esperando.
var gathering := 0.0
var opening := false
var queued_room: Dictionary = {}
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
	party = Online.started
	guest = party and not Online.hosting
	if not guest:
		field.hero_down.connect(party_fell)
	field.foe_down.connect(func(_foe: Node2D) -> void: dungeon.kills += 1)
	add_child(field)
	if party:
		add_child(link)
		link.setup(self)
		link.sync_party()
		hero = link.mates[multiplayer.get_unique_id()]
		Online.disconnected.connect(connection_ended)
		Online.travelled.connect(travel)
	else:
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
	if not guest:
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
		for id: int in link.mates:
			if Online.kept.has(id) and link.mates[id] != hero:
				link.mates[id].max_health = Online.kept[id].max_health
				link.mates[id].health = Online.kept[id].health
	else:
		# Uma expedição nova nunca começa de mãos vazias.
		for player in field.heroes:
			player.potions = maxi(player.potions, 1)
			player.bombs = maxi(player.bombs, 2)
	field.rng.seed = dungeon.plan.run_seed
	for problem in dungeon.plan.problems():
		push_error("Mapa da cripta: " + problem)


## Troca de sala. "side" é a porta por onde se entra nela.
func open_room(index: int, side: String) -> void:
	build_room(index, side)
	room.arrange(dungeon.rooms[index], dungeon.chests[index])
	room.state_changed.connect(room_state_changed)
	room.wave_requested.connect(start_wave)
	room.chest.opened.connect(give_reward.bind(index))
	gathering = 0.0
	for order in field.heroes.size():
		var player: Node2D = field.heroes[order]
		player.settle(gate_start(side) + formation(order, side))
		# Quem estava caído segue com o grupo, ferido.
		if player.health <= 0:
			player.health = ceili(player.max_health / 2.0)
		player.facing = Vector2.UP if side == "south" else Vector2.DOWN
		player.refresh()
	mark_checkpoint()
	change_mode("enter")
	show_room()
	if party:
		link.announce_room()
	save_progress(true)


## Monta a cena da sala e coloca os heróis nela; vale para anfitrião e convidados.
func build_room(index: int, side: String) -> void:
	dungeon.current = index
	entered_by = side
	# Quem ainda não escolheu decide depois da próxima vitória.
	chooser.overlay.hide()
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
	room.spikes_rose.connect(func(at: Vector2) -> void:
		if at.distance_to(hero.position) < 70.0 and randf() < 0.4:
			sounds.play("spikes", -8.0)
	)


func gate_start(side: String) -> Vector2:
	return room.entry_point() + Vector2(0, 46) if side == "south" else room.exit_point() + Vector2(0, -20)


## O grupo entra em fila dupla; sozinho, pelo meio.
func formation(order: int, side: String) -> Vector2:
	if field.heroes.size() < 2:
		return Vector2.ZERO
	var back := 14.0 if side == "south" else -14.0
	return Vector2(-10.0 if order % 2 == 0 else 10.0, back * (order / 2))


func show_room() -> void:
	camera.frame_room(room.size)
	camera.speed = 9.0
	camera.snap_to(hero.position)
	camera.make_current()
	sounds.enter_room("crypt")


func change_mode(next: String) -> void:
	mode = next
	mode_clock = 0.0
	field.active = next == "play"


func supplies(player: Node2D) -> Dictionary:
	return {"health": maxi(player.health, 1), "potions": player.potions, "bombs": player.bombs,
		"max_health": player.max_health, "armor": player.bag.tier("armor")}


func mark_checkpoint() -> void:
	checkpoint = supplies(hero)
	for id: int in link.mates:
		checkpoints[id] = supplies(link.mates[id])


## Grava o ponto de retorno: o começo da sala em combate ou a situação atual, se ela já foi vencida.
func save_progress(inside: bool, done := false) -> Error:
	if guest:
		return bank_hero()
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
	if party:
		for id: int in link.mates:
			var mate: Node2D = link.mates[id]
			Online.kept[id] = {"hero": mate.progress(), "bag": mate.bag.snapshot(),
				"health": maxi(mate.health, 1), "max_health": mate.max_health}
	if Profile.slot == 0:
		Profile.saved_run = data
		return bank_hero()
	return Profile.save_run(data)


## No online, o que o herói ganhou volta para o save de onde ele veio.
func bank_hero() -> Error:
	if not party or Online.source_slot == 0:
		return OK
	return Profile.bank(Online.source_slot, hero.class_id, hero.progress(), hero.bag.snapshot())


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and mode != "ending":
		save_progress(true)


# --- Entrada ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var pad: int = event.button_index if event is InputEventJoypadButton and event.pressed else -1
	var key: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else -1
	if mode == "scene":
		if key in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_J] or pad in [JOY_BUTTON_START, JOY_BUTTON_A, JOY_BUTTON_X]:
			if guest:
				Online.ask("skip")
			else:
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
	if guest and action != &"":
		link.act(action)
	elif action == &"interact":
		open_chest(hero)
	elif action != &"":
		hero.request(action)


func _input(event: InputEvent) -> void:
	if hud.results and event.is_pressed() and not event.is_echo() \
			and (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(SANCTUARY)


# --- Laço principal ---------------------------------------------------------

func _physics_process(delta: float) -> void:
	var busy: bool = pause_menu.visible or chooser.is_open()
	# Uma partida em grupo não para quando alguém abre um menu.
	if busy and not party:
		return
	mode_clock += delta
	notice_time = maxf(0.0, notice_time - delta)
	letterbox = move_toward(letterbox, 1.0 if mode == "scene" else 0.0, delta * 3.0)
	hero.wish = Vector2.ZERO if busy else controls.direction()
	if guest:
		guest_step(delta)
		return
	match mode:
		"enter":
			walk_in(delta)
		"play":
			play_step(delta)
		"scene":
			boss_scene(delta)
		"fallen":
			fall_panel.visible = mode_clock > 1.2 and not busy
			if fall_panel.visible and get_viewport().gui_get_focus_owner() == null:
				fall_panel.find_children("*", "Button", true, false)[0].grab_focus()
	if party:
		link.watch(delta)
		if not mode in ["ending", "gone"]:
			link.broadcast()
	look_around(delta)


func look_around(delta: float) -> void:
	field.advance_effects(delta)
	camera.focus = hero.position + Vector2(0, -10)
	# Quem caiu acompanha um aliado.
	if hero.fallen and mode == "play":
		for ally in field.heroes:
			if not ally.fallen:
				camera.focus = ally.position + Vector2(0, -10)
				break
	if mode == "scene" and boss and mode_clock < INTRO_LENGTH - 0.8:
		camera.focus = boss.position + Vector2(0, -40)
	camera.advance(delta)


## O herói entra andando; só depois a sala se fecha.
func walk_in(delta: float) -> void:
	field.elapsed += delta
	if party and not link.everyone_here() and mode_clock < Link.ARRIVAL_LIMIT:
		return
	var goal: Vector2 = room.entry_point() if entered_by == "south" else room.exit_point() + Vector2(0, 16)
	var arrived := true
	for order in field.heroes.size():
		var player: Node2D = field.heroes[order]
		var place: Vector2 = goal + formation(order, entered_by)
		player.position = player.position.move_toward(place, 75.0 * delta)
		player.walking = player.position != place
		arrived = arrived and not player.walking
		player.refresh()
	if arrived:
		change_mode("play")
		room.activate()


func play_step(delta: float) -> void:
	dungeon.seconds += delta
	room.advance(delta)
	field.step(delta)
	if mode != "play":
		return
	if room.state == DungeonState.Room.COMBAT and field.living_foes() == 0:
		room.next_wave()
	if party:
		lift_fallen(delta)
	if offer_subclass() and not party:
		return
	watch_gates(delta)


func offer_subclass() -> bool:
	if room.state != CLEARED or not hero.can_choose() or offered or room.clock <= cleared_at + 1.4 \
			or pause_menu.visible or hero.fallen:
		return false
	offered = true
	sounds.play("level")
	chooser.open()
	return true


## Um aliado parado ao lado de quem caiu o levanta em alguns segundos.
func lift_fallen(delta: float) -> void:
	for player in field.heroes:
		if not player.fallen:
			continue
		var helped := field.heroes.any(func(ally: Node2D) -> bool:
			return not ally.fallen and ally.position.distance_to(player.position) < REVIVE_REACH)
		player.revive = clampf(player.revive + delta / REVIVE_TIME * (1.0 if helped else -0.5), 0.0, 1.0)
		if player.revive >= 1.0:
			player.rise()


## Quem cruza um portão leva o grupo: na hora se todos estão perto, ou depois de uma contagem.
func watch_gates(delta: float) -> void:
	var side := ""
	for player in field.heroes:
		if player.fallen:
			continue
		if room.exit_gate.crossed_by(player.position):
			side = "north"
		elif side.is_empty() and room.entry_gate.crossed_by(player.position):
			side = "south"
	if side.is_empty():
		gathering = 0.0
		return
	var gate: Vector2 = room.exit_gate.position if side == "north" else room.entry_gate.position
	var together := field.heroes.all(func(player: Node2D) -> bool:
		return player.fallen or player.position.distance_to(gate) < GATHER_REACH)
	if not together:
		gathering = GATHER_TIME if gathering <= 0.0 else gathering - delta
		if gathering > 0.0:
			for player in field.heroes:
				if room.exit_gate.crossed_by(player.position):
					player.position.y = room.exit_gate.position.y - 6.5
				elif room.entry_gate.crossed_by(player.position):
					player.position.y = room.entry_gate.position.y + 12.5
			return
	gathering = 0.0
	leave_by(side)


func start_wave(spawns: Array, number: int, total: int) -> void:
	field.toughness = 1.0 + TOUGHNESS * (field.heroes.size() - 1)
	if total > 1:
		announce("ONDA %d DE %d" % [number, total], 1.4)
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
		field.sounds.play("gate", -8.0)
	elif state == CLEARED:
		cleared_at = room.clock
		field.sounds.play("gate")
		for player in field.heroes:
			if player.fallen:
				player.rise()
		announce("O GUARDIÃO CAIU" if room.boss_room else "SALA CONCLUÍDA · O PORTÃO SE ABRIU", 3.0)
		if room.boss_room:
			change_music("crypt")


func near_chest() -> bool:
	return room.chest.near(hero.position)


func open_chest(player: Node2D) -> void:
	if player.fallen or not room.chest.near(player.position):
		return
	if not room.chest.open() and room.chest.state == "locked":
		announce("TRANCADO ATÉ VENCER TODOS", 1.4)


func give_reward(reward: Dictionary, index: int) -> void:
	dungeon.chests[index] = true
	field.sounds.play("chest")
	field.burst(room.chest.position + Vector2(0, -26), 22, Color("#ffd880"))
	var gains := PackedStringArray()
	for player in field.heroes:
		if reward.has("heart"):
			player.max_health += 1
		if reward.has("heart") or reward.has("full"):
			player.health = player.max_health
			if player.fallen:
				player.rise()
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
	announce(" · ".join(gains), 3.0)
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
			if party:
				Online.go("sanctuary")
				return
			await cover(func() -> void: get_tree().change_scene_to_file(SANCTUARY))
		return
	change_mode("leave")
	field.sounds.play("portal", -6.0)
	if party:
		link.broadcast()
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
	announce("O GUARDIÃO DESPERTOU POR COMPLETO", 2.2)
	field.sounds.play("roar")
	field.quake(6.0)
	field.summon("skeleton")
	field.summon("shield")


## Apresentação do chefe, controlada pelo relógio para poder ser pulada.
func boss_scene(delta: float) -> void:
	var before := mode_clock - delta
	field.elapsed += delta
	camera.speed = 4.0
	boss.clock += delta
	boss.refresh()
	for player in field.heroes:
		player.walking = false
		player.refresh()
	if before < 1.0 and mode_clock >= 1.0:
		announce("QUEM OUSA DESPERTAR OS MORTOS?", 1.6)
		field.sounds.play("curse")
	if before < 2.0 and mode_clock >= 2.0:
		boss.enter("wake")
	if before < 2.9 and mode_clock >= 2.9:
		field.sounds.play("roar")
		change_music("boss")
		field.quake(7.0)
		field.burst(boss.position + Vector2(0, -60), 30, Color("#e690ff"))
	if mode_clock >= INTRO_LENGTH:
		end_scene()


func end_scene() -> void:
	if mode != "scene":
		return
	if not sounds.in_room("boss"):
		change_music("boss")
	notice_time = 0.0
	camera.speed = 9.0
	boss.enter("chase")
	change_mode("play")


func party_fell() -> void:
	dungeon.deaths += 1
	field.remove_all(field.orbs)
	# Quem cai volta inteiro, seja tentando de novo ou continuando depois.
	for saved: Dictionary in [checkpoint] + checkpoints.values():
		saved.health = saved.max_health
		saved.potions = maxi(1, saved.potions)
		saved.bombs = maxi(1, saved.bombs)
	chooser.overlay.hide()
	change_mode("fallen")
	field.sounds.play("fall")
	save_progress(true)


func retry() -> void:
	fall_panel.hide()
	for player in field.heroes:
		var saved: Dictionary = checkpoints.get(player.seat, checkpoint) if party else checkpoint
		for key: String in ["max_health", "health", "potions", "bombs"]:
			player.set(key, saved[key])
	# Sala já vencida continua vencida, com o baú como estava.
	if dungeon.rooms[dungeon.current] != CLEARED:
		dungeon.set_room(dungeon.current, DungeonState.Room.UNVISITED)
	open_room(dungeon.current, "south")


func finish_phase() -> void:
	save_progress(false, true)
	if party:
		Online.settle("sanctuary")
		Online.tell("ending")
	show_ending()


func show_ending() -> void:
	change_mode("ending")
	if party:
		bank_hero()
		chooser.overlay.hide()
		if pause_menu.visible:
			toggle_pause()
	sounds.enter_room(true)
	var story := Story.new(Story.ENDING, sounds)
	add_child(story)
	await story.finished
	hud.results = true


func show_notice(value: String, duration: float) -> void:
	notice = value
	notice_time = duration


## Aviso para o grupo inteiro.
func announce(value: String, duration: float) -> void:
	field.note(&"notice", [value, duration])
	show_notice(value, duration)


func change_music(song: Variant) -> void:
	field.note(&"music", [song])
	sounds.enter_room(song)


# --- Partida em grupo -------------------------------------------------------

func guest_step(delta: float) -> void:
	if not mode in ["ending", "gone"] and not opening:
		link.follow(delta)
	if room:
		if mode == "play":
			offer_subclass()
		fall_panel.visible = mode == "fallen" and mode_clock > 1.2 and not pause_menu.visible
		look_around(delta)


## O anfitrião abriu uma sala: fecha o círculo, monta a mesma sala e abre de novo.
func guest_room(data: Dictionary) -> void:
	if opening:
		queued_room = data
		return
	opening = true
	if room:
		bank_hero()
		await cover(load_guest_room.bind(data))
	else:
		load_guest_room(data)
	opening = false
	if not queued_room.is_empty():
		data = queued_room
		queued_room = {}
		guest_room(data)


func load_guest_room(data: Dictionary) -> void:
	dungeon = DungeonState.new(data.dungeon.seed)
	dungeon.restore(data.dungeon)
	build_room(dungeon.current, data.side)
	room.arrange(dungeon.rooms[dungeon.current], dungeon.chests[dungeon.current])
	for player in field.heroes:
		player.settle(gate_start(data.side))
	link.enter_visit(data.visit)
	mode = "enter"
	mode_clock = 0.0
	show_room()
	if data.state == DungeonState.Room.COMBAT:
		guest_state(data.state)


func guest_mode(next: String) -> void:
	mode = next
	if next == "scene":
		camera.speed = 4.0
	else:
		camera.speed = 9.0
	if next == "fallen":
		chooser.overlay.hide()
		bank_hero()


func guest_state(next: int) -> void:
	var cleared := next == CLEARED
	room.state = next
	dungeon.set_room(dungeon.current, next)
	room.entry_gate.set_open(cleared)
	room.exit_gate.set_open(cleared)
	if cleared:
		cleared_at = room.clock
		bank_hero()


func name_subclass(player: Node2D, id: String) -> void:
	player.take_subclass(id)
	field.burst(player.position + Vector2(0, -14), 40, Color("#ffd880"))
	field.sounds.play("holy")
	var title := Classes.title(player.class_id, id).to_upper()
	announce("%s AGORA É %s" % [player.title.to_upper() if party else "VOCÊ", title], 3.0)


## O grupo mudou de lugar.
func travel(place: String) -> void:
	if mode == "gone":
		return
	bank_hero()
	mode = "gone"
	var scene := SANCTUARY if place == "sanctuary" else scene_file_path
	await cover(func() -> void: get_tree().change_scene_to_file(scene))


func connection_ended(reason: String) -> void:
	bank_hero()
	Profile.last_notice = reason
	get_tree().change_scene_to_file(MAIN_MENU)


## Sai da partida. Se for o anfitrião, ela acaba para todos.
func quit_party() -> void:
	if save_progress(false) != OK:
		pause_panel.status.text = "Falha ao salvar. Tente novamente."
		return
	Online.leave()
	get_tree().change_scene_to_file(MAIN_MENU)


func bring_back() -> void:
	save_progress(false)
	Online.go("sanctuary")


# --- Menus ------------------------------------------------------------------

func build_pause() -> void:
	add_child(pause_panel)
	pause_panel.build(sounds)
	pause_panel.add_button("Retomar", toggle_pause)
	chooser_button = pause_panel.add_button("Escolher subclasse", choose_from_pause)
	pause_panel.add_volumes()
	if party:
		if not guest:
			pause_panel.add_button("Levar o grupo ao santuário", bring_back)
		pause_panel.add_button("Sair da partida" if guest else "Encerrar a partida", quit_party)
	else:
		pause_panel.add_button("Voltar ao santuário", leave_to.bind(SANCTUARY, false))
		pause_panel.add_button("Salvar e sair", leave_to.bind(MAIN_MENU, true))
	pause_panel.fit()
	pause_menu = pause_panel.overlay


func toggle_pause() -> void:
	chooser_button.visible = hero.can_choose()
	if pause_panel.toggle():
		pause_panel.status.text = "%s · %s nv %d" % [room.code, Classes.title(hero.class_id, hero.subclass), hero.level]
		if party:
			var ping := Online.ping()
			pause_panel.status.text += "\nO jogo continua para o grupo" + (" · %d ms" % ping if ping >= 0 else "")
		pause_panel.fit()


func choose_from_pause() -> void:
	toggle_pause()
	chooser.open()


func build_chooser() -> void:
	add_child(chooser)
	chooser.build(hero.class_id)
	chooser.chosen.connect(func(id: String) -> void:
		if guest:
			Online.ask("subclass", id)
			return
		name_subclass(hero, id)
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
	var options := [["Tentar de novo", retry], ["Voltar ao santuário", leave_to.bind(SANCTUARY, false)]]
	if guest:
		options = [["Sair da partida", quit_party]]
	elif party:
		options[1][1] = bring_back
	for entry: Array in options:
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
