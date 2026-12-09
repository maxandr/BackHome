# Scenes and assets

[Project map](../ProjectMap.md)

## Scenes

| Scene | Role |
|---|---|
| [2dScene.tscn](../../2dScene.tscn) | Main scene (`run/main_scene`): a single root `Node2D` with [neon_arena.gd](../../scripts/neon_arena.gd); everything else is created in code ([ADR 0001](../Decisions/0001-code-drawn-single-script-arena.md)) |
| [emotion_lab.tscn](../../emotion_lab.tscn) | Emotion lab: a single root `Node2D` with [emotion_lab.gd](../../scripts/emotion_lab.gd); open it with numpad 2 in the game, F6 in the editor or from the terminal ([Development](../Development.md#godot)) |

## Other assets

| Asset | Role |
|---|---|
| [icon.svg](../../icon.svg) | Project and window icon (`config/icon`) |
