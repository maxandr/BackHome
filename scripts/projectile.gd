class_name Projectile
extends RefCounted
## Base of everything a weapon emits: a bullet, a laser beam, a missile, a lightning arc.
## Plain data class (ADR 0001, ADR 0007): it moves, detects hits and draws itself, and knows nothing about the root
## script. It never applies damage: `update` returns the `Hit`s and the root applies them.

## One damage event for the root to apply.
class Hit:
	var enemy: Enemy
	var pos: Vector2
	var color: Color


var color := Color.WHITE
var leader := false   ## First projectile of a volley: the root makes one muzzle burst at `muzzle_pos()`.


## Moves / animates and returns the hits of this frame. Must skip dead enemies and never call `take_hit` itself.
## `walls` stop the projectile (`ArenaWalls.segment_hit`); the root always passes them.
func update(_delta: float, _enemies: Array[Enemy], _walls: ArenaWalls) -> Array[Hit]:
	return []


## True when the root should drop it; checked after `update`, so a projectile still hits on its last frame.
func is_spent(_bounds: Rect2) -> bool:
	return true


## Where the volley leaves the weapon.
func muzzle_pos() -> Vector2:
	return Vector2.ZERO


## The player's position, passed before every `update`; only projectiles that follow the player use it.
func set_anchor(_pos: Vector2) -> void:
	pass


func draw_glow(_g: GlowCanvas) -> void:
	pass


## The nearest live enemy within `max_dist` of `from` that is not in `exclude`; null if there is none.
static func nearest_enemy(enemies: Array[Enemy], from: Vector2, max_dist: float, exclude: Array[Enemy] = []) -> Enemy:
	var best: Enemy = null
	var best_dist := max_dist * max_dist
	for d in enemies:
		if d.dead or exclude.has(d):
			continue
		var dist := d.pos.distance_squared_to(from)
		if dist <= best_dist:
			best_dist = dist
			best = d
	return best
