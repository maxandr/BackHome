# 0007. Weapons and projectiles as classes

## Context
Every gear layer fired the same bullets with a different pattern, and the bullet logic (moving, swept hit test,
drawing, removal) lived in the root script. Layers should fire different kinds of weapon (lasers, homing missiles,
chain lightning), each with its own motion, hit detection and look.

## Decision
- `Weapon` ([weapon.gd](../../scripts/weapon.gd)) is the base: a fire timer, `can_fire(origin, darts)` and
  `fire(origin, muzzle_radius, aim_dir, base_angle, darts) -> Array[Projectile]`. Each kind is a subclass:
  `BulletWeapon`, `LaserWeapon`, `MissileWeapon`, `ArcWeapon`.
- `Projectile` ([projectile.gd](../../scripts/projectile.gd)) is the base of what a weapon emits; each weapon has its
  own subclass as an inner class. A projectile is a plain data class: `update(delta, darts)` moves it and returns the
  `Projectile.Hit`s of the frame, `is_spent(bounds)`, `muzzle_pos()`, `set_anchor(player_pos)` and `draw_glow(ci)`.
- A projectile never damages a dart; the root applies every `Hit` in `_apply_hit` (hp, score, sparks, kill reaction),
  so the damage rules stay in one place.
- The root knows only the `Projectile` base: no `match` or `is` on weapon or projectile types. A gear layer preset
  names its weapon with a `"kind"` (the script) next to the weapon's own values.

## Consequences
- A new weapon is one new script (the weapon with its projectile) and a preset line; the root does not change.
- Projectiles read the live dart list in `update`, so homing and chaining need no callbacks into the root.
- Each kind registers its own glow styles by name, so the glow tuner lists them.

## Status
Accepted and implemented.

Update: `update` now also takes the arena's `ArenaWalls`: `update(delta, darts, walls)`; a projectile stops or is
clipped at a wall ([Architecture](../Architecture.md#walls)).

## Rejected
- A `type` field with a `match` in the root: every new kind would edit the root's update, hit and draw code.
- One universal projectile with many flags (homing, pierce, chain, blast): a growing pile of conditionals that
  every kind pays for.
