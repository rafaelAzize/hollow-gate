extends Node
## Música e efeitos sonoros da partida.

const SANCTUARY := preload("res://assets/audio/sanctuary_theme.wav")
const TRAINING := preload("res://assets/audio/training_theme.wav")
const CRYPT := preload("res://assets/audio/crypt_theme.wav")
const BOSS := preload("res://assets/audio/boss_theme.wav")
const WILDS := preload("res://assets/audio/wilds_theme.wav")
## true é o santuário e false a câmara de treino; a Cripta usa nomes.
const SONGS := {true: SANCTUARY, false: TRAINING, "crypt": CRYPT, "boss": BOSS, "wilds": WILDS}
const EFFECTS := {
	"sword": preload("res://assets/audio/sfx_sword.wav"),
	"daggers": preload("res://assets/audio/sfx_daggers.wav"),
	"magic": preload("res://assets/audio/sfx_magic.wav"),
	"burst": preload("res://assets/audio/sfx_burst.wav"),
	"hit": preload("res://assets/audio/sfx_hit.wav"),
	"break": preload("res://assets/audio/sfx_break.wav"),
	"dash": preload("res://assets/audio/sfx_dash.wav"),
	"portal": preload("res://assets/audio/sfx_portal.wav"),
	"step": preload("res://assets/audio/sfx_step.wav"),
	"pause": preload("res://assets/audio/sfx_pause.wav"),
	"bone": preload("res://assets/audio/sfx_bone.wav"),
	"collapse": preload("res://assets/audio/sfx_collapse.wav"),
	"fade": preload("res://assets/audio/sfx_fade.wav"),
	"curse": preload("res://assets/audio/sfx_curse.wav"),
	"spikes": preload("res://assets/audio/sfx_spikes.wav"),
	"gate": preload("res://assets/audio/sfx_gate.wav"),
	"chest": preload("res://assets/audio/sfx_chest.wav"),
	"hurt": preload("res://assets/audio/sfx_hurt.wav"),
	"heal": preload("res://assets/audio/sfx_heal.wav"),
	"roar": preload("res://assets/audio/sfx_roar.wav"),
	"slam": preload("res://assets/audio/sfx_slam.wav"),
	"special": preload("res://assets/audio/sfx_special.wav"),
	"fall": preload("res://assets/audio/sfx_fall.wav"),
	"bow": preload("res://assets/audio/sfx_bow.wav"),
	"mace": preload("res://assets/audio/sfx_mace.wav"),
	"axes": preload("res://assets/audio/sfx_axes.wav"),
	"thunder": preload("res://assets/audio/sfx_thunder.wav"),
	"holy": preload("res://assets/audio/sfx_holy.wav"),
	"level": preload("res://assets/audio/sfx_level.wav"),
	"coin": preload("res://assets/audio/sfx_coin.wav"),
	"howl": preload("res://assets/audio/sfx_howl.wav"),
	"splat": preload("res://assets/audio/sfx_splat.wav"),
	"pick": preload("res://assets/audio/sfx_pick.wav"),
	"reap": preload("res://assets/audio/sfx_reap.wav"),
	"text": preload("res://assets/audio/sfx_text.wav"),
}
const WEAPONS := {"warrior": "sword", "mage": "magic", "assassin": "daggers",
	"deadeye": "bow", "templar": "mace", "berserker": "axes"}
## Os colegas soam mais baixo, para o seu ataque se destacar.
const MATE_LEVEL := -9.0
const PAUSED_LEVEL := -12.0
const SILENCE := -60.0

var tracks: Dictionary = {}
var voices: Dictionary = {}
## Chave da faixa atual em SONGS.
var place: Variant = true
var paused := false
var blend: Tween


func _ready() -> void:
	for key: Variant in SONGS:
		var song: AudioStreamWAV = SONGS[key]
		song.loop_mode = AudioStreamWAV.LOOP_FORWARD
		song.loop_begin = 0
		song.loop_end = roundi(song.get_length() * song.mix_rate)
		var player := AudioStreamPlayer.new()
		player.stream = song
		player.volume_db = SILENCE
		add_child(player)
		tracks[key] = player
	for id: String in EFFECTS:
		var voice := AudioStreamPlayer.new()
		voice.stream = EFFECTS[id]
		voice.max_polyphony = 4
		add_child(voice)
		voices[id] = voice


func enter_room(next: Variant) -> void:
	place = next
	if not tracks[place].playing:
		tracks[place].play()
	blend_music(0.8)


func in_room(key: Variant) -> bool:
	return typeof(place) == typeof(key) and place == key


func set_paused(value: bool) -> void:
	paused = value
	blend_music(0.2)


## Sobe a faixa da sala atual e desce as outras.
func blend_music(duration: float) -> void:
	if blend:
		blend.kill()
	blend = create_tween().set_parallel()
	var level: float = maxf(Profile.music_level() + (PAUSED_LEVEL if paused else 0.0), SILENCE)
	for key: Variant in tracks:
		if in_room(key):
			blend.tween_property(tracks[key], "volume_db", level, duration)
		elif tracks[key].playing:
			blend.tween_property(tracks[key], "volume_db", SILENCE, duration)
	blend.chain().tween_callback(stop_others)


func stop_others() -> void:
	for key: Variant in tracks:
		if not in_room(key):
			tracks[key].stop()


func play(id: String, offset := 0.0) -> void:
	if Profile.effects_volume == 0:
		return
	var voice: AudioStreamPlayer = voices[id]
	voice.volume_db = linear_to_db(Profile.effects_volume / 100.0) + offset
	# Uma pequena variação evita que ataques seguidos soem idênticos.
	voice.pitch_scale = randf_range(0.94, 1.06)
	voice.play()


func attack(class_id: String, mine := true) -> void:
	play(WEAPONS[class_id], 0.0 if mine else MATE_LEVEL)


func strike(remaining_health: int) -> void:
	play("hit" if remaining_health > 0 else "break")
