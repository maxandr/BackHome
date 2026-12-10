# 0002. Input through Input Map actions

## Context
Polling hard-coded keys (`Input.is_physical_key_pressed(KEY_A)`, `event.physical_keycode == KEY_R`) puts the
bindings inside gameplay code, hides them from the project settings, prevents rebinding and gamepad support, and
adds polling code with every hotkey. The same rule was adopted in the previous project for the same reason.

## Decision
- Every key or button the game reacts to is an action in the Input Map (Project Settings > Input Map, stored in
  [project.godot](../../project.godot) `[input]`), e.g. `move_left` / `move_right` / `move_up` / `move_down`,
  `restart`. Keyboard, mouse and gamepad bindings live on the action.
- Presses are handled as events: `_unhandled_input(event)` with `event.is_action_pressed("restart")`. If a press
  must be handled inside the frame's simulation, the handler sets a flag that `_process` consumes.
- Only continuous values may be read every frame: movement through `Input.get_vector(...)`, held buttons through
  `Input.is_action_pressed(...)`.
- Not allowed in gameplay code: `Input.is_key_pressed`, `Input.is_physical_key_pressed`, checks of
  `keycode` / `physical_keycode` / `button_index`, and `Input.is_action_just_pressed` polling in `_process`.

## Consequences
- All bindings are in one place, visible and rebindable; gamepad bindings need no code.
- Input Map actions are edited through the editor (Project Settings), which rewrites `project.godot`.

## Status
Accepted and implemented. Actions: `move_left` / `move_right` / `move_up` / `move_down` (WASD, arrows, gamepad
D-pad and left stick), `restart` (R, Enter, keypad Enter, Space, left click, gamepad A and Start), `shed_layer` (Q, gamepad LB), `dash` (Shift, gamepad RB) and, for the
emotion lab, `emotion_neutral` / `emotion_fear` / `emotion_joy` / `emotion_anger` (1 / 2 / 3 / 4, gamepad
A / X / Y / B), and the map switch
actions `map_1` / `map_2` / `map_3` / `map_4` (numpad 1 / 2 / 3 / 4; [ADR 0004](0004-map-switcher-autoload.md)).
[input_actions.gd](../../scripts/input_actions.gd) (`InputActions`) names them in constants shared by all scenes
and reads the movement vector (`InputActions.move_vector()`).

## Rejected
- Polling `Input.is_action_just_pressed` in `_process`: still per-frame polling in every script.
- Adding actions at runtime through `InputMap.add_action` in code: hides the bindings from the project settings again.
