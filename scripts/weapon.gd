class_name Weapon
extends RefCounted
## Base of every weapon: a fire timer and a `fire` that makes the projectiles of one volley.
## A new kind of weapon is a subclass (its pattern and its `Projectile` subclass), not a branch in existing code
## (ADR 0007). Plain data class (ADR 0001): it gets the aim and the targets as arguments and knows nothing about
## the root script.

## Presets. Keys are the member names (subclasses add their own); "kind" names the class and is skipped here.
var interval := 0.3          ## Seconds between volleys.
var color := Color.WHITE
var timer := 0.0


func _init(preset: Dictionary) -> void:
	for key: String in preset:
		if key != "kind":
			set(key, preset[key])


## Advances the timer; returns true when a volley is due this frame.
## The remainder carries over, so the fire rate does not depend on the frame rate.
func tick(delta: float, has_target: bool) -> bool:
	timer -= delta
	if not has_target:
		timer = maxf(timer, 0.0)
		return false
	if timer <= 0.0:
		timer += interval
		return true
	return false


## Whether a volley makes sense now (a weapon with a limited reach needs an enemy in it).
func can_fire(_origin: Vector2, _enemies: Array[Enemy]) -> bool:
	return true


## The projectiles of one volley fired from `origin`, starting `muzzle_radius` away. `aim_dir` is the (led)
## direction to the target, `base_angle` the muzzle's firing direction.
func fire(_origin: Vector2, _muzzle_radius: float, _aim_dir: Vector2, _base_angle: float,
		_enemies: Array[Enemy]) -> Array[Projectile]:
	return []
