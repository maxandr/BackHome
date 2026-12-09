# Architecture

## Modules

The game is driven by one script, [neon_arena.gd](../scripts/neon_arena.gd), attached to the root `Node2D` of
[2dScene.tscn](../2dScene.tscn) (the main scene). The scene file holds no gameplay nodes
([ADR 0001](Decisions/0001-code-drawn-single-script-arena.md)). The script is split into sections by comment
headers: constants, data classes, state, setup, `--- Player ---`, `--- Enemies ---`, `--- Bullets & effects ---`,
`--- Drawing ---`. Update functions change state only; drawing functions read state only.

Enemy types live in their own scripts under `scripts/`: [dart.gd](../scripts/dart.gd) is the first extracted
script ([ADR 0003](Decisions/0003-enemies-in-own-scripts.md)). The player is the data class `Player` in
[player.gd](../scripts/player.gd). When another system outgrows the root file it moves
the same way (a `class_name` data class or a helper `RefCounted`), and the root script keeps the frame flow.
Dependencies point one way: systems never call back into the root script's drawing or HUD code.

## Maps

- Maps: the arena ([2dScene.tscn](../2dScene.tscn), main scene) and the [emotion lab](#emotion-lab)
  ([emotion_lab.tscn](../emotion_lab.tscn)). Each is a scene with one root script that builds everything itself.
- The `MapSwitcher` autoload ([map_switcher.gd](../scripts/map_switcher.gd)) switches maps on the `map_*` actions
  (numpad 1 — arena, numpad 2 — emotion lab) with `change_scene_to_file`; a switch reloads the map from scratch
  ([ADR 0004](Decisions/0004-map-switcher-autoload.md)). A new map is an entry in `MAPS` plus an Input Map action.

## Frame flow

- `_ready()` sets the clear color, creates the helper nodes (background, glow layer, HUD) and calls `_reset()`.
- `_process(delta)` each frame:
  1. advances `_time`;
  2. `_update_player` (`Player.update` always runs so the invulnerability timer decays; aiming and firing only
     while alive), then `_update_spawning` while alive;
  3. `Dart.update` for every dart, `_update_bullets`;
  4. `_check_bullet_hits`, `_remove_spent_bullets`, then `_check_player_hits` (skipped unless `can_be_hit()`);
  5. `_update_effects`, `_remove_dead_darts` (darts are only marked `dead` during the frame and removed here);
  6. decays screen shake and offsets the root `position` by it, updates the score label;
  7. queues a redraw of the root, `_glow` and `_bg`.
- Game state is held in `_`-prefixed members of the root script. `_reset()` re-initialises all of it; a restart
  is `_reset()` and nothing else, so every new piece of state must be reset there.
- After game over (`not _player.is_alive()`, i.e. zero lives) the world keeps simulating (darts, effects) but the player does not move,
  shoot or take hits; `_unhandled_input` restarts on the `restart` action (R, Enter, Space, left click,
  gamepad A / Start; [ADR 0002](Decisions/0002-input-map-actions.md)).

## Player

- `Player` ([player.gd](../scripts/player.gd), `class_name`, `RefCounted`) is a data class like `Dart`: it holds
  `pos`, `lives`, `invuln`, `fire_timer` and the tuning `const`s (`COLOR`, `RADIUS`, `RING_WIDTH`, `SPEED`,
  `MAX_LIVES`, `INVULN_TIME`, `FIRE_INTERVAL`, ...). It knows nothing about the root script, input, the viewport or
  enemies: the root passes in the move direction, the bounds and whether there is a target.
- Contract: `_init(start)`, `update(delta, move_dir, bounds)`, `tick_fire(delta, has_target) -> bool` (true when a
  shot is due), `muzzle_pos(aim_dir)`, `take_hit() -> bool` (true if it took the last life), `is_alive()`,
  `can_be_hit()`, `draw(ci)`.
- Movement: the root reads the `move_*` actions (WASD, arrows, gamepad D-pad / left stick; `Input.get_vector`, so a
  stick gives partial speed) through `InputActions.move_vector()` ([input_actions.gd](../scripts/input_actions.gd))
  and passes them to `Player.update`, which moves at up to `SPEED` and clamps the ring to the passed bounds
  (the viewport in the arena).
- Auto-fire: the root picks the nearest on-screen dart (`_find_target`) and leads it by the bullet's travel time
  (`_predict_position`); `tick_fire` decides when to shoot (every `FIRE_INTERVAL`, carrying the remainder so the rate
  does not depend on the frame rate) and `_fire_bullet` spawns the bullet at `muzzle_pos`.
- Lives: `MAX_LIVES`. Touching a dart (`Dart.overlaps_circle`) costs a life, kills that dart (no score) and gives
  `INVULN_TIME` of invulnerability (the ring blinks at `BLINK_RATE`). At zero lives `_game_over()` shows the score.
- Look: a plain ring (`draw_arc`, `RADIUS`, `RING_WIDTH`) with no glow halo.

## Emotion lab

A separate scene, [emotion_lab.tscn](../emotion_lab.tscn) with [emotion_lab.gd](../scripts/emotion_lab.gd), not the
main scene: only the player ring on a plain background, no enemies, HUD or decorations.

- The ring is a `Player` (movement only, bounded by `MAP_SIZE`); a `Camera2D` with `CAMERA_ZOOM` follows it. The
  ring is zoomed in by the camera, never scaled: it keeps `Player.RADIUS` and `Player.RING_WIDTH`.
- Emotions are `RingMood` presets ([ring_mood.gd](../scripts/ring_mood.gd)): `NEUTRAL` (the plain ring in
  `Player.COLOR`, no motion), `FEAR` (pale blue, shrunk, uneven fine shiver on high harmonics, flinches and shake, no
  regular waves), `JOY` (yellow, round, hopping with squash on landing and stretch in the air), `ANGER` (red, five
  rotating spikes, heartbeat pulse).
  A mood is data: `radius_offset(angle, t)` gives the outline's radius change (waves, shiver, pulse, squash),
  `center_offset(t)` the hop and shake.
  A new emotion is a new preset dictionary, not new code.
- `_unhandled_input` switches mood on `emotion_neutral` / `emotion_fear` / `emotion_joy` / `emotion_anger`
  (1 / 2 / 3 / 4); the old and new moods are cross-faded over `MOOD_BLEND_TIME`. Starts neutral.
- `_update_ring` samples `RING_POINTS` radii each frame; `_draw` draws the ring as a band of quads along the radius
  (`draw_colored_polygon`), because `draw_polyline` leaves joint artifacts on sharp waves.

## Enemies

- `Dart` ([dart.gd](../scripts/dart.gd), `class_name`, `RefCounted`) is an arrowhead enemy: a data class that
  updates, collides and draws itself. It knows nothing about the root script, nodes or the viewport.
- Contract (the names a future enemy type should share): `_init(start, start_heading, speed_bonus)`,
  `update(delta, player_pos)`, `velocity()`, `overlaps_circle(center, radius)`, `hits_segment(from, to, radius)`,
  `take_hit() -> bool` (true if it killed), `kill()`, `outline_points()`, `draw(ci)`, `draw_glow(ci)`, plus the
  state `pos` and `dead` and `Dart.COLOR`. Tuning (size, hit radius, HP, speed ranges, colors) is `const`s in
  dart.gd.
- Spawning (`_update_spawning`, `_spawn_dart`; `SPAWN_*` consts): the cap grows from 3 by one every 15 s up to 10;
  the interval shrinks from 2.4 s to 0.7 s. Darts enter from a random screen edge heading to the centre; the speed
  bonus grows with `_time`.
- Steering (`Dart.update`): the heading turns at `turn_rate` toward a point orbiting the player; the orbit radius
  pulses (`DIVE_*`), so darts periodically dive in.
- HP and hits: a dart has `MAX_HP` (3). `take_hit()` only changes state (HP, flash, `dead`); the root reacts in
  `_on_dart_hit` (score 10, sparks) and `_on_dart_killed` (100 points if killed by the player, shake, burst along
  `outline_points()`, ring). Touching the player kills a dart without score. Collision functions only detect and
  call these event functions.
- Bullet hits are swept: `hits_segment(prev_pos, pos, BULLET_RADIUS)` tests the segment a bullet travelled this
  frame, so fast bullets do not tunnel through a dart at a low frame rate.

## Bullets and effects

- `Bullet`: position, previous position (`prev_pos`, set before each move, used for the swept hit test), velocity,
  lifetime (`BULLET_LIFE`); removed when expired or off screen by `_remove_spent_bullets`, which runs after the hit
  check so a bullet still hits on its last frame.
- `Particle` (`_burst`) and `Ring` (`_add_ring`) are pure visuals with a lifetime; particles slow down with drag.
- Screen shake: `_shake` is raised by hits and deaths, decays every frame and jitters the root node's position.
- Lists are iterated backwards when elements are removed during the loop.

## Rendering

Everything is drawn with `CanvasItem` draw calls; there are no sprites or textures.

- `_bg` (`z_index = -1`) draws the scrolling grid through `_draw_background`.
- `_glow` (`show_behind_parent`, `CanvasItemMaterial` with additive blend) draws soft halos through `_draw_glow`.
- The root draws the solid shapes in `_draw`: darts, then bullets, particles, rings and the player.
- Entities draw themselves through a passed `CanvasItem`: the root calls `d.draw(self)` in `_draw` and
  `d.draw_glow(_glow)` in `_draw_glow`, so a dart's glow lands on the additive layer; `_player.draw(self)` draws
  the player last.
- The helper nodes' `draw` signals are connected to the root script's functions, so those functions must draw
  through the helper node (`_bg.draw_line`, `g.draw_circle`), not through the root's own `draw_*`.

## HUD

- `_build_hud()` creates a `CanvasLayer` (not affected by screen shake) with the score/lives label and the
  centred game-over label, both styled by `_style_label` with a glow shadow.
- The HUD holds no logic: `_process` writes the score text, `_game_over` and `_reset` set the centre text.
