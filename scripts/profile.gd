extends Node

## Emitido quando o jogador troca entre teclado e controle.
signal device_changed

const Art := preload("res://scripts/chamber_art.gd")
const SAVE_COUNT := 3
const Classes := preload("res://scripts/classes.gd")
const CLASSES := Classes.MAIN
## A primeira skin de cada classe é a padrão. Troque "unlocked" para liberar as outras.
const SKINS := {
	"warrior": [
		{"id": "default", "name": "Andarilho", "unlocked": true,
			"sheet": preload("res://assets/sprites/hero.png")},
		{"id": "crimson", "name": "Sentinela Rubra", "unlocked": false,
			"sheet": preload("res://assets/sprites/hero_crimson.png")},
		{"id": "frost", "name": "Guarda Gélida", "unlocked": false,
			"sheet": preload("res://assets/sprites/hero_frost.png")},
	],
	"mage": [
		{"id": "default", "name": "Arcanista", "unlocked": true,
			"sheet": preload("res://assets/sprites/mage.png")},
		{"id": "solar", "name": "Arquimago Solar", "unlocked": false,
			"sheet": preload("res://assets/sprites/mage_solar.png")},
		{"id": "necro", "name": "Necromante", "unlocked": false,
			"sheet": preload("res://assets/sprites/mage_necro.png")},
	],
	"assassin": [
		{"id": "default", "name": "Sombra", "unlocked": true,
			"sheet": preload("res://assets/sprites/assassin.png")},
		{"id": "spectral", "name": "Lâmina Espectral", "unlocked": false,
			"sheet": preload("res://assets/sprites/assassin_spectral.png")},
		{"id": "viper", "name": "Víbora", "unlocked": false,
			"sheet": preload("res://assets/sprites/assassin_viper.png")},
	],
	"deadeye": [
		{"id": "default", "name": "Patrulheiro", "unlocked": true,
			"sheet": preload("res://assets/sprites/deadeye.png")},
		{"id": "dusk", "name": "Caçador do Crepúsculo", "unlocked": false,
			"sheet": preload("res://assets/sprites/deadeye_dusk.png")},
		{"id": "snow", "name": "Olho da Nevasca", "unlocked": false,
			"sheet": preload("res://assets/sprites/deadeye_snow.png")},
	],
	"templar": [
		{"id": "default", "name": "Cruzado", "unlocked": true,
			"sheet": preload("res://assets/sprites/templar.png")},
		{"id": "sun", "name": "Juiz do Sol", "unlocked": false,
			"sheet": preload("res://assets/sprites/templar_sun.png")},
		{"id": "moon", "name": "Guardião da Lua", "unlocked": false,
			"sheet": preload("res://assets/sprites/templar_moon.png")},
	],
	"berserker": [
		{"id": "default", "name": "Fúria Rubra", "unlocked": true,
			"sheet": preload("res://assets/sprites/berserker.png")},
		{"id": "frost", "name": "Sangue do Norte", "unlocked": false,
			"sheet": preload("res://assets/sprites/berserker_frost.png")},
		{"id": "ash", "name": "Cinza e Brasa", "unlocked": false,
			"sheet": preload("res://assets/sprites/berserker_ash.png")},
	],
}
## Teto da música, para ela ficar atrás dos efeitos.
const MUSIC_CEILING := -6.0
const SETTINGS := "user://settings.cfg"
const SANCTUARY := "res://scenes/hollow_gate.tscn"
const CRYPT := "res://scenes/crypt.tscn"
const WILDS := "res://scenes/wilds.tscn"

var slot := 0
var active_class := "warrior"
var saved_run: Dictionary = {}
var fullscreen := false
var reduced_motion := false
## Volume da música em porcentagem; 0 desliga.
var music_volume := 60
var effects_volume := 80
var last_notice := ""
## Como os outros veem este jogador no modo online.
var player_name := ""
var using_pad := false
## Skin em uso por classe; ausente significa a padrão.
var worn: Dictionary = {}


## Impede que muitos sons ao mesmo tempo distorçam a saída.
func _enter_tree() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, limiter)
	bind_pad("ui_accept", JOY_BUTTON_A)
	bind_pad("ui_cancel", JOY_BUTTON_B)


## As ações de menu do Godot podem vir sem botão de controle.
func bind_pad(action: String, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS) == OK:
		fullscreen = bool(config.get_value("display", "fullscreen", false))
		reduced_motion = bool(config.get_value("display", "reduced_motion", false))
		music_volume = clampi(int(config.get_value("audio", "music", music_volume)), 0, 100)
		effects_volume = clampi(int(config.get_value("audio", "effects", effects_volume)), 0, 100)
		player_name = str(config.get_value("online", "name", "")).left(12)
		for id: String in SKINS:
			wear(id, str(config.get_value("skins", id, "default")))
	apply_settings()


## Observa qual aparelho está em uso, para mostrar os botões certos.
func _input(event: InputEvent) -> void:
	var pad := using_pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	if pad != using_pad:
		using_pad = pad
		device_changed.emit()


func apply_settings() -> void:
	if DisplayServer.get_name() != "headless":
		var mode := Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		if get_window().mode != mode:
			get_window().mode = mode


func save_settings() -> Error:
	apply_settings()
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "reduced_motion", reduced_motion)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "effects", effects_volume)
	config.set_value("online", "name", player_name)
	for id: String in worn:
		config.set_value("skins", id, worn[id])
	return store(config, SETTINGS)


func music_level() -> float:
	if music_volume == 0:
		return -80.0
	return MUSIC_CEILING + linear_to_db(music_volume / 100.0)


## Veste uma skin liberada. Devolve false se estiver bloqueada ou não existir.
func wear(class_id: String, skin_id: String) -> bool:
	for skin: Dictionary in SKINS.get(class_id, []):
		if skin.id == skin_id and skin.unlocked:
			worn[class_id] = skin_id
			return true
	return false


func worn_skin(class_id: String) -> Dictionary:
	for skin: Dictionary in SKINS[class_id]:
		if skin.id == worn.get(class_id, "default") and skin.unlocked:
			return skin
	return SKINS[class_id][0]


func hero_sheet(class_id: String) -> Texture2D:
	return worn_skin(class_id).sheet


## Desenho de uma skin pelo nome, para os heróis de outros jogadores.
func skin_sheet(class_id: String, skin_id: String) -> Texture2D:
	for skin: Dictionary in SKINS[class_id]:
		if skin.id == skin_id and skin.unlocked:
			return skin.sheet
	return SKINS[class_id][0].sheet


func read_slot(index: int) -> Dictionary:
	if index < 1 or index > SAVE_COUNT:
		return {}
	var config := ConfigFile.new()
	if config.load(slot_path(index)) != OK:
		return {}
	var data: Variant = config.get_value("save", "run", {})
	if data is Dictionary and data.get("version") == 1 and CLASSES.has(data.get("class")):
		for part: String in ["crypt", "wilds"]:
			if not data.get(part, {}) is Dictionary:
				data.erase(part)
		for source: Dictionary in [data, data.get("crypt", {})]:
			for key: String in ["seconds", "health", "max_health", "armor"]:
				if source.has(key) and not (source[key] is int or source[key] is float):
					source.erase(key)
		return data
	return {}


func occupied(index: int) -> bool:
	return FileAccess.file_exists(slot_path(index))


func start_offline(index: int, class_id: String) -> Error:
	if index < 1 or index > SAVE_COUNT or occupied(index) or not CLASSES.has(class_id):
		return ERR_INVALID_PARAMETER
	var initial := {"class": class_id, "position": Art.SPAWN, "sanctuary": true,
		"energy": CLASSES[class_id].energy, "dummy_health": 3, "targets": 0, "seconds": 0.0,
		"intro": false}
	var result := write_run(index, initial)
	if result == OK:
		continue_offline(index)
	return result


func continue_offline(index: int) -> bool:
	var data := read_slot(index)
	if data.is_empty():
		return false
	slot = index
	active_class = data["class"]
	saved_run = data
	return true


## Progresso do herói da partida atual: nível, experiência e subclasse.
func hero_progress() -> Dictionary:
	return Classes.clean(active_class, saved_hero(saved_run))


## Mochila salva. Antes dela, poções e bombas ficavam no progresso da Cripta.
func hero_bag() -> Variant:
	return saved_run.get("bag", saved_run.get("crypt"))


## Saves de antes dos níveis recebem o nível de quem venceu as mesmas salas.
func saved_hero(data: Dictionary) -> Variant:
	var crypt: Variant = data.get("crypt")
	if data.has("hero") or not crypt is Dictionary:
		return data.get("hero")
	var rooms: Variant = crypt.get("rooms")
	var cleared: int = rooms.count(2) if rooms is Array else 0
	if crypt.get("done") == true:
		cleared = 5
	return {"level": [1, 3, 5, 7, 10, 12][clampi(cleared, 0, 5)]}


## Nome para mostrar de um save: a híbrida, se já houver, e o nível.
func run_title(data: Dictionary) -> String:
	var progress := Classes.clean(data["class"], saved_hero(data))
	return "%s nv %d" % [Classes.title(data["class"], progress.subclass), progress.level]


## Cena em que a partida salva deve continuar.
func next_scene() -> String:
	var crypt: Dictionary = saved_run.get("crypt", {})
	if crypt.get("inside", false):
		return CRYPT
	return WILDS if saved_run.get("wilds", {}).get("inside", false) else SANCTUARY


func save_run(data: Dictionary) -> Error:
	if slot == 0:
		return ERR_UNCONFIGURED
	data["class"] = active_class
	# Partes que quem salvou não conhece são mantidas.
	for part: String in ["crypt", "intro", "hero", "bag", "wilds"]:
		if saved_run.has(part) and not data.has(part):
			data[part] = saved_run[part]
	var result := write_run(slot, data)
	if result == OK:
		saved_run = data
	return result


## Guarda num save o que o herói dele ganhou no modo online. O resto fica como estava.
func bank(index: int, class_id: String, hero: Dictionary, bag: Dictionary) -> Error:
	var data := read_slot(index)
	if data.get("class") != class_id:
		return ERR_DOES_NOT_EXIST
	data["hero"] = hero
	data["bag"] = bag
	return write_run(index, data)


func write_run(index: int, data: Dictionary) -> Error:
	data["version"] = 1
	var config := ConfigFile.new()
	config.set_value("save", "run", data)
	return store(config, slot_path(index))


func store(config: ConfigFile, path: String) -> Error:
	var temporary := path + ".tmp"
	var result := config.save(temporary)
	if result != OK:
		return result
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(path))


func slot_path(index: int) -> String:
	return "user://traveller_%d.cfg" % index
