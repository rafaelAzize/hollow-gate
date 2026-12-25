@tool
extends Marker2D
## Ponto de um bando. Fica vazio por um tempo depois de derrotado.

const LULL := 28.0

## "slime", "wolf", "raider", "brute", "wisp" ou "alpha".
@export var kind := "slime"
@export_range(1, 5) var amount := 2
## Segundos a mais antes de voltar.
@export var extra_rest := 0.0

var rest := 0.0
var pack: Array[Node2D] = []


## Devolve quantos inimigos faltam nascer agora; só nascem fora da tela.
func advance(delta: float, gap: Vector2) -> bool:
	if not pack.is_empty():
		pack = pack.filter(func(foe: Variant) -> bool: return is_instance_valid(foe) and foe.alive)
		if pack.is_empty():
			rest = LULL + extra_rest
		return false
	rest = maxf(0.0, rest - delta)
	return rest == 0.0 and gap.length() < 470.0 and (absf(gap.x) > 285.0 or absf(gap.y) > 185.0)
