# 0003. Enemy types live in their own scripts

> Partly superseded: the base class was extracted in [ADR 0008](0008-enemy-base-class.md).

## Context
The root script held the snake class, its steering, damage, death effects and drawing next to the player,
spawning and HUD code. Adding or reworking an enemy meant editing many places in one large file, and collision,
steering and drawing of one enemy were spread across unrelated sections.

## Decision
- Each enemy type is a `RefCounted` data-class script in `scripts/` with a `class_name` (first one:
  [dart.gd](../../scripts/dart.gd), `Dart`). It updates, collides and draws itself; drawing goes through a
  `CanvasItem` passed in (`draw(ci)`, `draw_glow(ci)`), so the root's solid layer and additive glow layer both work.
- The root keeps spawning, the event functions (`_on_dart_hit`, `_on_dart_killed`, `_on_player_hit`: score,
  particles, shake) and the frame order. Enemy scripts change their own state only and never reference the root,
  nodes or the viewport; everything they need is passed as arguments.
- No base `Enemy` class until a second enemy type exists. The method names of `Dart` are the contract:
  `update`, `velocity`, `overlaps_circle`, `hits_segment`, `take_hit`, `kill`, `outline_points`, `draw`,
  `draw_glow`, and the state `pos` and `dead`.

## Consequences
- An enemy is readable and tunable in one file; the root shrinks and no longer knows enemy geometry.
- Entities stay node-free ([ADR 0001](0001-code-drawn-single-script-arena.md)); collision remains manual.
- With one enemy type the root uses `Dart` directly; a second type means extracting the contract into a base
  class (see below).

## Revisit when
- A second enemy type is added: extract the common contract into a base class then.
- Enemy behaviour needs editor authoring or physics.

## Rejected
- Keeping the enemy as an inner class of the root script: the file keeps growing and the enemy cannot be
  worked on in isolation.
- A base `Enemy` class now: one implementation, no second user (YAGNI).
- A node or scene per enemy: contradicts ADR 0001 and adds tree overhead for no gain.
