class_name Enemy
extends RefCounted
## Base of every enemy: position, hp, hit flash and the hit tests; a new kind of enemy is a subclass that fills in
## the virtual methods below, not a branch in existing code (ADR 0008).
## Plain data class (ADR 0001, ADR 0003): it updates, collides and draws itself through a passed GlowCanvas
## and knows nothing about the root script, the scene tree or the viewport.

var pos: Vector2
var hp: int
var flash := 0.0   ## 1.0 right after a hit, decays to 0; subclasses whiten their light by it.
var dead := false
var heading: float   ## Direction of flight, rad.
var speed: float     ## px/s along `heading`.


# --- Virtual: every enemy overrides what makes it different ---

## Moves the enemy one frame; `player_pos` is where the player is.
func update(_delta: float, _player_pos: Vector2) -> void:
	pass


## Radius of the circle used for every hit test and wall push-out.
func hit_radius() -> float:
	return 0.0


## The enemy's base neon color; the root uses it for hit / kill bursts and the kill ring.
func color() -> Color:
	return Color.WHITE


## World-space points the kill burst flies from (e.g. the corners of the shape).
func outline_points() -> PackedVector2Array:
	return PackedVector2Array([pos])


## The enemy is only light: draws its glow on the glow layer.
func draw_glow(_g: GlowCanvas) -> void:
	pass


# --- Shared ---

## Current velocity, px/s; the root leads its aim by it.
func velocity() -> Vector2:
	return Vector2.from_angle(heading) * speed


## Moves to `new_pos` (pushed out of a wall) and reflects the heading off the wall's `normal`, unless it already
## points away from the wall.
func bounce(new_pos: Vector2, normal: Vector2) -> void:
	pos = new_pos
	var dir := Vector2.from_angle(heading)
	if dir.dot(normal) < 0.0:
		heading = dir.bounce(normal).angle()


func overlaps_circle(center: Vector2, radius: float) -> bool:
	var reach := hit_radius() + radius
	return pos.distance_squared_to(center) < reach * reach


## Swept test: true if the segment from `from` to `to`, thickened by `radius`, touches the enemy.
func hits_segment(from: Vector2, to: Vector2, radius: float) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(pos, from, to)
	return pos.distance_to(closest) < hit_radius() + radius


## Applies one hit of `damage` hp; returns true if this hit killed the enemy.
func take_hit(damage := 1) -> bool:
	hp -= damage
	flash = 1.0
	if hp <= 0:
		dead = true
		return true
	return false


func kill() -> void:
	dead = true


## Fades the hit flash out over 1 / `rate` seconds.
func _decay_flash(delta: float, rate: float) -> void:
	flash = maxf(0.0, flash - delta * rate)
