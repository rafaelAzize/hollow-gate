extends CanvasLayer
## Transição entre cenas. Vive na raiz para sobreviver à troca.

const WIPE := preload("res://scripts/portal_wipe.gdshader")
const OPEN := 600.0
## Se a troca de cena for interrompida, a tela não fica presa no escuro.
const RESCUE := 1.5

var circle := ShaderMaterial.new()
var opened := false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	circle.shader = WIPE
	circle.set_shader_parameter("radius", OPEN)
	var cover := ColorRect.new()
	cover.size = Vector2(512, 288)
	cover.material = circle
	add_child(cover)


func close(center: Vector2, duration: float) -> void:
	await sweep(center, 420.0, -45.0, duration)
	get_tree().create_timer(RESCUE).timeout.connect(rescue)


func rescue() -> void:
	if not opened:
		open(Vector2(256, 144), 0.3)


func open(center: Vector2, duration: float) -> void:
	opened = true
	await sweep(center, -45.0, 420.0, duration)
	queue_free()


func sweep(center: Vector2, from: float, to: float, duration: float) -> void:
	circle.set_shader_parameter("center", center)
	circle.set_shader_parameter("radius", from)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(circle, "shader_parameter/radius", to, duration)
	await tween.finished
