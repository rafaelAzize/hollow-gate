extends Node2D

const Art := preload("res://scripts/chamber_art.gd")
const Lights := preload("res://scripts/lights.gd")
const MatchAudio := preload("res://scripts/match_audio.gd")
const Wreck := preload("res://scripts/dummy_wreck.gd")
const Pause := preload("res://scripts/pause_panel.gd")
const Story := preload("res://scripts/story.gd")
const Wipe := preload("res://scripts/portal_wipe.gd")
const Fx := preload("res://scripts/hero_fx.gd")
const STRIDE := 23.0
const SHAKE_DURATION := 0.2
const STICK_DEADZONE := 0.3
const MAIN_MENU := "res://scenes/main_menu.tscn"
const WALK_SPEED := 79.0
const DASH_SPEED := 225.0
const PORTAL := Vector2(256, 114)
const SPAWN := Art.SPAWN
const DUMMY := Art.TRAINING_TARGET
const DUMMY_RADIUS := 11.0
const SWING_DURATION := 0.24
const BURST := preload("res://assets/sprites/magic_burst.png")
const BOLT_SPEED := 233.0
const BOLT_RANGE := 56.0
const BURST_DURATION := 0.35
## Altura do peito do boneco, onde o orbe estoura.
const DUMMY_CHEST := Vector2(0, -20)
## Passagem lateral que liga o santuário à câmara de treino.
const PASSAGE_X := 498.0
## Diante da passagem, para quem volta da fronteira.
const PASSAGE_SPAWN := Vector2(478, 180)
## Mesa de armas, onde se treina no modo offline.
const TABLE := Vector2(98, 166)
const DUMMY_SPRITE := preload("res://assets/sprites/dummy.png")
const FIRE := preload("res://assets/sprites/campfire.png")
const FLAME := preload("res://assets/sprites/candle_flame.png")

@onready var art: Art = $Architecture
@onready var lights: Lights = $Lights

var position_on_floor := SPAWN
var facing := Vector2.DOWN
var dash_direction := Vector2.DOWN
var max_energy := 100.0
var energy := 100.0
var dash_cost := 30.0
var walk_speed := WALK_SPEED
var dash_time := 0.0
var swing_time := 0.0
var combo := 0
var leaving := false
var hit_time := 0.0
var elapsed := 0.0
var walking := false
var has_moved := false
var looking_left := false
var sanctuary := true
var dummy_health := 3
var targets := 0
const Hud := preload("res://scripts/hud.gd")
var played_seconds := 0.0
var autosave_timer := 5.0
var packet_timer := 0.0
var bolts: Array[Dictionary] = []
var burst_time := 0.0
## Vida recebida do anfitrião enquanto um orbe ainda voa; -1 = nada pendente.
var pending_health := -1
var sounds := MatchAudio.new()
var stride := 0.0
## Segundos desde que o boneco quebrou.
var break_time := Wreck.SETTLED
var shake_time := 0.0
var shake_power := 0.0
var music_button: Button
var effects_button: Button
var party_casting: Dictionary = {}
## Lugar em que cada colega é desenhado, sempre deslizando até o último recebido.
var party_spots: Dictionary = {}
var class_info: Dictionary
var pause_panel := Pause.new()
var pause_menu: Control
var pause_status: Label


func _ready() -> void:
	class_info = Profile.CLASSES[Profile.active_class]
	# O tremor desloca a cena; a borda que aparece usa o escuro do cenário.
	RenderingServer.set_default_clear_color(Color("#0a0913"))
	max_energy = class_info.energy
	dash_cost = class_info.get("dash_cost", dash_cost)
	walk_speed = WALK_SPEED * float(class_info.get("speed", 1.0))
	energy = max_energy
	var portal_material: ShaderMaterial = $Portal.material
	portal_material.set_shader_parameter("animate", not Profile.reduced_motion)
	if Online.started:
		Online.disconnected.connect(connection_ended)
		Online.target_hit.connect(update_online_target)
		Online.target_mended.connect(mend_dummy)
		Online.travelled.connect(travel)
		dummy_health = Online.target_health
		var seat := Online.roster.keys().find(multiplayer.get_unique_id())
		position_on_floor.x += float(seat) * 16.0 - 16.0
	elif Profile.slot > 0:
		restore_run(Profile.saved_run)
	build_pause_menu()
	sounds.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sounds)
	sounds.enter_room(sanctuary)
	if Profile.slot > 0 and not Online.started and not Profile.saved_run.get("intro", true):
		tell_opening()


## Cutscene de abertura, só na primeira vez de cada partida.
func tell_opening() -> void:
	var story := Story.new(Story.OPENING, sounds)
	add_child(story)
	get_tree().paused = true
	await story.finished
	get_tree().paused = false
	Profile.saved_run["intro"] = true
	save_run()


func restore_run(data: Dictionary) -> void:
	sanctuary = data.get("sanctuary", true)
	art.sanctuary = sanctuary
	art.queue_redraw()
	lights.campfire = sanctuary
	position_on_floor = data.get("position", SPAWN)
	energy = clampf(data.get("energy", max_energy), 0.0, max_energy)
	dummy_health = clampi(data.get("dummy_health", 3), 0, 3)
	targets = maxi(data.get("targets", 0), 0)
	played_seconds = maxf(data.get("seconds", 0.0), 0.0)


func save_run() -> Error:
	if Profile.slot == 0:
		return OK
	return Profile.save_run({"position": position_on_floor, "energy": energy,
		"sanctuary": sanctuary, "dummy_health": dummy_health, "targets": targets,
		"seconds": played_seconds})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		save_run()


func _unhandled_input(event: InputEvent) -> void:
	var button: int = event.button_index if event is InputEventJoypadButton and event.pressed else -1
	if button == JOY_BUTTON_START or (button == JOY_BUTTON_B and pause_menu.visible) or (event is InputEventKey \
			and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if pause_menu.visible or leaving:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				use_portal()
			KEY_SPACE:
				dash()
			KEY_J:
				attack()
	match button:
		JOY_BUTTON_Y:
			use_portal()
		JOY_BUTTON_A:
			dash()
		JOY_BUTTON_X:
			attack()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		attack()


func use_portal() -> void:
	if near_table():
		switch_room()
		return
	if not near_portal():
		return
	if leads_to_crypt() and Online.started:
		Online.call_party()
	elif leads_to_crypt():
		depart(Profile.CRYPT, PORTAL + Vector2(0, -24))
	else:
		switch_room()


func leads_to_crypt() -> bool:
	return sanctuary


## O anfitrião levou o grupo para outro lugar.
func travel(place: String) -> void:
	if place == "crypt" and not leaving:
		depart(Profile.CRYPT, position_on_floor + Vector2(0, -14))


func mend_dummy() -> void:
	pending_health = -1
	dummy_health = Online.target_health
	break_time = Wreck.SETTLED
	queue_redraw()


## No online a passagem continua levando à câmara de treino.
func leads_to_wilds() -> bool:
	return sanctuary and not Online.started


func near_table() -> bool:
	return sanctuary and position_on_floor.distance_to(TABLE) < 30.0


## Sai do santuário para outra cena, com o círculo se fechando em "from".
func depart(scene: String, from: Vector2) -> void:
	leaving = true
	save_run()
	sounds.play("portal")
	if Profile.reduced_motion:
		get_tree().change_scene_to_file(scene)
		return
	var wipe := Wipe.new()
	get_tree().root.add_child(wipe)
	await wipe.close(from, 0.5)
	if not is_inside_tree():
		wipe.queue_free()
		return
	get_tree().change_scene_to_file(scene)
	wipe.open(Vector2(256, 200), 0.5)


func dash() -> void:
	if energy >= dash_cost and dash_time <= 0.0:
		energy -= dash_cost
		dash_direction = facing
		dash_time = 0.12
		sounds.play("dash")


func _physics_process(delta: float) -> void:
	if not Profile.reduced_motion:
		elapsed += delta
	if leaving or (pause_menu.visible and not Online.started):
		queue_redraw()
		return
	played_seconds += delta
	break_time = minf(break_time + delta, Wreck.SETTLED)
	shake_screen(delta)
	if Profile.slot > 0:
		autosave_timer -= delta
		if autosave_timer <= 0.0:
			autosave_timer = 5.0
			pause_status.text = "Progresso salvo." if save_run() == OK else "Falha ao salvar o progresso."
	swing_time = maxf(0.0, swing_time - delta)
	hit_time = maxf(0.0, hit_time - delta)
	watch_party_casts()
	glide_party(delta)
	advance_bolts(delta)
	var direction := Vector2(
		int(pressed(KEY_D, KEY_RIGHT)) - int(pressed(KEY_A, KEY_LEFT)),
		int(pressed(KEY_S, KEY_DOWN)) - int(pressed(KEY_W, KEY_UP))
	)
	direction = (direction + stick_direction()).normalized()
	# No online o jogo segue com o menu aberto, mas o herói fica parado.
	if pause_menu.visible:
		direction = Vector2.ZERO
	walking = not direction.is_zero_approx()
	if walking and dash_time <= 0.0:
		facing = direction
		has_moved = true
		if not is_zero_approx(direction.x):
			looking_left = direction.x < 0.0
	var movement := direction * walk_speed * delta
	if dash_time > 0.0:
		movement = dash_direction * DASH_SPEED * delta
		dash_time = maxf(0.0, dash_time - delta)
	else:
		energy = minf(max_energy, energy + delta * 21.0)
	var before := position_on_floor
	move_if_clear(Vector2(movement.x, 0))
	move_if_clear(Vector2(0, movement.y))
	# Um passo a cada tanto de chão andado; parado na parede não faz barulho.
	if walking and dash_time <= 0.0:
		stride += before.distance_to(position_on_floor)
		if stride >= STRIDE:
			stride = 0.0
			sounds.play("step", -5.0)
	if position_on_floor.x > PASSAGE_X:
		if leads_to_wilds():
			position_on_floor = PASSAGE_SPAWN
			depart(Profile.WILDS, Vector2(490, 160))
			return
		switch_room()
	if Online.started:
		packet_timer -= delta
		if packet_timer <= 0.0:
			packet_timer = 0.06
			Online.send_position(position_on_floor, facing, sanctuary, swing_time > 0.0)
	queue_redraw()


## Analógico esquerdo ou direcional de qualquer controle conectado.
static func stick_direction() -> Vector2:
	var total := Vector2.ZERO
	for pad in Input.get_connected_joypads():
		var stick := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
		if stick.length() > STICK_DEADZONE:
			total += stick
		total.x += int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_RIGHT)) \
			- int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_LEFT))
		total.y += int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN)) \
			- int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP))
	return total


func shake_screen(delta: float) -> void:
	shake_time = maxf(0.0, shake_time - delta)
	var power := shake_power * shake_time / SHAKE_DURATION
	var offset := Vector2(sin(shake_time * 95.0), cos(shake_time * 71.0) * 0.6) * power
	move_view(offset.round())


## Move o mundo, mas mantém a interface parada.
func move_view(offset: Vector2) -> void:
	position = offset
	$HUD.position = -offset


## Tudo que acompanha um acerto no boneco: som, tremor, vibração e a quebra.
func land_hit() -> void:
	var broke := dummy_health <= 0
	hit_time = 0.17
	sounds.strike(dummy_health)
	if broke:
		break_time = Wreck.SETTLED if Profile.reduced_motion else 0.0
	if Profile.reduced_motion:
		return
	shake_time = SHAKE_DURATION
	shake_power = 3.5 if broke else 1.8
	if Profile.using_pad:
		for pad in Input.get_connected_joypads():
			Input.start_joy_vibration(pad, 0.3, 0.7 if broke else 0.35, 0.22 if broke else 0.1)


func pressed(letter: Key, arrow: Key) -> bool:
	return Input.is_physical_key_pressed(letter) or Input.is_physical_key_pressed(arrow)


func move_if_clear(offset: Vector2) -> void:
	var next := position_on_floor + offset
	if not art.can_stand(next):
		return
	if not sanctuary and dummy_health > 0 and next.distance_to(DUMMY) < DUMMY_RADIUS \
			and next.distance_to(DUMMY) < position_on_floor.distance_to(DUMMY):
		return
	position_on_floor = next


func near_portal() -> bool:
	return position_on_floor.distance_to(PORTAL) <= 24.0


func switch_room() -> void:
	sanctuary = not sanctuary
	art.sanctuary = sanctuary
	art.queue_redraw()
	lights.campfire = sanctuary
	position_on_floor = SPAWN
	facing = Vector2.UP
	dash_time = 0.0
	swing_time = 0.0
	hit_time = 0.0
	bolts.clear()
	burst_time = 0.0
	pending_health = -1
	shake_time = 0.0
	break_time = Wreck.SETTLED
	sounds.play("portal")
	sounds.enter_room(sanctuary)
	dummy_health = Online.target_health if Online.started else 3
	save_run()


func attack() -> void:
	if swing_time > 0.0:
		return
	swing_time = SWING_DURATION
	combo = (combo + 1) % 3
	sounds.attack(Profile.active_class)
	if casts_bolts(class_info):
		fire_bolt(position_on_floor, facing, class_info, true)
	if Online.started:
		if not sanctuary:
			Online.strike_target(position_on_floor, facing)
		return
	# O dano do orbe só acontece quando ele chega ao boneco.
	if not casts_bolts(class_info) and hits_dummy(position_on_floor, facing, class_info):
		damage_dummy()


func hits_dummy(point: Vector2, direction: Vector2, appearance: Dictionary) -> bool:
	var target := DUMMY - point
	if sanctuary or dummy_health <= 0 or target.length() >= float(appearance.reach):
		return false
	return target.length() < 5.0 or direction.dot(target.normalized()) > 0.25


func damage_dummy() -> void:
	if dummy_health <= 0:
		return
	dummy_health -= 1
	land_hit()
	if dummy_health == 0:
		targets += 1
	save_run()


func update_online_target(health: int) -> void:
	if bolts.any(func(bolt: Dictionary) -> bool: return bolt.impact):
		pending_health = health
		return
	dummy_health = health
	land_hit()


func casts_bolts(appearance: Dictionary) -> bool:
	return appearance.reach > 30.0


func fire_bolt(point: Vector2, direction: Vector2, appearance: Dictionary, mine: bool) -> void:
	var from := point + Vector2(0, -13) + direction * 8.0
	var impact := hits_dummy(point, direction, appearance)
	var to := DUMMY + DUMMY_CHEST if impact else from + direction * BOLT_RANGE
	# Sempre chega antes do próximo ataque, para um acerto não alcançar o outro.
	var duration := clampf(from.distance_to(to) / BOLT_SPEED, 0.05, SWING_DURATION - 0.02)
	bolts.append({"look": "bolt" if appearance.weapon == "Cajado" else "arrow",
		"from": from, "to": to, "time": 0.0, "duration": duration,
		"impact": impact, "mine": mine})


func advance_bolts(delta: float) -> void:
	burst_time = maxf(0.0, burst_time - delta)
	for index in range(bolts.size() - 1, -1, -1):
		var bolt := bolts[index]
		bolt.time += delta
		if bolt.time < bolt.duration:
			continue
		bolts.remove_at(index)
		if bolt.impact:
			explode_bolt(bolt.mine, bolt.look == "bolt")
	var glare := burst_time / BURST_DURATION
	lights.burst = 0.0 if Profile.reduced_motion else glare


func explode_bolt(mine: bool, magic: bool) -> void:
	if magic:
		burst_time = BURST_DURATION
		sounds.play("burst")
	hit_time = 0.17
	if not Online.started:
		if mine:
			damage_dummy()
	elif pending_health >= 0:
		dummy_health = pending_health
		land_hit()
		pending_health = -1


## Entre um aviso e outro os colegas deslizam, em vez de pular.
func glide_party(delta: float) -> void:
	for id: int in party_spots.keys():
		if not Online.positions.has(id) or Online.positions[id].sanctuary != party_spots[id].sanctuary:
			party_spots.erase(id)
	for id: int in Online.positions:
		var goal: Vector2 = Online.positions[id].point
		if not party_spots.has(id):
			party_spots[id] = {"at": goal, "sanctuary": Online.positions[id].sanctuary, "moved": 1.0}
		var spot: Dictionary = party_spots[id]
		var before: Vector2 = spot.at
		spot.at = goal if before.distance_to(goal) > 60.0 else before.lerp(goal, 1.0 - exp(-delta * 16.0))
		spot.moved = 0.0 if before.distance_to(spot.at) > 0.3 else spot.moved + delta


## Som do ataque dos colegas e, se forem magos, o orbe deles.
func watch_party_casts() -> void:
	for id: int in Online.positions:
		var other: Dictionary = Online.positions[id]
		var started_cast: bool = other.attacking and not party_casting.get(id, false)
		party_casting[id] = other.attacking
		if started_cast and other.sanctuary == sanctuary and Online.roster.has(id):
			var appearance: Dictionary = Profile.CLASSES[Online.roster[id]["class"]]
			sounds.attack(Online.roster[id]["class"], false)
			if casts_bolts(appearance):
				fire_bolt(other.point, other.direction, appearance, false)


func _draw() -> void:
	for candle in Lights.CANDLES:
		draw_candle(candle)
	# Quem está mais ao fundo é desenhado primeiro.
	var hearth_first := position_on_floor.y >= Art.HEARTH.get_center().y
	if sanctuary and hearth_first:
		draw_campfire()
	var dummy_first := position_on_floor.y >= DUMMY.y
	if not sanctuary and dummy_health > 0 and dummy_first:
		draw_dummy()
	var broken := not sanctuary and dummy_health <= 0
	# Os pedaços voam na frente de quem está atrás, mas depois ficam no chão.
	var wreck_first := dummy_first or break_time > Wreck.FLIGHT
	if broken and wreck_first:
		Wreck.draw(self, DUMMY, break_time)
	draw_bolts(true)
	draw_party()
	draw_player()
	if broken and not wreck_first:
		Wreck.draw(self, DUMMY, break_time)
	if not sanctuary and dummy_health > 0 and not dummy_first:
		draw_dummy()
	if sanctuary and not hearth_first:
		draw_campfire()
	draw_bolts(false)
	draw_burst()


## Orbes que sobem a tela passam por trás de quem os lançou.
func draw_bolts(rising: bool) -> void:
	for bolt in bolts:
		var path: Vector2 = bolt.to - bolt.from
		if (path.y < -1.0) != rising:
			continue
		var progress: float = bolt.time / bolt.duration
		Fx.draw_bolt(self, bolt.from + path * progress, path.angle(), bolt.time, bolt.look)


func draw_burst() -> void:
	if burst_time <= 0.0:
		return
	var frame := mini(floori((1.0 - burst_time / BURST_DURATION) * 7.0), 6)
	draw_texture_rect_region(BURST, Rect2(DUMMY + DUMMY_CHEST - Vector2(24, 24), Vector2(48, 48)),
		Rect2(frame * 48, 0, 48, 48))


func draw_party() -> void:
	for id: int in Online.positions:
		var other: Dictionary = Online.positions[id]
		if other.sanctuary != sanctuary or not Online.roster.has(id):
			continue
		var other_id: String = Online.roster[id]["class"]
		var direction: Vector2 = other.direction
		var spot: Dictionary = party_spots.get(id, {"at": other.point, "moved": 1.0})
		var point: Vector2 = spot.at.round()
		var back := direction.y < -0.5
		var cell := Vector2(posmod(floori(elapsed * 4.0), 4), 2 if back else 0)
		if spot.moved < 0.1:
			cell = Vector2(posmod(floori(elapsed * 11.0), 6), 3 if back else 1)
		if other.attacking:
			cell = Fx.body_cell(back, 0.5)
		Fx.draw_shadow(self, point)
		var sheet := Profile.skin_sheet(other_id, Online.roster[id].get("skin", ""))
		Fx.draw_body(self, sheet, point, Fx.side_cell(sheet, cell, direction), Color.WHITE, direction.x < 0.0)
		if other.attacking:
			Fx.draw_swing(self, other_id, point, direction, direction.x < 0.0, 0.5)
		var title := Online.player_name(id)
		var left := roundf(Hud.FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x / 2.0)
		draw_string(Hud.FONT, point + Vector2(1 - left, -44), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#0d0b16"))
		draw_string(Hud.FONT, point + Vector2(-left, -45), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
			Profile.CLASSES[other_id].tint.lightened(0.45))


func draw_candle(candle: Vector3) -> void:
	var frame := posmod(floori(elapsed * 9.0 + candle.x * 1.7), 4)
	var row := 0 if candle.z > 0.0 else 7
	draw_texture_rect_region(FLAME, Rect2(candle.x - 2, candle.y - 6, 5, 7),
		Rect2(frame * 5, row, 5, 7))


func draw_campfire() -> void:
	var frame := posmod(floori(elapsed * 11.0), 8)
	draw_texture_rect_region(FIRE, Rect2(85, 170, 32, 48), Rect2(frame * 32, 0, 32, 48))
	for index in range(7):
		var life := fposmod(elapsed * 0.55 + index * 0.37, 1.0)
		var sway := sin(elapsed * 3.0 + index * 2.1) * (2.0 + life * 5.0)
		var ember := Vector2(101 + (index * 5) % 13 - 6 + sway, 198 - life * 44.0).round()
		draw_rect(Rect2(ember, Vector2.ONE), Color(1.0, 0.62 - life * 0.3, 0.2, 1.0 - life * 0.8))


func draw_player() -> void:
	var point := position_on_floor.round()
	var back := facing.y < -0.5
	var attacking := swing_time > 0.0
	var progress := 1.0 - swing_time / SWING_DURATION
	var id := Profile.active_class
	var sheet := Profile.hero_sheet(id)
	var cell := Vector2(posmod(floori(elapsed * 4.0), 4), 2 if back else 0)
	if attacking:
		cell = Fx.body_cell(back, progress)
	elif walking or dash_time > 0.0:
		cell = Vector2(posmod(floori(elapsed * 11.0), 6), 3 if back else 1)
	cell = Fx.side_cell(sheet, cell, facing)
	Fx.draw_shadow(self, point)
	if attacking and back:
		Fx.draw_swing(self, id, point, facing, looking_left, progress, combo)
	if dash_time > 0.0:
		for step in [2, 1]:
			Fx.draw_body(self, sheet, point - dash_direction * 9.0 * step, cell,
				Color(0.3, 0.85, 1.0, 0.45 - step * 0.13), looking_left)
	Fx.draw_body(self, sheet, point, cell, Color.WHITE, looking_left)
	if attacking and not back:
		Fx.draw_swing(self, id, point, facing, looking_left, progress, combo)


func draw_dummy() -> void:
	var shake := Vector2(roundf(sin(elapsed * 70.0) * 2.0), 0) if hit_time > 0.0 else Vector2.ZERO
	var tint := Color(1.7, 1.5, 1.5) if hit_time > 0.0 else Color.WHITE
	draw_texture(DUMMY_SPRITE, DUMMY + Vector2(-18, -42) + shake, tint)
	for index in range(3):
		var pip := Rect2(DUMMY + Vector2(-10 + index * 7, -49), Vector2(6, 4))
		draw_rect(pip, Color("#0d0b16"))
		draw_rect(pip.grow(-1), Color("#d05cf0") if index < dummy_health else Color("#3a2a4c"))


func build_pause_menu() -> void:
	add_child(pause_panel)
	pause_panel.build(sounds)
	pause_panel.add_button("Retomar", toggle_pause)
	if Profile.slot > 0:
		pause_panel.add_button("Salvar agora", save_from_pause)
	pause_panel.add_volumes()
	pause_panel.add_button("Encerrar a partida" if Online.started and Online.hosting else "Sair da partida" if Online.started \
		else "Voltar ao menu principal", return_to_menu)
	pause_panel.fit()
	pause_menu = pause_panel.overlay
	pause_status = pause_panel.status
	music_button = pause_panel.music_button
	effects_button = pause_panel.effects_button


func toggle_pause() -> void:
	move_view(Vector2.ZERO)
	if pause_panel.toggle():
		var ping := Online.ping()
		var context := "Online" + (" · %d ms" % ping if ping >= 0 else "") if Online.started else "Alvos derrotados · %d" % targets
		var hero_name := Profile.run_title(Profile.saved_run) if Profile.slot > 0 else String(class_info.name)
		pause_status.text = "%s\n%s" % [hero_name, context]
		pause_panel.fit()


func save_from_pause() -> void:
	pause_status.text = "Progresso salvo." if save_run() == OK else "Falha ao salvar o progresso."


func return_to_menu() -> void:
	if save_run() != OK:
		pause_status.text = "Falha ao salvar. Tente novamente."
		return
	Online.leave()
	get_tree().change_scene_to_file(MAIN_MENU)


func connection_ended(reason: String) -> void:
	Profile.last_notice = reason
	return_to_menu()
