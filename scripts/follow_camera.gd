class_name FollowCamera
extends Camera2D
## Camera that eases toward a target the owner passes every frame (`follow`), looks ahead along the target's motion
## and shakes on demand (`shake`). The lead comes from how far the target moved since the last frame, so the owner
## passes only the position. The shake decays by itself and jitters the camera's offset.
## Knows nothing about the map that owns it: the owner adds it as a child and passes in the target.
## The owner calls `follow` from its own `_process`, which runs before this child's.

const SMOOTHING := 6.0       # Camera2D position smoothing speed.
const SHAKE_DECAY := 30.0    # Shake px lost per second.
const LEAD_TIME := 0.35      # The camera looks ahead to where the target will be in this many seconds...
const LEAD_MAX := 160.0      # ...but at most this many screen px ahead (divided by the zoom in world px).
const LEAD_RESPONSE := 3.0   # Per second: how fast the lead follows a change of the target's velocity.

var _shake := 0.0
var _target := Vector2.ZERO
var _last_target := Vector2.ZERO
var _lead := Vector2.ZERO


func _init(start: Vector2, zoom_factor := 1.0) -> void:
	zoom = Vector2(zoom_factor, zoom_factor)
	position_smoothing_enabled = true
	position_smoothing_speed = SMOOTHING
	_place(start)


func _ready() -> void:
	make_current()


func _process(delta: float) -> void:
	_update_lead(delta)
	position = _target + _lead
	_shake = maxf(0.0, _shake - delta * SHAKE_DECAY)
	offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake


## Eases toward `target`, looking ahead along its motion (call every frame).
func follow(target: Vector2) -> void:
	_target = target


## Jumps to `target` at once and stops any lead and shake (a restart).
func snap_to(target: Vector2) -> void:
	_place(target)
	reset_smoothing()
	_shake = 0.0
	offset = Vector2.ZERO


## Shakes by up to `amount` px; a weaker shake never cuts a stronger one short.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _place(target: Vector2) -> void:
	_target = target
	_last_target = target
	_lead = Vector2.ZERO
	position = target


## Eases the lead toward the target's velocity times LEAD_TIME, capped at LEAD_MAX screen px.
func _update_lead(delta: float) -> void:
	if delta <= 0.0:
		return
	var velocity := (_target - _last_target) / delta
	_last_target = _target
	var wanted := (velocity * LEAD_TIME).limit_length(LEAD_MAX / zoom.x)
	_lead = _lead.lerp(wanted, 1.0 - exp(-LEAD_RESPONSE * delta))
