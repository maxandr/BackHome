# BackHome project map

Start here after [agent instructions](../AGENTS.md). Read the row for the task, then only the relevant sections
and source files. Verify details against the code before editing.

## Find the system

| Task | System documentation | Code entry point |
|---|---|---|
| Frame flow, game state, restart | [ADR 0001](Decisions/0001-code-drawn-single-script-arena.md) · [Frame flow](Architecture.md#frame-flow) | [neon_arena.gd](../scripts/neon_arena.gd) `_process`, `_reset` |
| Player ring: movement, auto-aim, firing, gear layers (weapons, shedding), lives, invulnerability, game over | [Player](Architecture.md#player) | [player.gd](../scripts/player.gd) · [gear_layer.gd](../scripts/gear_layer.gd) · [weapon.gd](../scripts/weapon.gd) ([ADR 0007](Decisions/0007-weapons-and-projectiles-as-classes.md)) · [neon_arena.gd](../scripts/neon_arena.gd) `_update_player`, `_launch`, `_find_target`, `_predict_position`, `_check_player_hits`, `_on_player_hit` |
| Walls: obstacles scattered over the endless arena, collision with the player, enemies and projectiles | [Walls](Architecture.md#walls) | [arena_walls.gd](../scripts/arena_walls.gd) · [neon_arena.gd](../scripts/neon_arena.gd) `_bounce_enemies_off_walls` |
| Enemies (darts and cubes): base class, spawning and mix, difficulty ramp, steering, HP, hits, drawing | [Enemies](Architecture.md#enemies) | [enemy.gd](../scripts/enemy.gd) · [dart.gd](../scripts/dart.gd) · [cube.gd](../scripts/cube.gd) · [mesh_edges.gd](../scripts/mesh_edges.gd) · [mesh_edge_cache.gd](../scripts/mesh_edge_cache.gd) · [neon_arena.gd](../scripts/neon_arena.gd) `_update_spawning`, `_spawn_enemy`, `_on_enemy_hit`, `_on_enemy_killed` |
| Emotion lab: separate map, zoomed camera, ring emotions (fear, joy, anger) | [Emotion lab](Architecture.md#emotion-lab) | [emotion_lab.gd](../scripts/emotion_lab.gd) · [ring_mood.gd](../scripts/ring_mood.gd) |
| Family walk: wordless neon cartoon map (numpad 3), timeline of cues, cartoon characters | [Family walk](Architecture.md#family-walk) | [family_walk.gd](../scripts/family_walk.gd) `_build_cues` · [toon_actor.gd](../scripts/toon_actor.gd) · [mood_blend.gd](../scripts/mood_blend.gd) |
| Neon tunnel: endless pseudo-3D flight map (numpad 4), grid tunnel, wireframe solids | [Neon tunnel](Architecture.md#neon-tunnel) | [neon_tunnel.gd](../scripts/neon_tunnel.gd) `_project`, `SOLIDS` |
| Ship gallery: candidate ship designs in a grid, a row per family (numpad 5) | [Ship gallery](Architecture.md#ship-gallery) | [ship_gallery.gd](../scripts/ship_gallery.gd) `ROWS` |
| Switching maps (numpad 1–5) | [ADR 0004](Decisions/0004-map-switcher-autoload.md) · [Maps](Architecture.md#maps) | [map_switcher.gd](../scripts/map_switcher.gd) `MAPS` |
| Projectiles (bullets, lasers, missiles, lightning), particles, rings, screen shake | [Projectiles and effects](Architecture.md#projectiles-and-effects) | [follow_camera.gd](../scripts/follow_camera.gd) · [projectile.gd](../scripts/projectile.gd) · [bullet_weapon.gd](../scripts/bullet_weapon.gd) · [laser_weapon.gd](../scripts/laser_weapon.gd) · [missile_weapon.gd](../scripts/missile_weapon.gd) · [arc_weapon.gd](../scripts/arc_weapon.gd) · [neon_arena.gd](../scripts/neon_arena.gd) `_update_projectiles`, `_apply_hit`, `_burst`, `_add_ring` |
| Rendering: background grid, additive glow, HUD | [Rendering](Architecture.md#rendering) · [HUD](Architecture.md#hud) | [ADR 0009](Decisions/0009-arena-3d-rendering.md) · [neon_arena.gd](../scripts/neon_arena.gd) `_build_world`, `_draw_glow`, `_draw_grid`, `_build_hud`; [neon_line.gd](../scripts/neon_line.gd) · [glow_canvas.gd](../scripts/glow_canvas.gd) · [world_glow.gd](../scripts/world_glow.gd) · [view_camera_3d.gd](../scripts/view_camera_3d.gd); glow presets `*_GLOW` |
| In-game glow tuner (F1): live glow sliders, Save | [ADR 0006](Decisions/0006-in-game-glow-tuner.md) · [Rendering](Architecture.md#rendering) | [glow_tuner.gd](../scripts/glow_tuner.gd) · [glow_styles.gd](../scripts/glow_styles.gd) |
| Debug speed (wheel) and zoom (Shift + wheel), top-right readout | [Maps](Architecture.md#maps) | [debug_controls.gd](../scripts/debug_controls.gd) |
| Cheats drawer (right edge, F3): no-fire (F2) | [Maps](Architecture.md#maps) | [cheats.gd](../scripts/cheats.gd) · [side_drawer.gd](../scripts/side_drawer.gd) · [neon_arena.gd](../scripts/neon_arena.gd) `_update_player` |
| Input bindings | [ADR 0002](Decisions/0002-input-map-actions.md) | [project.godot](../project.godot) `[input]` · [input_actions.gd](../scripts/input_actions.gd) |
| Running, verification, documentation check | [Development](Development.md) | [verify_project_docs.gd](../tools/verify_project_docs.gd) |

## Catalogs

- [Runtime code](Reference/Runtime.md): one row per game script, its role.
- [Scenes and assets](Reference/Assets.md): scenes and other assets.
- [Tools](Reference/Tools.md): scripts that are not part of the game.

## Documents

- [Architecture and dependency rules](Architecture.md): systems, frame flow and boundaries.
- [Development and verification](Development.md): tools, commands and checks.

Run the [documentation check](Development.md#documentation-check) after changes: it checks links, sections and catalog coverage.

## Decisions

- [0001. One root script builds and draws the arena in code](Decisions/0001-code-drawn-single-script-arena.md)
- [0002. Input through Input Map actions](Decisions/0002-input-map-actions.md)
- [0003. Enemy types live in their own scripts](Decisions/0003-enemies-in-own-scripts.md)
- [0004. Map switching through an autoload](Decisions/0004-map-switcher-autoload.md)
- [0005. Analytic neon glow in a shader](Decisions/0005-analytic-neon-glow-shader.md)
- [0006. In-game glow tuner with saved overrides](Decisions/0006-in-game-glow-tuner.md)
- [0007. Weapons and projectiles as classes](Decisions/0007-weapons-and-projectiles-as-classes.md)
- [0008. Enemies share a base class](Decisions/0008-enemy-base-class.md)
- [0009. The arena renders in 3D, the simulation stays planar](Decisions/0009-arena-3d-rendering.md)
