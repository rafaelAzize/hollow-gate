extends StaticBody2D
## Pilar com runa luminosa. Protege de tiros e pode ser quebrado pelo chefe.

const SHEET := preload("res://assets/sprites/crypt/pillar.png")
const SHOT_LAYER := 2

var broken := false
var clock := 0.0

@onready var rune: PointLight2D = $Rune


func _ready() -> void:
	clock = position.x * 0.1


func _process(delta: float) -> void:
	if not broken and not Profile.reduced_motion:
		clock += delta
		rune.energy = 0.75 + 0.2 * sin(clock * 2.0)


## Quebrado ainda bloqueia o caminho, mas não segura mais tiros.
func shatter() -> void:
	broken = true
	collision_layer &= ~SHOT_LAYER
	rune.hide()
	$Skin.region_rect.position.x = 34


func footprint() -> Rect2:
	return Rect2(position + Vector2(-15, -16), Vector2(30, 16))
