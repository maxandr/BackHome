# Runtime code catalog

[Project map](../ProjectMap.md) · [Architecture](../Architecture.md)

One row per game script in `scripts/`. Kind: node script (`extends` a node), data class, static helper.

## Arena
Details: [Architecture](../Architecture.md#frame-flow), [ADR 0001](../Decisions/0001-code-drawn-single-script-arena.md).

| File | Kind | Role |
|---|---|---|
| [neon_arena.gd](../../scripts/neon_arena.gd) | node script (`Node3D`) | Root of the main scene: all game state and the frame flow; inner data classes `Particle`, `Ring`, `DroppedLayer`; player input and auto-aim, enemy spawning and event reactions (score, effects, shake), the projectile list (`_update_projectiles`, `_apply_hit`), effects, drawing and HUD |
| [arena_walls.gd](../../scripts/arena_walls.gd) | data class (`ArenaWalls`, `RefCounted`) | The arena's obstacle walls: generated lazily and deterministically per world chunk around the view (inner data class `Wall`), collision queries (`resolve_circle`, `move_circle`, `segment_hit`) and neon drawing; used by the arena for the player, enemies and projectiles |
| [player.gd](../../scripts/player.gd) | data class (`Player`, `RefCounted`) | Player: blue frame ring, mood-driven character ring and gear modules on a 3D wireframe ship hull that turns, rolls and stretches with movement (`pose()` -> `ShipPose`); movement clamped to passed bounds if any (slower and bigger with each layer), core weapon plus layer weapons (`fire(delta, aim_dir, has_target, enemies)` -> `Array[Projectile]`), shed / break layers, lives, invulnerability and blink; draws its neon glow through a passed `GlowCanvas` |
| [gear_layer.gd](../../scripts/gear_layer.gd) | data class (`GearLayer`, `RefCounted`) | A gear module of the player's ship (data: ship-local `strokes` and `muzzles`, bolted to the hull or `copies` drones on an orbit) that carries a `Weapon` of the preset's `kind` and recoils and flashes when it fires (`kick`); the `PRESETS` of wings (lasers), outer blades (missiles) and orbiting drones (lightning) |
| [ship_pose.gd](../../scripts/ship_pose.gd) | data class (`ShipPose`, `RefCounted`) | The ship's pose for one frame (position, heading, roll, local scale): `rotate`, `project` / `project_points` of ship-local 3D points to the screen with slight perspective, `shade` by depth |
| [ship_hull.gd](../../scripts/ship_hull.gd) | data class (`ShipHull`, `RefCounted`; the player owns one as `hull`) | The player ship's body: the heavy cruiser mesh drawn as neon feature edges like the cube (`MeshGlow`); `draw_glow(g, pose, strength)` places it through `ShipPose.world_transform` |
| [weapon.gd](../../scripts/weapon.gd) | data class (`Weapon`, `RefCounted`) | Base of every weapon ([ADR 0007](../Decisions/0007-weapons-and-projectiles-as-classes.md)): fire timer (`tick`), virtual `can_fire` and `fire` -> `Array[Projectile]` |
| [projectile.gd](../../scripts/projectile.gd) | data class (`Projectile`, `RefCounted`) | Base of everything a weapon emits: `update(delta, enemies, walls)` -> `Array[Projectile.Hit]` (it never damages), `is_spent`, `muzzle_pos`, `set_anchor`, `draw_glow`; static `nearest_enemy` |
| [bullet_weapon.gd](../../scripts/bullet_weapon.gd) | data class (`BulletWeapon`, `Weapon`) | Plain bullets in a pattern (count, spread, aimed, lanes); inner `Bullet` projectile with a swept hit test; the core weapon |
| [laser_weapon.gd](../../scripts/laser_weapon.gd) | data class (`LaserWeapon`, `Weapon`) | Scissor lasers: mirrored sweeping beams that follow the player; inner `Beam` projectile with a per-enemy hit cooldown |
| [missile_weapon.gd](../../scripts/missile_weapon.gd) | data class (`MissileWeapon`, `Weapon`) | Swarm: a homing missile per layer vertex; inner `Missile` projectile that explodes with an area blast |
| [arc_weapon.gd](../../scripts/arc_weapon.gd) | data class (`ArcWeapon`, `Weapon`) | Chain lightning: jumps between the nearest enemies; inner `Arc` projectile with a jagged flickering path |
| [enemy.gd](../../scripts/enemy.gd) | data class (`Enemy`, `RefCounted`) | Base of every enemy: `pos`, `hp`, `flash`, `dead`, `heading`, `speed`, shared `overlaps_circle`, `hits_segment`, `take_hit`, `kill`, `velocity`, `bounce`; virtual `update`, `hit_radius`, `color`, `outline_points`, `draw_glow` ([ADR 0008](../Decisions/0008-enemy-base-class.md)) |
| [dart.gd](../../scripts/dart.gd) | data class (`Dart`, `Enemy`) | Dart enemy: orbit-and-dive steering, 3 HP, draws itself as neon glow through a passed `GlowCanvas` ([ADR 0003](../Decisions/0003-enemies-in-own-scripts.md)) |
| [cube.gd](../../scripts/cube.gd) | data class (`Cube`, `Enemy`) | Cube enemy: a tumbling `BoxMesh` ([cube_enemy.tres](../../assets/meshes/cube_enemy.tres)) hovering over the floor, drawn only as neon feature edges in perspective (back edges hidden), that homes in on the player, 5 HP ([ADR 0008](../Decisions/0008-enemy-base-class.md)) |
| [follow_camera.gd](../../scripts/follow_camera.gd) | node script (`FollowCamera`, `Camera2D`) | Smoothed camera that follows a target passed in every frame (`follow`, `snap_to`), looks ahead along the target's motion (lead from its per-frame displacement, capped in screen px) and carries the screen effects: shake (`shake(amount)`, decays itself, jitters `offset`), a directional spring kick (`kick(impulse)`) and a zoom punch (`zoom_punch(amount)`); used by the arena and the emotion lab |
| [map_switcher.gd](../../scripts/map_switcher.gd) | autoload (`MapSwitcher`, `Node`) | Switches maps on the `map_*` actions (numpad 1–4); `MAPS` lists action → scene ([ADR 0004](../Decisions/0004-map-switcher-autoload.md)) |
| [glow_tuner.gd](../../scripts/glow_tuner.gd) | autoload (`GlowTuner`, `CanvasLayer`) | Drawer on the left (edge tab or F1): live sliders for every registered glow style and the exposure, Reset (undo since the last save) and Save buttons ([ADR 0006](../Decisions/0006-in-game-glow-tuner.md)) |
| [debug_controls.gd](../../scripts/debug_controls.gd) | autoload (`DebugControls`, `CanvasLayer`) | Debug game speed (wheel, wheel click = 1; `Engine.time_scale`) and view zoom (Shift + wheel, Shift + wheel click = 1) wrapped around the map's canvas transform; readout of speed, zoom and FPS at the top right |
| [cheats.gd](../../scripts/cheats.gd) | autoload (`Cheats`, `CanvasLayer`) | Drawer on the right (edge tab or F3): debug cheats as checkboxes with their hotkeys, toggled by `cheat_*` actions even when closed; `is_on(action)` for the maps (`cheat_no_fire`, F2: the player never fires) |
| [side_drawer.gd](../../scripts/side_drawer.gd) | class `SideDrawer` (`Control`) | Full-height panel sliding in from the left or right edge with an edge tab; `content` to fill, `toggle()`, `toggled` signal. Used by the glow tuner and the cheats drawer |
| [glow_styles.gd](../../scripts/glow_styles.gd) | autoload (`GlowStyles`) | Registry of named `NeonLine.Style`s: `style(name, preset)`, `registered()`, `reset()` (back to the last save), `save()` to `data/glow_styles.cfg`, whose saved values override the const presets; owns the shared tone mapping material (`tonemap_material()`, `exposure()`, `set_exposure`) |
| [input_actions.gd](../../scripts/input_actions.gd) | static helper (`InputActions`) | Input Map action names shared by all scenes and `move_vector()` ([ADR 0002](../Decisions/0002-input-map-actions.md)) |

## Emotion lab
Details: [Architecture](../Architecture.md#emotion-lab).

| File | Kind | Role |
|---|---|---|
| [emotion_lab.gd](../../scripts/emotion_lab.gd) | node script (`Node2D`) | Root of the emotion lab scene: player ring only, zoomed follow camera, mood switching and cross-fade, draws the waving ring |
| [ring_mood.gd](../../scripts/ring_mood.gd) | data class (`RingMood`, `RefCounted`) | One ring emotion as data (presets `NEUTRAL`, `FEAR`, `JOY`, `ANGER`): outline radius offset and centre offset over time |
| [mood_blend.gd](../../scripts/mood_blend.gd) | data class (`MoodBlend`, `RefCounted`) | Cross-fades one `RingMood` into the next (outline offsets, centre offset, color); used by the emotion lab and `ToonActor` |

## Family walk
Details: [Architecture](../Architecture.md#family-walk).

| File | Kind | Role |
|---|---|---|
| [family_walk.gd](../../scripts/family_walk.gd) | node script (`Node2D`) | Root of the family walk cartoon: story timeline of cues, actors, ball game, camera, forest, effects (confetti, surprise spark), drawing and glow layer |
| [toon_actor.gd](../../scripts/toon_actor.gd) | data class (`ToonActor`, `RefCounted`) | Faceless cartoon character: outline of any shape bent by a mood, walking, jump, leaning toward its gaze and nodding as a bend with a fixed base; drawn only as its neon glow through a passed `GlowCanvas` |
| [neon_line.gd](../../scripts/neon_line.gd) | static helpers (`NeonLine`, `RefCounted`) | Neon look for a polyline, drawn only as light (no solid line): `add_glow(root, draw_glow, tonemap)` (HDR 2D, the glow layer and the tone mapping pass for a 2D map, with the material from `GlowStyles`), `add_tonemap(root, tonemap)` (the tone mapping pass alone, also for the 3D arena), `Style` (per-element glow from a preset: brightness, core, reach, fade, width), `halo_3d` (3D segments as point pairs, via `GlowCanvas.add_segment_3d`), `segment_uvs` / `quad_colors` (shared quad data), `halo` / `halo_shape` / `draw_halo` (one quad per segment lit analytically by [neon_glow.gdshader](../../shaders/neon_glow.gdshader); the `HaloShape` can be cached), `arc_points` / `circle_points`; used by the maps, `ToonActor`, `Dart`, `Cube` and `Player` |
| [mesh_edges.gd](../../scripts/mesh_edges.gd) | data class (`MeshEdges`, `RefCounted`) | `extract(mesh, sharp_angle_deg)`: feature edges of a `Mesh` (boundary edges and creases, vertices welded by position) as point pairs in mesh space (`points`) with their two faces' outward normals (`normals`); `is_front_facing(i, eye)` tells back edges apart |
| [mesh_glow.gd](../../scripts/mesh_glow.gd) | static helpers (`MeshGlow`, `RefCounted`) | `draw(g, mesh, xf, color, style)`: a `Mesh`'s feature edges that face the camera (`front_edges`) as neon 3D segments; back edges hidden |
| [mesh_edge_cache.gd](../../scripts/mesh_edge_cache.gd) | autoload (`MeshEdgeCache`) | `edges(mesh)`: `MeshEdges.extract` cached per `Mesh` resource (`SHARP_ANGLE`) |
| [glow_canvas.gd](../../scripts/glow_canvas.gd) | base class (`GlowCanvas`, `RefCounted`) | Target `NeonLine` adds halo quads to (`add_quad`, `add_segment_3d`, `set_transform`) and the camera position `view_origin`; entities draw into it and do not know what renders it |
| [canvas_glow.gd](../../scripts/canvas_glow.gd) | class (`CanvasGlow`, `GlowCanvas`) | Renders a `GlowCanvas` onto a 2D `CanvasItem` (the glow layer from `NeonLine.add_glow`) with `draw_primitive` / `draw_set_transform_matrix`; 3D segments are flattened to 2D, (x, y, z) to (x, z) |
| [world_glow.gd](../../scripts/world_glow.gd) | class (`WorldGlow`, `GlowCanvas`) | Renders a `GlowCanvas` in 3D for the arena: `begin` / `commit` around a frame, quads lifted to (x, `height`, y) and 3D segments (`add_segment_3d`) as billboard quads facing `view_origin` into one `ArrayMesh` on a `MeshInstance3D` it adds under the given node, lit by [neon_glow_3d.gdshader](../../shaders/neon_glow_3d.gdshader) ([ADR 0009](../Decisions/0009-arena-3d-rendering.md)) |
| [view_camera_3d.gd](../../scripts/view_camera_3d.gd) | node (`ViewCamera3D`, `Camera3D`) | Top-down perspective camera that, on `frame_pre_draw`, shows the ground plane y = 0 as exactly the 2D view rect (follows the viewport `canvas_transform` that the 2D `FollowCamera` drives); `eye_for(view)` gives the camera position for a view rect |

## Neon tunnel
Details: [Architecture](../Architecture.md#neon-tunnel).

| File | Kind | Role |
|---|---|---|
| [neon_tunnel.gd](../../scripts/neon_tunnel.gd) | node script (`Node2D`) | Root of the neon tunnel map: pseudo-3D projection, scrolling grid tunnel, tumbling wireframe solids (inner data class `Solid`, shapes in `SOLIDS`), sparks, winding centerline with banking, steering and beat; draws everything on its glow layer |

## Ship gallery
Details: [Architecture](../Architecture.md#ship-gallery).

| File | Kind | Role |
|---|---|---|
| [ship_gallery.gd](../../scripts/ship_gallery.gd) | node script (`Node2D`) | Root of the ship gallery map: candidate ship designs as data (`ROWS`: one row per family, inner data class `ShipShape`), drawn as neon wireframes in a labeled grid, each with the player's ring, bobbing and exhaust flicker |
