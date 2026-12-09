class_name Player
extends RefCounted
## Player: a ring that moves, auto-fires on a timer, has lives and blinks while invulnerable.
## Plain data class (ADR 0001): it gets its input direction, bounds and target state as arguments
## and knows nothing about the root script, the scene tree, the viewport or the enemies.

const COLOR := Color(0.25, 1.0, 1.0)

const RADIUS := 9.0
const RING_WIDTH := 2.5
const RING_SEGMENTS := 32
const SPEED := 330.0
const MAX_LIVES := 5
const INVULN_TIME := 1.5
const BLINK_RATE := 16.0
const FIRE_INTERVAL := 0.22
const MUZZLE_OFFSET := 4.0

var pos: Vector2
var lives := MAX_LIVES
var invuln := INVULN_TIME
var fire_timer := 0.0


func _init(start: Vector2) -> void:
	pos = start


func is_alive() -> bool:
	return lives > 0


func can_be_hit() -> bool:
	return is_alive() and invuln <= 0.0


## Moves by `move_dir` (length up to 1) and keeps the ring inside `bounds`.
func update(delta: float, move_dir: Vector2, bounds: Rect2) -> void:
	invuln = maxf(0.0, invuln - delta)
	if not is_alive():
		return
	var margin := Vector2(RADIUS, RADIUS)
	pos = (pos + move_dir * SPEED * delta).clamp(bounds.position + margin, bounds.end - margin)


## Advances the fire timer; returns true when a shot should be fired this frame.
## The remainder carries over, so the fire rate does not depend on the frame rate.
func tick_fire(delta: float, has_target: bool) -> bool:
	fire_timer -= delta
	if not has_target:
		fire_timer = maxf(fire_timer, 0.0)
		return false
	if fire_timer <= 0.0:
		fire_timer += FIRE_INTERVAL
		return true
	return false


func muzzle_pos(aim_dir: Vector2) -> Vector2:
	return pos + aim_dir * (RADIUS + MUZZLE_OFFSET)


## Applies one hit; returns true if this hit took the last life.
func take_hit() -> bool:
	lives -= 1
	invuln = INVULN_TIME
	return not is_alive()


func draw(ci: CanvasItem) -> void:
	if _visible():
		ci.draw_arc(pos, RADIUS, 0.0, TAU, RING_SEGMENTS, COLOR, RING_WIDTH, true)


func _visible() -> bool:
	return is_alive() and (invuln <= 0.0 or int(invuln * BLINK_RATE) % 2 == 0)
