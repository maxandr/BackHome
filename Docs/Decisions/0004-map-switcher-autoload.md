# 0004. Map switching through an autoload

## Context
The project has more than one map (the arena and the emotion lab). Switching must work from any map, and no map
script should know about the others.

## Decision
- One autoload, `MapSwitcher` ([map_switcher.gd](../../scripts/map_switcher.gd)), registered in
  [project.godot](../../project.godot) `[autoload]`. It listens for the `map_*` actions (numpad 1, 2, ...) in
  `_unhandled_input` and calls `change_scene_to_file`; pressing the key of the current map does nothing.
- The list of maps is data: `MAPS` maps an action to a scene path. A new map is one entry plus its Input Map action
  ([ADR 0002](0002-input-map-actions.md)).
- The autoload holds no game state; each map still builds and draws itself in its own root script
  ([ADR 0001](0001-code-drawn-single-script-arena.md)).

## Consequences
- Switching reloads the map from scratch; nothing carries over between maps.
- The map keys are global: a map's own actions must not reuse them.

## Status
Accepted and implemented: numpad 1 — arena ([2dScene.tscn](../../2dScene.tscn)), numpad 2 — emotion lab
([emotion_lab.tscn](../../emotion_lab.tscn)), numpad 3 — family walk ([family_walk.tscn](../../family_walk.tscn)),
numpad 4 — neon tunnel ([neon_tunnel.tscn](../../neon_tunnel.tscn)).

## Rejected
- A menu scene: not needed yet for two maps.
- Each map handling the switch keys itself: duplicates the code in every map and makes maps know about each other.
