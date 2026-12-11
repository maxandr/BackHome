# Scenes and assets

[Project map](../ProjectMap.md)

## Scenes

| Scene | Role |
|---|---|
| [2dScene.tscn](../../2dScene.tscn) | Main scene (`run/main_scene`): a single root `Node3D` with [neon_arena.gd](../../scripts/neon_arena.gd); everything else is created in code ([ADR 0001](../Decisions/0001-code-drawn-single-script-arena.md)) |
| [emotion_lab.tscn](../../emotion_lab.tscn) | Emotion lab: a single root `Node2D` with [emotion_lab.gd](../../scripts/emotion_lab.gd); open it with numpad 2 in the game, F6 in the editor or from the terminal ([Development](../Development.md#godot)) |
| [family_walk.tscn](../../family_walk.tscn) | Family walk cartoon: a single root `Node2D` with [family_walk.gd](../../scripts/family_walk.gd); open it with numpad 3 in the game or F6 in the editor |
| [neon_tunnel.tscn](../../neon_tunnel.tscn) | Neon tunnel flight: a single root `Node2D` with [neon_tunnel.gd](../../scripts/neon_tunnel.gd); open it with numpad 4 in the game or F6 in the editor |
| [ship_gallery.tscn](../../ship_gallery.tscn) | Ship design gallery: a single root `Node2D` with [ship_gallery.gd](../../scripts/ship_gallery.gd); open it with numpad 5 in the game or F6 in the editor |

## Other assets

| Asset | Role |
|---|---|
| [icon.svg](../../icon.svg) | Project and window icon (`config/icon`) |
| [assets/meshes/cube_enemy.tres](../../assets/meshes/cube_enemy.tres) | `BoxMesh` (2 x 2 x 2) that gives the cube enemy its shape: only its feature edges are drawn (`MeshEdgeCache`); more enemy meshes go to `assets/meshes/` |
| [assets/meshes/heavy_cruiser.obj](../../assets/meshes/heavy_cruiser.obj) | The player ship's hull (`ShipHull.MESH`), exported from Blender as OBJ so Godot imports it as a `Mesh` (flat-shaded, closed (no boundary edges, which would always glow), 101 faces, about 5.2 x 5.8 x 1.6 units, nose -Z, up +Y): flat axe-head prow on a neck, slab body, broad swept wings with tip pods, stepped deck up to a rear command tower, three-engine stern bank. Only its feature edges are drawn |
| [shaders/neon_glow.gdshader](../../shaders/neon_glow.gdshader) | Glow layer shader (`NeonLine.add_glow`): additive blend, `NeonLine` halo quads lit in HDR by the closed-form line-light integral ([ADR 0005](../Decisions/0005-analytic-neon-glow-shader.md)) |
| [shaders/neon_glow.gdshaderinc](../../shaders/neon_glow.gdshaderinc) | Shared halo math of both glow shaders: `BAND_SCALE` and `neon_light(style, uv, across)`, the closed-form line-light integral with its fade, plus the quad encoding notes |
| [shaders/neon_glow_3d.gdshader](../../shaders/neon_glow_3d.gdshader) | Spatial counterpart of the glow shader for `WorldGlow` (unshaded, additive, no depth test): the same analytic halo light, the style per vertex in `CUSTOM0`, tint converted from sRGB ([ADR 0009](../Decisions/0009-arena-3d-rendering.md)) |
| [shaders/neon_tonemap.gdshader](../../shaders/neon_tonemap.gdshader) | Full-screen tone mapping (`1 - exp(-k x)`) of the HDR map, added by `NeonLine.add_glow` (material from `GlowStyles`): hot neon cores turn white; its `exposure` is set by `NeonLine` |
| `data/glow_styles.cfg` | Glow values saved by the in-game glow tuner (one section per style name, `[tonemap]` exposure); overrides the const presets. Absent until the first Save ([ADR 0006](../Decisions/0006-in-game-glow-tuner.md)) |
