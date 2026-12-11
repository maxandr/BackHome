# Architecture

## Modules

The game is driven by one script, [neon_arena.gd](../scripts/neon_arena.gd), attached to the root `Node3D` of
[2dScene.tscn](../2dScene.tscn) (the main scene). The scene file holds no gameplay nodes
([ADR 0001](Decisions/0001-code-drawn-single-script-arena.md)). The script is split into sections by comment
headers: constants, data classes, state, setup, `--- Player ---`, `--- Enemies ---`, `--- Projectiles & effects ---`,
`--- Drawing ---`. Update functions change state only; drawing functions read state only.

Enemy types live in their own scripts under `scripts/`: the base [enemy.gd](../scripts/enemy.gd) with [dart.gd](../scripts/dart.gd)
and [cube.gd](../scripts/cube.gd) ([ADR 0003](Decisions/0003-enemies-in-own-scripts.md),
[ADR 0008](Decisions/0008-enemy-base-class.md)). The player is the data class `Player` in
[player.gd](../scripts/player.gd). When another system outgrows the root file it moves
the same way (a `class_name` data class or a helper `RefCounted`), and the root script keeps the frame flow.
Dependencies point one way: systems never call back into the root script's drawing or HUD code.

## Maps

- Maps: the arena ([2dScene.tscn](../2dScene.tscn), main scene), the [emotion lab](#emotion-lab)
  ([emotion_lab.tscn](../emotion_lab.tscn)), the [family walk](#family-walk) cartoon
  ([family_walk.tscn](../family_walk.tscn)), the [neon tunnel](#neon-tunnel) ([neon_tunnel.tscn](../neon_tunnel.tscn)) and the
  [ship gallery](#ship-gallery) ([ship_gallery.tscn](../ship_gallery.tscn)).
  Each is a scene with one root script that builds everything itself.
- The `MapSwitcher` autoload ([map_switcher.gd](../scripts/map_switcher.gd)) switches maps on the `map_*` actions
  (numpad 1 — arena, numpad 2 — emotion lab, numpad 3 — family walk, numpad 4 — neon tunnel, numpad 5 — ship gallery) with `change_scene_to_file`; a switch reloads the map from scratch
  ([ADR 0004](Decisions/0004-map-switcher-autoload.md)). A new map is an entry in `MAPS` plus an Input Map action.
- The `GlowStyles` autoload ([glow_styles.gd](../scripts/glow_styles.gd)) is the registry of glow styles and owns the shared tone mapping material; it is the only global state besides the other autoloads (no `static var` in the project). The `GlowTuner` autoload is on every map: a drawer for the neon glow values ([Rendering](#rendering)).
- The `DebugControls` autoload ([debug_controls.gd](../scripts/debug_controls.gd), CanvasLayer 100) is on every map:
  the mouse wheel steps the game speed (`Engine.time_scale`, 0.05–8, actions `time_scale_up` / `time_scale_down`,
  wheel click `time_scale_reset` sets 1); Shift + wheel zooms the view about the screen center (`zoom_in` /
  `zoom_out`, Shift + wheel click `zoom_reset`). Actions are matched exactly, so Shift separates the two. The zoom is
  wrapped around the viewport's `canvas_transform` after the map and its camera set it (`process_priority` 1000), so
  maps need no code for it; CanvasLayer HUDs are not zoomed. Speed and zoom persist across map switches. A readout
  at the top right shows speed, zoom and FPS, highlighted while either is not 1. Tweens that must not slow down
  (the glow tuner's slide) use `set_ignore_time_scale()`.
- The `Cheats` autoload ([cheats.gd](../scripts/cheats.gd), CanvasLayer 100) is on every map: a drawer that slides out from
  the right edge (its tab or F3, action `toggle_cheats`) with a checkbox per cheat and the cheat's hotkey (read from
  the Input Map). Hotkeys work with the drawer closed; the tab is highlighted while any cheat is on. A cheat is an
  entry in `CHEATS` (its `cheat_*` action and a label); the action or the checkbox toggles it and a map asks
  `Cheats.is_on(action)` where it applies. Both drawers (this and the glow tuner) are a `SideDrawer`
  ([side_drawer.gd](../scripts/side_drawer.gd)): the panel, the edge tab and the slide, unaffected by the game speed. States persist across map switches. Cheats: `cheat_no_fire` (F2) — the
  arena skips the player’s targeting and firing (`_update_player`).

## Frame flow

- `_ready()` builds the 3D rendering infrastructure (`_build_world`: HDR viewport, linear `WorldEnvironment`, `ViewCamera3D`, `WorldGlow`, tone mapping layer), the HUD and the `FollowCamera`, and calls `_reset()`.
- `_process(delta)` each frame:
  1. advances `_time` and keeps the walls around the view (`_walls.update`);
  2. `_update_player` (`Player.update` always runs so the invulnerability timer decays; aiming and firing only
     while alive), then `_update_spawning` while alive;
  3. `Enemy.update` for every enemy, `_bounce_enemies_off_walls`, `_update_projectiles` (each projectile moves and its hits are applied);
  4. `_remove_spent_projectiles`, then `_check_player_hits` (skipped unless `can_be_hit()`);
  5. `_update_effects`, `_remove_dead_enemies` (enemies are only marked `dead` during the frame and removed here);
  6. updates the score label (the `FollowCamera` decays its shake in its own `_process`);
  7. rebuilds the glow mesh: `_world_glow.begin()`, `_draw_glow`, `commit()` (draws only read state).
- Game state is held in `_`-prefixed members of the root script. `_reset()` re-initialises all of it; a restart
  is `_reset()` and nothing else, so every new piece of state must be reset there.
- After game over (`not _player.is_alive()`, i.e. zero lives) the world keeps simulating (enemies, effects) but the player does not move,
  shoot or take hits; `_unhandled_input` restarts on the `restart` action (R, Enter, Space, left click,
  gamepad A / Start; [ADR 0002](Decisions/0002-input-map-actions.md)).

## Player

- `Player` ([player.gd](../scripts/player.gd), `class_name`, `RefCounted`) is a data class like `Enemy`: it holds
  `pos`, `lives`, `invuln`, `layers` and the tuning `const`s (`COLOR`, `RADIUS`, `RING_WIDTH`, `SPEED`,
  `SPEED_PER_LAYER`, `MAX_LIVES`, `INVULN_TIME`, `FIRE_INTERVAL`, ...). It knows nothing about the root script, input,
  the viewport or enemies: the root passes in the move direction, the bounds and the aim.
- Contract: `_init(start, gear := [])` (GearLayer presets, innermost first; the emotion lab passes none),
  `update(delta, move_dir, bounds := Rect2(), walls: ArenaWalls = null)` (empty bounds: unbounded; no walls: nothing blocks), `fire(delta, aim_dir, has_target, enemies: Array[Enemy]) -> Array[Projectile]`, `hit_radius()`,
  `speed()`, `pose() -> ShipPose`, `shed() -> GearLayer` (null if none), `take_hit() -> GearLayer` (the broken
  layer, or null when it cost a life), `flash_mood(mood, duration)`, `is_alive()`, `can_be_hit()`, `draw_glow(ci)`.
- Hull: the ship is a real 3D mesh drawn like the cube enemy (`ShipHull`, [ship_hull.gd](../scripts/ship_hull.gd)):
  the heavy cruiser ([heavy_cruiser.obj](../assets/meshes/heavy_cruiser.obj): an axe-head prow, swept wings, a stepped
  deck up to a rear command tower), whose camera-facing feature edges glow through `MeshGlow.draw` (`GLOW`, the
  cube's preset; faces are never drawn). `MESH_TO_SHIP` turns mesh axes into ship-local ones (+x nose, +y starboard,
  +z up), `MESH_SCALE` sizes it, and `ShipPose.world_transform(HOVER_HEIGHT)` places it in the world, so it turns,
  rolls and stretches with the ship; the gear is bolted to the same pose and the player's rings sit at the origin.
  `pose()` returns a `ShipPose`
  ([ship_pose.gd](../scripts/ship_pose.gd)) combining `pos`, the heading (turns toward the move direction at
  `TURN_RATE`, keeps it when standing), the roll (the bank, which follows the turn speed, times `MAX_ROLL`), the
  stretch along the heading at speed (`STRETCH`) and `HULL_SCALE`. `ShipPose.project` rotates a 3D point by roll and
  heading and projects it to the screen with a slight perspective (`PERSPECTIVE`); `shade` dims strokes turned away
  from the camera (underside, the lowered side); the gear's strokes use both. `world_transform(height)` is the same
  rotation as a 3D transform for meshes (the hull). Turning thus shows the ship's sides and underside. The two inner
  rings stay flat and do not turn with it.
- Gear layers: the player starts with the first `START_GEAR` presets (root script; for now 1, wings only) and sheds gear. A `GearLayer` ([gear_layer.gd](../scripts/gear_layer.gd))
  is a ship module that carries a `Weapon` of the preset's `"kind"` (`GearLayer.PRESETS`, innermost first): wings
  (an arrowhead around the core with an exhaust chevron), outer blades swept along the wings' leading edges, and two
  star drones on an
  orbit. A module is data in ship-local px (+x = nose): `strokes` to draw and `muzzles` to fire from. With
  `orbit_radius` 0 it is bolted at `height` units above the hull plane and projected through the `ShipPose` (depth
  shaded like the hull); otherwise `copies` flat drones circle the ship at `orbit_speed` and
  spin on their own (`spin`), unaffected by heading and roll. `muzzle_frames(pose)` gives each muzzle's position and
  firing direction (away along its local position; a muzzle at the center fires along its frame's facing), and
  `tips()` the muzzle points for the drop burst. `Weapon` ([weapon.gd](../scripts/weapon.gd)) is the base (fire timer, `can_fire`,
  `fire`); each kind is a subclass with its own projectile ([ADR 0007](Decisions/0007-weapons-and-projectiles-as-classes.md)):
  - core: `BulletWeapon` ([bullet_weapon.gd](../scripts/bullet_weapon.gd)), plain bullets by pattern (`count`,
    `spread` (TAU = evenly around the circle), `aimed`, parallel `lanes`); the single aimed shot;
  - wings: `LaserWeapon` ([laser_weapon.gd](../scripts/laser_weapon.gd)), scissor lasers from the nose: two beams
    sweep across the aim in opposite directions;
  - outer blades: `MissileWeapon` ([missile_weapon.gd](../scripts/missile_weapon.gd)), a homing missile from each
    blade's root and tip that explodes with an area blast;
  - drones: `ArcWeapon` ([arc_weapon.gd](../scripts/arc_weapon.gd)), chain lightning from each drone through the
    nearest enemies; its `can_fire` needs an enemy within `reach` of a drone, so it fires as soon as one comes in range.
  All weapons fire independently, each on its own timer; a layer fires one volley from every muzzle. A layer that
  fires recoils and flashes (`GearLayer.kick`, set by `on_fired`): hull modules jump back by `RECOIL`, drones jump
  out and swell.
- Trade-off: each layer multiplies the move speed by `SPEED_PER_LAYER`, and the hit radius is the outermost layer's
  `hit_radius` (`RADIUS` with none). A hit breaks the outermost layer (plus `INVULN_TIME`, no life lost); only with no
  layers it costs a life. The `shed_layer` action (Q, gamepad LB) drops the outermost layer on purpose. A dropped or
  broken layer becomes a `DroppedLayer` effect in the root (keeps the `ShipPose` it came off with, drifts
  `DROP_DRIFT` px away and fades over `DROP_LIFE`, with a burst at its muzzles; a break also shakes the screen).
- Character: the inner ring is sampled at `CHARACTER_POINTS` with `RingMood` offsets (scaled by `MOOD_SCALE`) through
  a `MoodBlend`; idle is yellow. The root flashes moods with `flash_mood`: hit -> fear, kill by the player -> joy,
  shed -> anger; the player returns to idle after the duration.
- Dash: the `dash` action (Shift, gamepad RB) calls `Player.dash()` in the arena: a velocity along the hull's
  nose (`forward()`, fixed for the dash) added on top of the normal movement, with a time profile (`_dash_profile`):
  a wind-up of `DASH_WINDUP` s where the speed grows as `(t / DASH_WINDUP)^DASH_WINDUP_POWER` (the acceleration
  itself grows, so the ship barely moves and then snaps), `DASH_SPEED` at the end of it, then a fade by `DASH_DECAY`
  per second. `dash_strength()` is the speed relative to `DASH_SPEED` (times what a wall left of the dash),
  `dash_fading()` is true once the wind-up is over. `DASH_COOLDOWN` lies between dashes; the hull stretches by up to
  `DASH_STRETCH` more while it lasts, and the hull glows up to `DASH_GLOW_BOOST` brighter (times the dash strength).
  A press starts a new trail; the bang waits for the snap: on the frame the wind-up ends
  (`_check_dash_snap`), the root throws exhaust backward in a cone (`DASH_EXHAUST_*`), white sparks all around the
  tail (`DASH_FLASH_*`) and a shock ring (`DASH_RING_*`), and works the camera: a light shake (`SHAKE_DASH`), a kick
  against the dash direction (`DASH_CAMERA_KICK`, `FollowCamera.kick`) and a zoom punch that pulls the view out
  (`DASH_ZOOM_PUNCH`, `FollowCamera.zoom_punch`). From the run-up until the fading dash drops below
  `DASH_TRAIL_MIN_STRENGTH`, the root drops the ship's tail position into a `DashTrail` each frame (with the dash
  strength, so the trail is brightest where the dash began, `DASH_TRAIL_FADE`); every point glows for
  `DASH_TRAIL_LIFE`, so the neon line fades from its far end (a new dash starts a new trail). Every
  `DASH_GHOST_INTERVAL` it also leaves a `DashGhost`, an afterimage of the hull and gear in the ship's pose that fades
  over `DASH_GHOST_LIFE`, and sheds a spark backward.
- Dash ram: while `dash_strength()` is at least `DASH_RAM_MIN_STRENGTH`, `Player.is_ramming()` is true and
  `can_be_hit()` false (enemies cannot hurt the ship). Each frame the root's `_check_dash_rams` sweeps the ship's path
  from its position at the start of the frame (`_ram_from`) to the new one with radius `ram_radius()` (hit radius +
  `DASH_RAM_REACH`), so a fast dash does not skip an enemy; every enemy it touches takes `DASH_RAM_DAMAGE` hp once per
  dash (`_rammed`, cleared on each dash). The damage goes through `_damage_enemy`, shared with projectile hits
  (hit effects, score, kill).
- Movement: the root reads the `move_*` actions (WASD, arrows, gamepad D-pad / left stick; `Input.get_vector`, so a
  stick gives partial speed) through `InputActions.move_vector()` ([input_actions.gd](../scripts/input_actions.gd))
  and passes them to `Player.update`, which moves at up to `SPEED` with inertia (the walk velocity steers toward
  the input at a rate blended from `ACCELERATION` (speeding up along the motion) to `TURN_ACCELERATION` (the
  change points against the motion, e.g. a reversal), and with no input glides to a stop at `FRICTION`, so the ship
  coasts far but turns sharply; the nose follows the input, the stretch the actual speed) and clamps the ring to the passed bounds if
  they have an area (the emotion lab passes its `MAP_SIZE`; the velocity into an edge is dropped). The arena passes none: it has no fixed size or outer
  border, only the [walls](#walls) scattered over it (the player stops at a wall and slides along it; the walk velocity and a dash into a
  wall fade: head-on they stop, glancing they keep the part along the wall), and a `FollowCamera` ([follow_camera.gd](../scripts/follow_camera.gd)) with the arena's `CAMERA_ZOOM` (0.5,
  zoomed out; the debug zoom multiplies on top of it, so x1.00 in the readout is this base view) follows the player, looking ahead
  along its motion (`LEAD_TIME` of the target's velocity, measured from its per-frame displacement, at most
  `LEAD_MAX` screen px, eased by `LEAD_RESPONSE`; the emotion lab gets the same lead); spawning, targeting,
  projectiles and the grid use the visible part of the world, `_view_rect()` (the viewport seen through the canvas
  transform, so it follows the camera and the debug zoom).
- Auto-fire: the root picks the nearest on-screen enemy (`_find_target`) and leads it by the bullet's travel time
  (`BulletWeapon.SPEED`, `_predict_position`); `Player.fire` ticks every weapon (carrying the remainder so the rate
  does not depend on the frame rate) and returns the projectiles due; `_launch` adds each to `_projectiles`, with one
  muzzle burst per volley (at the `leader`'s `muzzle_pos()`).
- Lives: `MAX_LIVES`. Touching an enemy (`Enemy.overlaps_circle` with `hit_radius()`) kills that enemy (no score), gives
  `INVULN_TIME` of invulnerability (the player blinks at `BLINK_RATE`) and breaks a layer, or costs a life with no
  layers. At zero lives `_game_over()` shows the score.
- Look: in the arena only neon light (`draw_glow`): a blue frame ring of `RADIUS` (style `GLOW`), the yellow
  character ring (`CHARACTER_GLOW`) and the gear modules (`GearLayer.GLOW`, a thin sharp core with a short halo
  so neighbouring strokes stay apart). The emotion lab draws its own solid
  ring of `RING_WIDTH`.

## Emotion lab

A separate scene, [emotion_lab.tscn](../emotion_lab.tscn) with [emotion_lab.gd](../scripts/emotion_lab.gd), not the
main scene: only the player ring on a plain background, no enemies, HUD or decorations.

- The ring is a `Player` (movement only, bounded by `MAP_SIZE`); a `FollowCamera` with `CAMERA_ZOOM` follows it. The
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

## Ship gallery

A showroom of candidate ship designs to pick the player ship's look, [ship_gallery.tscn](../ship_gallery.tscn) with
[ship_gallery.gd](../scripts/ship_gallery.gd): labeled top-down neon wireframes (nose up) in a grid, one row per family
(A: Manta flying wings, B: Crescent ring hulls, C: new directions), the base design first and its variations beside
it; each bobs and sways with flickering exhaust. No gameplay, camera node or input besides the map switch.

- Designs are data (`ROWS`, one array of designs per row): `center` strokes as they are, `half` strokes mirrored to port, `engines` exhaust
  points, `ring` where the player's ring (frame and character, with the arena's `player` / `player_character` glow
  styles) sits, strokes keeping clear of it; built once into the inner data class `ShipShape`. A new design is a new
  entry in a `ROWS` row.
- Look: only `NeonLine` light on the glow layer, styles `HULL_GLOW` and `FLAME_GLOW` (tunable in the glow tuner);
  labels are drawn on the root, above the glow layer.

## Enemies

- `Enemy` ([enemy.gd](../scripts/enemy.gd), `class_name`, `RefCounted`) is the base of every enemy
  ([ADR 0008](Decisions/0008-enemy-base-class.md)): a data class that updates, collides and draws itself and knows
  nothing about the root script, nodes or the viewport. It holds `pos`, `hp`, `flash`, `dead`, `heading`, `speed` and the shared
  `overlaps_circle`, `hits_segment`, `take_hit() -> bool` (true if it killed), `kill()`, `velocity()` (heading * speed)
  and `bounce(new_pos, normal)` (reflects the heading off a wall), the hit tests built on `hit_radius()`.
  A subclass overrides the virtual methods: `update(delta, player_pos)`, `hit_radius()`, `color()` (the
  base neon color, used by the root for bursts and the kill ring), `outline_points()` (where
  the kill burst flies from) and `draw_glow(ci)`; its `_init(start, start_heading, speed_bonus)` sets `hp`. Tuning
  (size, hit radius, HP, speed ranges, colors) is `const`s in the subclass's script. The root holds `_enemies:
  Array[Enemy]` and never checks the concrete type.
- `Dart` ([dart.gd](../scripts/dart.gd)) is the arrowhead enemy. Steering (`Dart.update`): the heading turns at
  `turn_rate` toward a point orbiting the player; the orbit radius pulses (`DIVE_*`), so darts periodically dive in.
  `MAX_HP` is 3.
- `Cube` ([cube.gd](../scripts/cube.gd)) is a real mesh with neon edges: slower than a dart (`SPEED_MIN` /
  `SPEED_MAX`), sturdier (`MAX_HP` 5) and in a different color (`COLOR`, lime). It flies straight at the player: the
  heading turns toward the player at `TURN_RATE` only, so a sidestep dodges it. Its shape is a `Mesh` resource
  (`MESH`, [cube_enemy.tres](../assets/meshes/cube_enemy.tres), a `BoxMesh`); faces are never drawn, only the mesh's
  feature edges that face the camera glow, through `MeshGlow.draw` (`EDGE_GLOW`), whitening with the hit flash; back
  edges are hidden, so the cube reads as a solid. The cube hovers `HOVER_HEIGHT`
  above the floor and its orientation (`_basis`) turns by a random spin vector every frame, in real perspective
  (`world_transform()`). The hit circle (`HIT_RADIUS`) ignores the spin and the height.
- A new mesh enemy: a `Mesh` resource in `assets/meshes/` plus an `Enemy` subclass whose `draw_glow` calls
  `MeshGlow.draw(g, MESH, world_transform, color, style)`, as `Cube` does.
- Look: the same neon style as the family walk, through `NeonLine` ([neon_line.gd](../scripts/neon_line.gd)): hollow,
  only light. The dart's outline (`OUTLINE_GLOW`) is a halo built once per dart in local space (`_local_halo`, the
  shape is rigid) and drawn with `draw_set_transform(pos, heading)`; its spine (`SPINE_GLOW`) whitens with the hit
  flash.
- Spawning (`_update_spawning`, `_spawn_enemy`; `SPAWN_*` consts): the cap (counting every enemy) grows from 3 by one
  every 15 s up to 10; the interval shrinks from 2.4 s to 0.7 s. Enemies enter `SPAWN_MARGIN` outside a random edge of
  the visible area (`_view_rect()`, whatever the zoom) heading to its centre; targeting and projectile bounds use the
  same rect; the speed bonus grows with `_time`. Which type spawns: from `CUBE_SPAWN_AFTER` seconds on, a spawn is a
  `Cube` with chance `CUBE_SPAWN_CHANCE`, otherwise a `Dart`.
- HP and hits: `take_hit()` only changes state (HP, flash, `dead`); the root reacts in `_on_enemy_hit` (score 10,
  sparks in `color()`) and `_on_enemy_killed` (100 points if killed by the player, shake, burst along
  `outline_points()` in `color()`, ring). Touching the player kills an enemy without score. Collision functions only
  detect and call these event functions.
- Bullet hits are swept: `hits_segment(prev_pos, pos, BulletWeapon.RADIUS)` tests the segment a bullet travelled this
  frame, so fast bullets do not tunnel through an enemy at a low frame rate. Beams use `hits_segment` too, blasts
  `overlaps_circle`.

## Walls

- `ArenaWalls` ([arena_walls.gd](../scripts/arena_walls.gd), `RefCounted`) holds the obstacle walls of the endless
  arena; each `Wall` is a segment thickened by `HALF_WIDTH`. It knows nothing about the root: the root passes in the
  visible rect and the queries' arguments.
- Chunks: the world is split into `CHUNK_SIZE` squares. `update(view)` generates every chunk near the view and drops
  those far outside it. A chunk's walls (0..`WALLS_PER_CHUNK_MAX`, random angle and length) come from a generator
  seeded with the layout seed and the chunk coordinates, so a revisited chunk looks the same; walls closer than
  `SAFE_RADIUS` to the spawn point are skipped. A query looks only at the chunks around it.
- Queries: `move_circle(from, motion, radius)` (the player: sub-steps of at most `MOVE_STEP`, so it slides along walls
  and does not tunnel at dash speed), `resolve_circle(pos, radius)` (enemies: pushed out of walls, then
  `Enemy.bounce` turns the enemy away), `segment_hit(from, to, radius)` (projectiles: the first entry point or
  `Vector2.INF`). `draw_glow(ci, view)` outlines the walls on screen.
- Frame order: `update` first in `_process`, the player moves against walls in `_update_player`, enemies bounce right
  after `Enemy.update`, projectiles check walls in their `update`. The root creates a new `ArenaWalls` with a random
  seed in `_reset`, so each run has a new layout. Walls do no damage.

## Projectiles and effects

- `Projectile` ([projectile.gd](../scripts/projectile.gd)) is the base of everything a weapon emits; the root knows
  only it ([ADR 0007](Decisions/0007-weapons-and-projectiles-as-classes.md)). Contract: `update(delta, enemies, walls) ->
  Array[Projectile.Hit]` (moves or animates and detects hits against live enemies and walls; never calls `take_hit`),
  `is_spent(bounds)`, `muzzle_pos()`, `set_anchor(player_pos)` (only beams follow the player), `draw_glow(ci)`, plus
  `color` and `leader` (the first projectile of a volley gets the muzzle burst). Static `nearest_enemy` is shared by
  missiles and lightning.
- Each frame `_update_projectiles` sets the anchor and calls `update`; `_apply_hit` applies every `Hit` (skips an enemy
  that is already dead, `take_hit`, `_on_enemy_hit` with the hit's color, `_on_enemy_killed`). `_remove_spent_projectiles`
  runs after, so a projectile that hit on its last frame still counted. `_projectiles` is cleared in `_reset`.
- `Bullet` (in `BulletWeapon`): flies straight, a swept hit on the first enemy, gone when expired or off screen.
  `Beam` (`LaserWeapon`): a sweeping line that follows the player; an enemy is hit at most once per `hit_cooldown`.
  `Missile` (`MissileWeapon`): flies straight for `ARM_TIME`, then homes on the nearest enemy, explodes on contact or
  after `LIFE` and hits every enemy in `BLAST_RADIUS`. `Arc` (`ArcWeapon`): hits its chained enemies on its first update,
  then only flickers (the jagged path is regenerated in `update`, never in `draw_glow`).
  Walls stop them: a bullet breaks at a wall, a missile explodes there, a beam is clipped at the first wall (`_end`),
  lightning ends at the first wall on its chain and skips the enemies beyond it.
- `Particle` (`_burst`) and `Ring` (`_add_ring`) are pure visuals with a lifetime; particles slow down with drag.
- Screen shake: hits and deaths call `FollowCamera.shake(amount)` (`SHAKE_*` in the root; a weaker shake never cuts
  a stronger one short); the camera decays it by `SHAKE_DECAY` per second and jitters its `offset`, so the HUD and the
  followed position stay put. `FollowCamera.kick(impulse)` adds a directional jolt in screen px/s to a damped spring
  (`KICK_STIFFNESS`, `KICK_DAMPING`, slight overshoot) that also moves the `offset`; `zoom_punch(amount)` pulls the
  zoom out by a share of the base zoom (eased in by `ZOOM_PUNCH_ATTACK`, faded by `ZOOM_PUNCH_DECAY`). The lead cap
  uses the base zoom, so a punch does not change it. The dash uses both.
- Lists are iterated backwards when elements are removed during the loop.

## Rendering

Everything is drawn in code; there are no sprites (the only textures are the 1x1 style data of
`NeonLine.Style`).

- The whole arena is neon light: there are no solid shapes. The arena renders in 3D while the simulation stays planar
  ([ADR 0009](Decisions/0009-arena-3d-rendering.md)): `_build_world` sets `use_hdr_2d`, adds a `WorldEnvironment`
  (`BG_COLOR` background, linear tone map, no ambient), a `ViewCamera3D` ([view_camera_3d.gd](../scripts/view_camera_3d.gd)),
  a `WorldGlow` ([world_glow.gd](../scripts/world_glow.gd)) and the tone mapping layer (`NeonLine.add_tonemap`). The
  2D `FollowCamera` stays the view's driver and writes `canvas_transform`; the `ViewCamera3D` looks straight down and
  on `frame_pre_draw` places itself so the plane y = 0 shows the 2D view rect (the root reads the view rect, for
  spawning, targeting and walls, from the same transform). The `WorldGlow` mesh is rebuilt at the end of every
  `_process` through `_draw_glow(g)`: `NeonLine` halos lit by
  [neon_glow_3d.gdshader](../shaders/neon_glow_3d.gdshader) (the same neon-integral math as
  [ADR 0005](Decisions/0005-analytic-neon-glow-shader.md)) in HDR, then the tone mapping layer. `_draw_glow` draws
  the scrolling grid (`_draw_grid`, endless: it fills the visible area at any zoom), the walls (`ArenaWalls.draw_glow`), enemies, projectiles (`p.draw_glow`), particles
  (a streak along their velocity, dimmed by remaining life), rings (a circle, dimmed by remaining life), dropped
  gear layers and the player last. The HUD CanvasLayer sits above the tone mapping layer. The other maps stay 2D
  (`NeonLine.add_glow`).
- Each element glows with its own `NeonLine.Style` preset (`brightness`, `core`, `reach`, optional `fade` and `width`), a
  `const` next to its other tuning: `GRID_GLOW`, `PARTICLE_GLOW`, `RING_GLOW` in the root,
  `Player.GLOW` / `CHARACTER_GLOW`, `GearLayer.GLOW`, `Dart.OUTLINE_GLOW` / `SPINE_GLOW`, `Cube.EDGE_GLOW`, and in the weapons
  `BulletWeapon.GLOW` (style `arena_bullet`), `LaserWeapon.GLOW` / `CORE_GLOW` (`weapon_laser`, `weapon_laser_core`),
  `MissileWeapon.GLOW` / `BLAST_GLOW` (`weapon_missile`, `weapon_missile_blast`), `ArcWeapon.GLOW` / `CORE_GLOW`
  (`weapon_arc`, `weapon_arc_core`).
- Styles come by name from the `GlowStyles` autoload, `GlowStyles.style(name, PRESET)`, once per instance (a style registers when its first user is created) ([glow_styles.gd](../scripts/glow_styles.gd)); values
  saved in `data/glow_styles.cfg` override the const presets. The `GlowTuner` autoload
  ([glow_tuner.gd](../scripts/glow_tuner.gd)) is a drawer on the left (edge tab or F1, action
  `toggle_glow_tuner`, CanvasLayer 100) with live sliders for every registered style and the exposure, and a Save
  button ([ADR 0006](Decisions/0006-in-game-glow-tuner.md)).
- Entities draw their neon light into a passed `GlowCanvas` ([glow_canvas.gd](../scripts/glow_canvas.gd)), the target
  `NeonLine` adds halo quads to (`add_quad`, `set_transform`), so they do not know what renders it. The 2D maps wrap
  their glow layer in a `CanvasGlow` ([canvas_glow.gd](../scripts/canvas_glow.gd)) that draws the quads with
  `draw_primitive`; the arena uses `_world_glow`, which lifts them to 3D (`height`, default 0) and passes each style
  per vertex (`NeonLine.Style.data_color()`), so live glow tuner edits apply.
- 3D segments: `NeonLine.halo_3d(g, segments, color, style)` draws point pairs given in world 3D through
  `GlowCanvas.add_segment_3d`. `WorldGlow` makes each a billboard quad facing `GlowCanvas.view_origin` (the camera position,
  `ViewCamera3D.eye_for(view_rect)`, set by the arena before `_draw_glow`), laid out like the 2D halo quad; `CanvasGlow`
  flattens them to 2D, (x, height, y) to (x, y). Meshes are drawn as neon feature edges: `MeshEdges.extract`
  ([mesh_edges.gd](../scripts/mesh_edges.gd)) welds a `Mesh`'s vertices and keeps boundary edges and creases sharper
  than the limit (coplanar diagonals dropped), each with its two faces' outward normals (`is_front_facing(i, eye)`
  tells back edges apart), and the `MeshEdgeCache` autoload
  ([mesh_edge_cache.gd](../scripts/mesh_edge_cache.gd), `SHARP_ANGLE`) caches the result per `Mesh` resource.
  `MeshGlow` ([mesh_glow.gd](../scripts/mesh_glow.gd)) draws a mesh placed by a world transform: `front_edges` keeps
  the edges facing the camera (`GlowCanvas.view_origin`, moved into mesh space) and `draw` passes them to
  `NeonLine.halo_3d`. This is back-face culling, not hidden-line removal: exact for convex meshes, while a concave mesh
  can show front edges that it hides itself.

## HUD

- `_build_hud()` creates a `CanvasLayer` (not affected by screen shake) with the score/lives label and the
  centred game-over label, both styled by `_style_label` with a glow shadow.
- The HUD holds no logic: `_process` writes the score text, `_game_over` and `_reset` set the centre text.
