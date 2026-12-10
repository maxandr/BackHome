class_name FollowCamera
extends Camera2D
## Camera that eases toward a target the owner passes every frame (`follow`) and shakes on demand (`shake`).
## The shake decays by itself and jitters the camera's offset, so the followed position stays exact.
## Knows nothing about the map that owns it: the owner adds it as a child and passes in the target.

const SMOOTHING := 6.0       # Camera2D position smoothing speed.
const SHAKE_DECAY := 30.0    # Shake px lost per second.

var _shake := 0.0


func _init(start: Vector2, zoom_factor := 1.0) -> void:
	position = start
	zoom = Vector2(zoom_factor, zoom_factor)
	position_smoothing_enabled = true
	position_smoothing_speed = SMOOTHING


func _ready() -> void:
	make_current()


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * SHAKE_DECAY)
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake


## Eases toward `target` (call every frame).
func follow(target: Vector2) -> void:
	position = target


## Jumps to `target` at once and stops any shake (a restart).
func snap_to(target: Vector2) -> void:
	position = target
	reset_smoothing()
	_shake = 0.0
	offset = Vector2.ZERO


## Shakes by up to `amount` px; a weaker shake never cuts a stronger one short.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)
