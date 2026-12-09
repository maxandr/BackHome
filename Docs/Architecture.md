# Architecture

## Modules

The whole game is one script, [neon_arena.gd](../scripts/neon_arena.gd), attached to the root `Node2D` of
[2dScene.tscn](../2dScene.tscn) (the main scene). The scene file holds no gameplay nodes
([ADR 0001](Decisions/0001-code-drawn-single-script-arena.md)). The script is split into sections by comment
headers: constants, data classes, state, setup, `--- Player ---`, `--- Snakes ---`, `--- Bullets & effects ---`,
`--- Drawing ---`. Update functions change state only; drawing functions read state only.

When the script outgrows one file, a system moves into its own script under `scripts/` (a `class_name` data class
or a helper `RefCounted`), and the root script keeps the frame flow. Dependencies point one way: systems never
call back into the root script's drawing or HUD code.

## Frame flow

- `_ready()` sets the clear color, creates the helper nodes (background, glow layer, HUD) and calls `_reset()`.
- `_process(delta)` each frame:
  1. advances `_time` and the invulnerability timer;
  2. while alive: `_update_player`, `_update_spawning`;
  3. `_update_snake` for every snake, `_update_bullets`;
  4. `_check_bullet_hits`, then `_check_player_hits` while alive;
  5. `_update_effects`, `_remove_dead_snakes` (snakes are only marked `dead` during the frame and removed here);
  6. decays screen shake and offsets the root `position` by it, updates the score label;
  7. queues a redraw of the root, `_glow` and `_bg`.
- Game state is held in `_`-prefixed members of the root script. `_reset()` re-initialises all of it; a restart
  is `_reset()` and nothing else, so every new piece of state must be reset there.
- After game over (`_alive == false`) the world keeps simulating (snakes, effects) but the player does not move,
  shoot or take hits; `_unhandled_input` restarts on the `restart` action (R, Enter, Space, left click,
  gamepad A / Start; [ADR 0002](Decisions/0002-input-map-actions.md)).

## Player

- A glowing orb of `PLAYER_RADIUS`, moved at up to `PLAYER_SPEED` by the `move_*` actions (WASD, arrows, gamepad
  D-pad / left stick; `Input.get_vector`, so a stick gives partial speed) and clamped to the viewport.
- Auto-fire: every `FIRE_INTERVAL` it shoots at the nearest snake whose head is on screen (`_find_target`),
  leading the target by the bullet's travel time (`_predict_head`). `_aim_dir` also drives the aim notch.
- Lives: `PLAYER_MAX_LIVES`. Touching any snake segment costs a life, kills that snake (no score) and gives
  `INVULN_TIME` of invulnerability (the orb blinks). At zero lives `_game_over()` shows the score.

## Snakes

- `Snake` is a data class: a chain of `segments` (head first) and steering parameters. Its methods `radius_at`
  (head `HEAD_RADIUS` tapering to `TAIL_RADIUS`) and `move_dir` (heading plus a sine wiggle) use the script's
  constants, so changing those constants changes snakes too.
- Spawning (`_update_spawning`): the cap grows from 3 by one every 15 s up to 10; the interval shrinks from 2.4 s
  to 0.7 s. Snakes enter from a random screen edge heading to the centre; speed and length grow with `_time`.
- Steering (`_update_snake`): the head turns at `turn_rate` toward a point orbiting the player; the orbit radius
  pulses, so snakes periodically dive in. Every other segment trails the previous one at `SEGMENT_SPACING`.
- Damage: a bullet hit scores 10, flashes the snake and pops its tail segment; at `MIN_SEGMENTS` the next hit
  kills it for 100 more.

## Bullets and effects

- `Bullet`: position, velocity, lifetime (`BULLET_LIFE`); removed when expired or off screen.
- `Particle` (`_burst`) and `Ring` (`_add_ring`) are pure visuals with a lifetime; particles slow down with drag.
- Screen shake: `_shake` is raised by hits and deaths, decays every frame and jitters the root node's position.
- Lists are iterated backwards when elements are removed during the loop.

## Rendering

Everything is drawn with `CanvasItem` draw calls; there are no sprites or textures.

- `_bg` (`z_index = -1`) draws the scrolling grid through `_draw_background`.
- `_glow` (`show_behind_parent`, `CanvasItemMaterial` with additive blend) draws soft halos through `_draw_glow`.
- The root draws the solid shapes in `_draw`: snakes tail-first so the head is on top, then bullets, particles,
  rings and the player.
- The helper nodes' `draw` signals are connected to the root script's functions, so those functions must draw
  through the helper node (`_bg.draw_line`, `g.draw_circle`), not through the root's own `draw_*`.

## HUD

- `_build_hud()` creates a `CanvasLayer` (not affected by screen shake) with the score/lives label and the
  centred game-over label, both styled by `_style_label` with a glow shadow.
- The HUD holds no logic: `_process` writes the score text, `_game_over` and `_reset` set the centre text.
