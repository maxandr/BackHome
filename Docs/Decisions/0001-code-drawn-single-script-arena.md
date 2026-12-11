# 0001. One root script builds and draws the arena in code

Partly superseded by [ADR 0009](0009-arena-3d-rendering.md) (the arena renders in 3D).

Amended by [ADR 0003](0003-enemies-in-own-scripts.md): enemy types live in their own scripts.

## Context
The game is a small neon arena shooter: one player orb, a few dozen snakes and bullets, hundreds of short-lived
particles. The look is glowing vector shapes, not sprites. A node (or scene instance) per bullet and particle
would add allocation, tree and signal overhead and spread a few hundred lines of logic over many files.

## Decision
- One script, [neon_arena.gd](../../scripts/neon_arena.gd), on the root `Node2D` of [2dScene.tscn](../../2dScene.tscn)
  owns all game state and the frame flow; the scene file holds no gameplay nodes.
- Entities (`Bullet`, `Particle`, `Ring`, `Snake`) are inner data classes without nodes, kept in typed arrays on
  the root script and updated in `_process`.
- All visuals are `CanvasItem` draw calls: the root draws solid shapes, a background `Node2D` draws the grid and an
  additive-blend `Node2D` draws the glow; their `draw` signals call the root script's functions.
- The HUD is built in code on a `CanvasLayer`.
- Tuning values are `const`s at the top of the script.

## Consequences
- The whole game is readable in one file; a restart is one `_reset()`.
- No editor-placed content: everything visual is changed in code, and there is nothing to inspect in the scene tree.
- Collision is manual distance checks, fine at this entity count; physics bodies are not used.
- Every redraw re-issues all draw calls; acceptable at this scale.

## Revisit when
- The script grows past what one file keeps readable: move a system into its own script under `scripts/`
  (data class or helper) and keep the frame flow in the root (see [Architecture](../Architecture.md#modules)).
- Content needs editor authoring (levels, hand-placed objects, sprites) or entity counts make draw calls or
  O(bullets × segments) collision a measured bottleneck.

## Rejected
- A scene per entity (`Area2D` + `Sprite2D` per bullet/snake segment): far more nodes and boilerplate for the same
  behavior, and the glow would need textures or shaders.
- `GPUParticles2D` for bursts: needs a node per emitter and gives less control over the glow layering.
