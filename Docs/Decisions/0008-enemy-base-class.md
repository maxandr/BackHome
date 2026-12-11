# 0008. Enemies share a base class

## Context
[ADR 0003](0003-enemies-in-own-scripts.md) kept every enemy in its own script and postponed a base class until a
second enemy type existed. That type is the cube ([cube.gd](../../scripts/cube.gd)): a tumbling wireframe that
homes in on the player. The root, the weapons and the projectiles all talked to `Dart` directly.

## Decision
- [enemy.gd](../../scripts/enemy.gd) (`Enemy`, `RefCounted`) is the base of every enemy. It holds the state
  `pos`, `hp`, `flash`, `dead`, `heading`, `speed` and the shared methods `overlaps_circle`, `hits_segment`,
  `take_hit`, `kill`, `velocity` (heading * speed) and `bounce` (reflects the heading off a wall).
- The contract a subclass fills in: `update(delta, player_pos)`, `hit_radius()`, `color()` (the base
  neon color for bursts and rings), `outline_points()` (where the kill burst starts) and
  `draw_glow(ci)`. Its `_init(start, start_heading, speed_bonus)` sets `hp`.
- The root holds `_enemies: Array[Enemy]`; weapons, projectiles and `Player.fire` take `Array[Enemy]`;
  `Projectile.Hit.enemy` and `Projectile.nearest_enemy` replace their dart versions. Nothing outside the enemy
  scripts and the spawn function names a concrete enemy type.
- The enemy scripts stay plain data classes as before ([ADR 0001](0001-code-drawn-single-script-arena.md)).

## Consequences
- A new enemy is one script (a subclass) plus its place in `_spawn_enemy`; weapons and the event functions do not change.
- Hit tests use `hit_radius()`, so enemies of different size share one code path.
- Hit and kill effects take their color from `color()`.

## Revisit when
- Enemies need more shared behavior than hit tests and the flash (for example a shared steering helper).
- Enemy variety needs data-driven authoring rather than a script per type.

## Rejected
- Duck typing without a base class: the typed `Array[Dart]` signatures would have to become untyped, and the
  contract would live only in documentation.
- A node or scene per enemy: still contradicts ADR 0001.
