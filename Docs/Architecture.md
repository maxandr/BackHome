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

- Maps: the arena ([2dScene.tscn](../2dScene.tscn), main scene), the [emotion lab](#emotion-lab)
  ([emotion_lab.tscn](../emotion_lab.tscn)), the [family walk](#family-walk) cartoon
  ([family_walk.tscn](../family_walk.tscn)) and the [neon tunnel](#neon-tunnel) ([neon_tunnel.tscn](../neon_tunnel.tscn)).
  Each is a scene with one root script that builds everything itself.
- The `MapSwitcher` autoload ([map_switcher.gd](../scripts/map_switcher.gd)) switches maps on the `map_*` actions
  (numpad 1 — arena, numpad 2 — emotion lab, numpad 3 — family walk, numpad 4 — neon tunnel) with `change_scene_to_file`; a switch reloads the map from scratch
  ([ADR 0004](Decisions/0004-map-switcher-autoload.md)). A new map is an entry in `MAPS` plus an Input Map action.
- The `GlowTuner` autoload is on every map: a drawer for the neon glow values ([Rendering](#rendering)).

## Frame flow

- `_ready()` sets the clear color, creates the helper nodes (glow layer with tone mapping, HUD) and calls `_reset()`.
- `_process(delta)` each frame:
  1. advances `_time`;
  2. `_update_player` (`Player.update` always runs so the invulnerability timer decays; aiming and firing only
     while alive), then `_update_spawning` while alive;
  3. `Dart.update` for every dart, `_update_bullets`;
  4. `_check_bullet_hits`, `_remove_spent_bullets`, then `_check_player_hits` (skipped unless `can_be_hit()`);
  5. `_update_effects`, `_remove_dead_darts` (darts are only marked `dead` during the frame and removed here);
  6. decays screen shake and offsets the root `position` by it, updates the score label;
  7. queues a redraw of `_glow`.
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
  `can_be_hit()`, `draw_glow(ci)`.
- Movement: the root reads the `move_*` actions (WASD, arrows, gamepad D-pad / left stick; `Input.get_vector`, so a
  stick gives partial speed) through `InputActions.move_vector()` ([input_actions.gd](../scripts/input_actions.gd))
  and passes them to `Player.update`, which moves at up to `SPEED` and clamps the ring to the passed bounds
  (the viewport in the arena).
- Auto-fire: the root picks the nearest on-screen dart (`_find_target`) and leads it by the bullet's travel time
  (`_predict_position`); `tick_fire` decides when to shoot (every `FIRE_INTERVAL`, carrying the remainder so the rate
  does not depend on the frame rate) and `_fire_bullet` spawns the bullet at `muzzle_pos`.
- Lives: `MAX_LIVES`. Touching a dart (`Dart.overlaps_circle`) costs a life, kills that dart (no score) and gives
  `INVULN_TIME` of invulnerability (the ring blinks at `BLINK_RATE`). At zero lives `_game_over()` shows the score.
- Look: in the arena a ring of neon light only (`draw_glow`, a `NeonLine` halo of a circle of `RADIUS`, style
  `GLOW`). The emotion lab draws its own solid ring of `RING_WIDTH`.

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
  (1 / 2 / 3 / 4); the old and new moods are cross-faded over `MOOD_BLEND_TIME` by a `MoodBlend`
  ([mood_blend.gd](../scripts/mood_blend.gd): blended `radius_offset`, `center_offset` and `color()`, shared with the
  [family walk](#family-walk)). Starts neutral.
- `_update_ring` samples `RING_POINTS` radii each frame; `_draw` draws the ring as a band of quads along the radius
  (`draw_colored_polygon`), because `draw_polyline` leaves joint artifacts on sharp waves.

## Family walk

A wordless neon cartoon, [family_walk.tscn](../family_walk.tscn) with [family_walk.gd](../scripts/family_walk.gd):
no player control, no text, no faces and no pop-up symbols; the story is told only by how the figures move. It
plays for `END_TIME` seconds with a fade in and out, then reloads the scene and plays again; the `restart` action
replays it at once.

- Story: a pink triangle mother and a violet rectangle father walk through a night forest with their child, a
  small cyan circle (the player ring's color) walking between them. The child hears a ball game, stops with a jump
  and a surprise spark and sees three children (square, triangle, circle) passing a ball. It runs up to its mother
  and begs with eager bouncing and hops, glancing at the game; the parents lean toward each other, the father nods,
  then the mother nods to the child. The child turns yellow with joy, jumps in confetti and runs over, the children
  welcome it with a jump and confetti, and they all play while the parents watch, gently bouncing.
- Timeline: `_build_cues` is the whole story as data, a list of `[time, Callable]` sorted by time; `_process` fires
  each cue once when `_time` passes it. A new beat is a new cue. Positions are on the ground line `y = 0`.
- Characters are `ToonActor` data classes ([toon_actor.gd](../scripts/toon_actor.gd)): a faceless outline of any
  shape (`circle`, `triangle`, `rect`, resampled so moods bend straight edges smoothly) that glides
  along the ground toward `target_x` at a steady speed, with no step bob or sway, and `jump()`s. Leaning and nodding are a bend, not a rotation: the base stays
  on the ground and higher points shift toward the facing side (quadratically with height) and drop a little
  (`_bend`). It leans by `LOOK_LEAN` toward what it looks at (gaze `Callable`: `look_at`, `look_at_actor`,
  `look_ahead`); `nod()` bends the top by `NOD_BEND` `NOD_COUNT` times over `NOD_TIME`. The outline moves with a
  `RingMood` through a `MoodBlend` scaled by `mood_scale`, so the ring emotions (joy hops, squash) work on every
  shape; the line color is the mood's color. Body settings (`mood_scale`) come in a dictionary, like `RingMood`
  presets.
- The ball game: the holder throws after `HOLD_TIME` along an arc to another player (`_next_catcher` forces the
  first pass to the child after it joins); throwing and catching make a small jump; the ball rests on the holder's
  head. The children lean toward the ball.
- Camera: a `Camera2D` eases its x toward a focus `Callable` (`_walk_x`: `WALK_LEAD` ahead of the
  walking family so they walk in the left third; `_family_x`, `_reveal_x`, `_play_x`) and its zoom
  toward `_cam_zoom`; cues switch them.
- Rendering: two layers of neon pines (back layer with `BACK_PARALLAX`, mid layer with a gap at `CLEARING`), a
  ground line with grass, stars and a moon that nearly follow the camera, fireflies. Halos go to an additive glow
  layer behind the root, as in the arena. The forest is deliberately dim and thin (low-alpha colors scale the
  halo, a weak `TREE_GLOW`) so the characters are the brightest thing on screen. Trees, characters, the ground and
  the moon (rim and a dimmer crescent) are only their light: there is no solid line, `NeonLine.halo`
  ([neon_line.gd](../scripts/neon_line.gd)) draws one quad per segment that the glow shader lights analytically,
  and the tone mapping turns the core white ([ADR 0005](Decisions/0005-analytic-neon-glow-shader.md)). Each element
  has its own `NeonLine.Style` preset: `TREE_GLOW`, `GROUND_GLOW`, `MOON_GLOW` in the root, `ToonActor.GLOW`. The
  trees' halo shapes (`NeonLine.HaloShape`) are built once and cached. Characters are hollow, so the forest and
  their own glow show through.
  Effects are inner classes of the root: confetti `Particle` and the surprise `Spark`.

## Neon tunnel

An endless flight down a glowing tunnel, [neon_tunnel.tscn](../neon_tunnel.tscn) with
[neon_tunnel.gd](../scripts/neon_tunnel.gd): no enemies, HUD or camera node; the move input only steers the view.

- Pseudo-3D in a 2D scene: points live in tunnel space (x, y across the square cross-section from -1 to 1, z the
  depth ahead of the camera) and `_project` maps them to the screen as `center + (x, y) * focal / z`, then rolls the
  view. Segments are clipped at `Z_NEAR` (`_segment`); nothing is drawn beyond `Z_FAR`.
- Bends: the tunnel's centerline winds (`_centerline`, sums of sine waves `BEND_X` / `BEND_Y`). Points are relative
  to the centerline at their depth; the camera rides the centerline and looks down its tangent, so `_project` shifts
  each point by how far the centerline has bent away from that line of sight by its depth, and the tunnel ahead
  curves off. The view banks into turns by the sideways curvature (`BANK`).
- Flight: `_travel` grows at `SPEED`; the grid's cross rings sit every `RING_STEP` shifted by it, so the grid scrolls
  without moving any data. The long lines (`_rails`: corners and `WALL_LINES` per wall) are drawn as one segment per
  ring gap so their color and fade follow the depth. Solids and sparks move their own z and respawn at `Z_FAR`.
- Solids are wireframes as data (`SOLIDS`: vertices and edge index pairs; cube, square pyramid, tetrahedron,
  octahedron) in the inner data class `Solid`, rotated about a random axis. A new solid is a new `SOLIDS` entry.
- Look: everything is only `NeonLine` light on the glow layer from `NeonLine.add_glow`, styles `GRID_GLOW`,
  `SOLID_GLOW`, `SPARK_GLOW` (tunable in the glow tuner). `_fade` dims with depth; the hue flows with time and depth
  (`_hue_color`); a beat at `PULSE_BPM` brightens the grid and solids.

## Enemies

- `Dart` ([dart.gd](../scripts/dart.gd), `class_name`, `RefCounted`) is an arrowhead enemy: a data class that
  updates, collides and draws itself. It knows nothing about the root script, nodes or the viewport.
- Contract (the names a future enemy type should share): `_init(start, start_heading, speed_bonus)`,
  `update(delta, player_pos)`, `velocity()`, `overlaps_circle(center, radius)`, `hits_segment(from, to, radius)`,
  `take_hit() -> bool` (true if it killed), `kill()`, `outline_points()`, `draw_glow(ci)`, plus the
  state `pos` and `dead` and `Dart.COLOR`. Tuning (size, hit radius, HP, speed ranges, colors) is `const`s in
  dart.gd.
- Look: the same neon style as the family walk, through `NeonLine` ([neon_line.gd](../scripts/neon_line.gd)): hollow,
  only light. The outline (`OUTLINE_GLOW`) is a halo built once in local space (static `_local_halo`, every dart
  has the same rigid shape) and drawn with `draw_set_transform(pos, heading)`; the spine (`SPINE_GLOW`) whitens
  with the hit flash.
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

Everything is drawn with `CanvasItem` draw calls; there are no sprites (the only textures are the 1x1 style data of
`NeonLine.Style`).

- The whole arena is neon light: there are no solid shapes, the root has no `_draw`. `_glow`, created by
  `NeonLine.add_glow` (`show_behind_parent`, additive blend, `NeonLine` halos lit by the neon-integral shader in
  HDR, then a full-screen tone mapping layer; [ADR 0005](Decisions/0005-analytic-neon-glow-shader.md)), draws
  everything through `_draw_glow`: the scrolling grid (`_draw_grid`), darts, bullets (a short segment), particles
  (a streak along their velocity, dimmed by remaining life), rings (a circle, dimmed by remaining life) and the
  player last. The HUD CanvasLayer sits above the tone mapping layer.
- Each element glows with its own `NeonLine.Style` preset (`brightness`, `core`, `reach`, optional `fade` and `width`), a
  `const` next to its other tuning: `GRID_GLOW`, `BULLET_GLOW`, `PARTICLE_GLOW`, `RING_GLOW` in the root,
  `Player.GLOW`, `Dart.OUTLINE_GLOW` / `SPINE_GLOW`.
- Styles come by name from `GlowStyles.style(name, PRESET)` ([glow_styles.gd](../scripts/glow_styles.gd)); values
  saved in `data/glow_styles.cfg` override the const presets. The `GlowTuner` autoload
  ([glow_tuner.gd](../scripts/glow_tuner.gd)) is a drawer on the left (edge tab or F1, action
  `toggle_glow_tuner`, CanvasLayer 100) with live sliders for every registered style and the exposure, and a Save
  button ([ADR 0006](Decisions/0006-in-game-glow-tuner.md)).
- Entities draw themselves through a passed `CanvasItem`: the root calls `d.draw_glow(_glow)` and
  `_player.draw_glow(_glow)`.
- The helper node's `draw` signal is connected to the root script's function, so it must draw through the helper
  node (`g`), not through the root's own `draw_*`.

## HUD

- `_build_hud()` creates a `CanvasLayer` (not affected by screen shake) with the score/lives label and the
  centred game-over label, both styled by `_style_label` with a glow shadow.
- The HUD holds no logic: `_process` writes the score text, `_game_over` and `_reset` set the centre text.
