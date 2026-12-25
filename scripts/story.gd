extends CanvasLayer
## Cutscene ilustrada: quadros com movimento lento e texto digitado.

signal finished

const FONT := preload("res://assets/fonts/hollow_pixel.fnt")
const OPENING := [
	[preload("res://assets/sprites/story/intro1.png"),
		"Há cem anos, o reino de Hollow enterrou seus mortos sob a montanha e selou as portas da cripta."],
	[preload("res://assets/sprites/story/intro2.png"),
		"Mas algo pulsava lá embaixo: um coração oco, faminto por almas. E os mortos voltaram a andar."],
	[preload("res://assets/sprites/story/intro3.png"),
		"O Guardião que jurou proteger o descanso deles foi o primeiro a cair."],
	[preload("res://assets/sprites/story/intro4.png"),
		"Agora o portal se abriu outra vez. E alguém atendeu ao chamado."],
]
const ENDING := [
	[preload("res://assets/sprites/story/end1.png"),
		"O coração se partiu. Uma a uma, as almas presas no Guardião encontraram o caminho para fora."],
	[preload("res://assets/sprites/story/end2.png"),
		"A Cripta Esquecida descansa. Mas, no santuário, o portal continua aceso..."],
]
const LETTERS_PER_SECOND := 38.0
const FADE := 0.35
const ART := Rect2(0, 18, 512, 208)

var panels: Array = OPENING
var sounds: Node
var index := 0
var clock := 0.0
var letters := 0.0
var closing := false
var page := Control.new()


func _init(story: Array = OPENING, audio: Node = null) -> void:
	panels = story
	sounds = audio
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	page.size = Vector2(512, 288)
	page.mouse_filter = Control.MOUSE_FILTER_STOP
	page.draw.connect(draw_page)
	add_child(page)


func _process(delta: float) -> void:
	clock += delta
	var length := caption().length()
	if letters < length:
		var before := floori(letters)
		letters = length if Profile.reduced_motion else minf(letters + delta * LETTERS_PER_SECOND, length)
		if sounds and floori(letters) / 3 != before / 3:
			sounds.play("text")
	page.queue_redraw()


func caption() -> String:
	return panels[index][1]


func _input(event: InputEvent) -> void:
	var pad: int = event.button_index if event is InputEventJoypadButton and event.pressed else -1
	var key: int = event.physical_keycode if event is InputEventKey and event.pressed and not event.echo else -1
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if key == KEY_ESCAPE or pad == JOY_BUTTON_START or pad == JOY_BUTTON_B:
		finish()
	elif click or pad == JOY_BUTTON_A or pad == JOY_BUTTON_X \
			or key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_E]:
		advance()
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		get_viewport().set_input_as_handled()


## O primeiro toque completa o texto; o segundo passa o quadro.
func advance() -> void:
	if closing:
		return
	if letters < caption().length():
		letters = caption().length()
	elif index + 1 < panels.size():
		index += 1
		clock = 0.0
		letters = 0.0
	else:
		finish()


func finish() -> void:
	if closing:
		return
	closing = true
	finished.emit()
	queue_free()


func draw_page() -> void:
	page.draw_rect(Rect2(0, 0, 512, 288), Color("#0a0913"))
	var art: Texture2D = panels[index][0]
	var slack := art.get_width() - ART.size.x
	var drift := 0.5 if Profile.reduced_motion else smoothstep(0.0, 1.0, minf(clock / 9.0, 1.0))
	if index % 2:
		drift = 1.0 - drift
	page.draw_texture_rect_region(art, ART, Rect2(roundf(slack * drift), 0, ART.size.x, ART.size.y))
	if not Profile.reduced_motion:
		for mote in 22:
			var life := fposmod(clock * (0.05 + mote % 5 * 0.012) + mote * 0.37, 1.0)
			var place := Vector2(fposmod(mote * 97.0 + sin(clock * 0.8 + mote) * 9.0, 512.0),
				ART.end.y - life * ART.size.y).round()
			page.draw_rect(Rect2(place, Vector2.ONE * (1 + mote % 2)), Color(0.9, 0.7, 1.0, 0.55 * sin(life * PI)))
	var shade := 0.0 if Profile.reduced_motion else 1.0 - minf(clock / FADE, 1.0)
	page.draw_rect(ART, Color(0.04, 0.035, 0.075, shade))
	page.draw_rect(Rect2(0, ART.position.y - 1, 512, 1), Color("#5a4a80"))
	page.draw_rect(Rect2(0, ART.end.y, 512, 1), Color("#5a4a80"))
	var top := 234.0
	var left := floori(letters)
	for line in break_lines(caption(), 440.0):
		if left <= 0:
			break
		var start := Vector2(256.0 - floorf(width_of(line) / 2.0), top + 10)
		page.draw_string(FONT, start, line.left(left), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#eee2cf"))
		left -= line.length() + 1
		top += 13.0
	var pad := Profile.using_pad
	var hint := "%s  continuar    %s  pular" % ["A" if pad else "ESPAÇO", "START" if pad else "ESC"]
	page.draw_string(FONT, Vector2(504 - width_of(hint), 282), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#8a7bb0"))
	for dot in panels.size():
		page.draw_rect(Rect2(10 + dot * 8, 275, 4, 4), Color("#e6b464") if dot == index else Color("#4a3c6c"))


static func width_of(value: String) -> float:
	return FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x


static func break_lines(value: String, limit: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var line := ""
	for word in value.split(" "):
		var longer := word if line.is_empty() else line + " " + word
		if width_of(longer) > limit:
			lines.append(line)
			line = word
		else:
			line = longer
	lines.append(line)
	return lines
