# Runtime code catalog

[Project map](../ProjectMap.md) · [Architecture](../Architecture.md)

One row per game script in `scripts/`. Kind: node script (`extends` a node), data class, static helper.

## Arena
Details: [Architecture](../Architecture.md#frame-flow), [ADR 0001](../Decisions/0001-code-drawn-single-script-arena.md).

| File | Kind | Role |
|---|---|---|
| [neon_arena.gd](../../scripts/neon_arena.gd) | node script (`Node2D`) | Root of the main scene: all game state and the frame flow; inner data classes `Bullet`, `Particle`, `Ring`; player input, auto-aim and bullet firing, enemy spawning and event reactions (score, effects, shake), bullets, effects, drawing and HUD |
| [player.gd](../../scripts/player.gd) | data class (`Player`, `RefCounted`) | Player ring: movement clamped to passed bounds, fire timer, lives, invulnerability and blink; draws itself through a passed `CanvasItem` |
| [dart.gd](../../scripts/dart.gd) | data class (`Dart`, `RefCounted`) | Dart enemy: orbit-and-dive steering, HP, swept hit test, draws itself and its glow through a passed `CanvasItem` ([ADR 0003](../Decisions/0003-enemies-in-own-scripts.md)) |
| [map_switcher.gd](../../scripts/map_switcher.gd) | autoload (`MapSwitcher`, `Node`) | Switches maps on the `map_*` actions (numpad 1, 2, ...); `MAPS` lists action → scene ([ADR 0004](../Decisions/0004-map-switcher-autoload.md)) |
| [input_actions.gd](../../scripts/input_actions.gd) | static helper (`InputActions`) | Input Map action names shared by all scenes and `move_vector()` ([ADR 0002](../Decisions/0002-input-map-actions.md)) |

## Emotion lab
Details: [Architecture](../Architecture.md#emotion-lab).

| File | Kind | Role |
|---|---|---|
| [emotion_lab.gd](../../scripts/emotion_lab.gd) | node script (`Node2D`) | Root of the emotion lab scene: player ring only, zoomed follow camera, mood switching and cross-fade, draws the waving ring |
| [ring_mood.gd](../../scripts/ring_mood.gd) | data class (`RingMood`, `RefCounted`) | One ring emotion as data (presets `NEUTRAL`, `FEAR`, `JOY`, `ANGER`): outline radius offset and centre offset over time |
