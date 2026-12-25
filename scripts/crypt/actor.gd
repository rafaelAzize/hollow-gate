extends CharacterBody2D
## Base de heróis e criaturas: corpo físico, desenho alinhado ao pixel e empurrão.

const Fx := preload("res://scripts/hero_fx.gd")

## Serviços de combate da sala; atores não conhecem o resto do jogo.
var field: Node2D
var radius := 8.0
var push := Vector2.ZERO
var skin := Node2D.new()
var point: Vector2:
	get:
		return position
	set(value):
		position = value


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	# Sem sombra nem escurecimento: quem luta precisa ser sempre legível.
	var clear := CanvasItemMaterial.new()
	clear.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	skin.material = clear
	skin.draw.connect(paint)
	add_child(skin)


func paint() -> void:
	pass


func refresh() -> void:
	skin.position = position.round() - position
	skin.queue_redraw()


## Move com física e devolve quanto andou de verdade.
func travel(speed: Vector2) -> float:
	var before := position
	velocity = speed
	move_and_slide()
	return before.distance_to(position)
