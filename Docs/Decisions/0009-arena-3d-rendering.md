# 0009. The arena renders in 3D, the simulation stays planar

## Context
The arena is drawn as neon light on a 2D additive layer ([ADR 0005](0005-analytic-neon-glow-shader.md)) and all
gameplay is planar: positions are `Vector2`. We want to render the arena with a 3D camera and 3D lighting
infrastructure (later: height, perspective, 3D elements), without rewriting the simulation or the entity classes.

## Decision
- The arena renders in 3D; the simulation stays planar and unchanged. A 2D point (x, y) maps to the 3D point
  (x, height, y), 1 unit = 1 world px. Entities remain plain data classes with `Vector2` positions
  ([ADR 0001](0001-code-drawn-single-script-arena.md)).
- The root of [2dScene.tscn](../../2dScene.tscn) is a `Node3D`. The 2D `FollowCamera` stays the view's driver (follow,
  shake, zoom punch, debug zoom) and writes the viewport's `canvas_transform`; a
  [ViewCamera3D](../../scripts/view_camera_3d.gd) looks straight down and, on `RenderingServer.frame_pre_draw`, places
  itself so the ground plane y = 0 shows exactly the 2D view rect. The view rect used by spawning, targeting and
  the walls is still read from `canvas_transform`.
- Neon lines are drawn by the same `NeonLine` quads into a [WorldGlow](../../scripts/world_glow.gd) (a `GlowCanvas`):
  one mesh rebuilt every frame, lit by [neon_glow_3d.gdshader](../../shaders/neon_glow_3d.gdshader) with the same
  analytic math as the 2D shader, the style carried per vertex in `CUSTOM0`.
- Meshes: a `Mesh` resource (a `BoxMesh` now, later imported `.glb` models) is drawn as neon feature edges only;
  its faces are not rendered. `MeshEdges` extracts the boundary and crease edges once per mesh (cached by the
  `MeshEdgeCache` autoload) and entities draw them as 3D segments (`NeonLine.halo_3d`), billboard quads facing the
  camera in `WorldGlow`.
- The pipeline stays HDR: `use_hdr_2d` on the viewport, a `WorldEnvironment` with a linear tone map, and the existing
  2D tone mapping `ColorRect` on top (verified on the Mobile renderer: unclamped additive values reach the screen).
- Nodes are allowed only for rendering infrastructure (camera, environment, the WorldGlow mesh); entities stay data
  classes. The other maps stay 2D.

## Consequences
- Entities draw unchanged; only the `GlowCanvas` target differs (`CanvasGlow` for 2D maps, `WorldGlow` for the arena).
- The glow mesh is rebuilt and uploaded every frame (CPU cost grows with the number of quads) and is never culled.
- Mesh vertex colors are raw, the canvas treats them as sRGB: the 3D shader converts the tint to linear to keep the
  2D look.
- The map code must read the view through the viewport (`canvas_transform`, `get_visible_rect()`), as a `Node3D` root
  has no canvas methods.

## Revisit when
- Gameplay needs height (jumps, 3D collisions): the simulation would move to `Vector3`.
- The quad upload dominates the frame: move to `MultiMesh` / a persistent mesh, or a compute-style update.
- A need for real 3D lights or shadows appears (Forward+).

## Rejected
- A `Vector3` simulation: no gameplay need, and it would touch every entity.
- A `SubViewport` hybrid (3D in a sub-viewport shown in the 2D scene): an extra render target and input/camera
  plumbing for no gain.
- Forward+: Mobile HDR was verified to be enough for the additive glow.
