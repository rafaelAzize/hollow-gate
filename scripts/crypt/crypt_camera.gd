extends Camera2D
## Segue um alvo com suavidade, em pixels inteiros e dentro dos limites da sala.

const SCREEN := Vector2(512, 288)
const SHAKE := 0.25

var focus := Vector2.ZERO
var speed := 9.0
var smooth := Vector2.ZERO
var shake_time := 0.0
var shake_power := 0.0


func frame_room(size: Vector2) -> void:
	for axis in 2:
		var spare := maxf(0.0, SCREEN[axis] - size[axis]) / 2.0
		if axis == 0:
			limit_left = floori(-spare)
			limit_right = ceili(size.x + spare)
		else:
			limit_top = floori(-spare)
			limit_bottom = ceili(size.y + spare)


func snap_to(at: Vector2) -> void:
	focus = at
	smooth = bounded(at)
	position = smooth.round()
	reset_smoothing()


func bounded(at: Vector2) -> Vector2:
	var half := SCREEN / 2.0
	return at.clamp(Vector2(limit_left, limit_top) + half, Vector2(limit_right, limit_bottom) - half)


func shake(power: float) -> void:
	if not Profile.reduced_motion:
		shake_power = maxf(power, shake_power if shake_time > 0.0 else 0.0)
		shake_time = SHAKE


func advance(delta: float) -> void:
	smooth = smooth.lerp(bounded(focus), 1.0 - exp(-delta * speed))
	position = smooth.round()
	shake_time = maxf(0.0, shake_time - delta)
	var power := shake_power * shake_time / SHAKE
	offset = (Vector2(sin(shake_time * 95.0), cos(shake_time * 71.0) * 0.6) * power).round()
