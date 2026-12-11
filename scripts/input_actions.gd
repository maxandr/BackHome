class_name InputActions
extends RefCounted
## Input Map action names shared by the scenes (ADR 0002) and the movement vector read from them.
## Bindings live in project.godot [input]; gameplay code never names keys.

const MOVE_LEFT := &"move_left"
const MOVE_RIGHT := &"move_right"
const MOVE_UP := &"move_up"
const MOVE_DOWN := &"move_down"
const RESTART := &"restart"
const SHED_LAYER := &"shed_layer"
const DASH := &"dash"
const EMOTION_NEUTRAL := &"emotion_neutral"
const EMOTION_FEAR := &"emotion_fear"
const EMOTION_JOY := &"emotion_joy"
const EMOTION_ANGER := &"emotion_anger"
const MAP_1 := &"map_1"
const MAP_2 := &"map_2"
const MAP_3 := &"map_3"
const MAP_4 := &"map_4"
const MAP_5 := &"map_5"
const TOGGLE_GLOW_TUNER := &"toggle_glow_tuner"
const TIME_SCALE_UP := &"time_scale_up"
const TIME_SCALE_DOWN := &"time_scale_down"
const TIME_SCALE_RESET := &"time_scale_reset"
const ZOOM_IN := &"zoom_in"
const ZOOM_OUT := &"zoom_out"
const ZOOM_RESET := &"zoom_reset"
const TOGGLE_CHEATS := &"toggle_cheats"
const CHEAT_NO_FIRE := &"cheat_no_fire"


## Length is capped at 1, so diagonals are not faster; analog sticks give partial speed.
static func move_vector() -> Vector2:
	return Input.get_vector(MOVE_LEFT, MOVE_RIGHT, MOVE_UP, MOVE_DOWN)


## The first binding of `action` as shown to the player ("F2"), for hotkey hints; empty when it has none.
static func binding_text(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		var key := event as InputEventKey
		if key != null and key.physical_keycode != KEY_NONE:
			return key.as_text_physical_keycode()
		return event.as_text()
	return ""
