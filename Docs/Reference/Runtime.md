# Runtime code catalog

[Project map](../ProjectMap.md) · [Architecture](../Architecture.md)

One row per game script in `scripts/`. Kind: node script (`extends` a node), data class, static helper.

## Arena
Details: [Architecture](../Architecture.md#frame-flow), [ADR 0001](../Decisions/0001-code-drawn-single-script-arena.md).

| File | Kind | Role |
|---|---|---|
| [neon_arena.gd](../../scripts/neon_arena.gd) | node script (`Node2D`) | Root of the main scene: all game state and the frame flow; inner data classes `Bullet`, `Particle`, `Ring`, `Snake`; player, snakes, bullets, effects, drawing and HUD |
