extends Node
## Traduz teclado, mouse e controle em intenções para um herói.

const Gate := preload("res://scripts/hollow_gate.gd")
const KEYS := {KEY_J: &"attack", KEY_SPACE: &"dash", KEY_Z: &"potion", KEY_Q: &"potion",
	KEY_X: &"bomb", KEY_C: &"special", KEY_K: &"special", KEY_E: &"interact"}
const BUTTONS := {JOY_BUTTON_X: &"attack", JOY_BUTTON_A: &"dash", JOY_BUTTON_B: &"potion",
	JOY_BUTTON_LEFT_SHOULDER: &"bomb", JOY_BUTTON_RIGHT_SHOULDER: &"special", JOY_BUTTON_Y: &"interact"}
const MOUSE := {MOUSE_BUTTON_LEFT: &"attack", MOUSE_BUTTON_RIGHT: &"special"}


func action_of(event: InputEvent) -> StringName:
	if event is InputEventKey and event.pressed and not event.echo:
		return KEYS.get(event.physical_keycode, &"")
	if event is InputEventJoypadButton and event.pressed:
		return BUTTONS.get(event.button_index, &"")
	if event is InputEventMouseButton and event.pressed:
		return MOUSE.get(event.button_index, &"")
	return &""


func direction() -> Vector2:
	var wish := Vector2(
		int(held(KEY_D, KEY_RIGHT)) - int(held(KEY_A, KEY_LEFT)),
		int(held(KEY_S, KEY_DOWN)) - int(held(KEY_W, KEY_UP)))
	return (wish + Gate.stick_direction()).normalized()


func held(letter: Key, arrow: Key) -> bool:
	return Input.is_physical_key_pressed(letter) or Input.is_physical_key_pressed(arrow)
