class_name FollowCamera
extends Camera2D
## Camera that eases toward a target the owner passes every frame (`follow`), looks ahead along the target's motion,
## shakes on demand (`shake`), takes directional kicks that spring back (`kick`) and briefly pulls the zoom out
## (`zoom_punch`). The lead comes from how far the target moved since the last frame, so the owner passes only the
## position. The shake, kick and zoom punch settle by themselves; shake and kick move the camera's offset.
## Knows nothing about the map that owns it: the owner adds it as a child and passes in the target.
## The owner calls `follow` from its own `_process`, which runs before this child's.

const SMOOTHING := 6.0       # Camera2D position smoothing speed.
const SHAKE_DECAY := 30.0    # Shake px lost per second.
const LEAD_TIME := 0.35      # The camera looks ahead to where the target will be in this many seconds...
const LEAD_MAX := 160.0      # ...but at most this many screen px ahead (divided by the zoom in world px).
const LEAD_RESPONSE := 3.0   # Per second: how fast the lead follows a change of the target's velocity.
const KICK_STIFFNESS := 160.0   # Spring pulling a kicked offset back to rest (1/s²).
const KICK_DAMPING := 16.0      # Spring damping (1/s); below 2·sqrt(stiffness) it overshoots a little.
const ZOOM_PUNCH_ATTACK := 25.0 # Per second: how fast the view pulls out toward a punch.
const ZOOM_PUNCH_DECAY := 5.0   # Per second: how fast a punch fades back to the base zoom.

var _shake := 0.0
var _target := Vector2.ZERO
var _last_target := Vector2.ZERO
var _lead := Vector2.ZERO
var _base_zoom := 1.0
var _kick := Vector2.ZERO       ## Screen px.
var _kick_vel := Vector2.ZERO
var _punch_goal := 0.0          ## Share of the base zoom to pull out by; decays.
var _punch := 0.0               ## The share applied now; eases toward the goal.


func _init(start: Vector2, zoom_factor := 1.0) -> void:
	_base_zoom = zoom_factor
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
	_update_kick(delta)
	_update_zoom_punch(delta)
	var jitter := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
	offset = jitter + _kick / zoom.x


## Eases toward `target`, looking ahead along its motion (call every frame).
func follow(target: Vector2) -> void:
	_target = target


## Jumps to `target` at once and stops any lead and shake (a restart).
func snap_to(target: Vector2) -> void:
	_place(target)
	reset_smoothing()
	_shake = 0.0
	_kick = Vector2.ZERO
	_kick_vel = Vector2.ZERO
	_punch_goal = 0.0
	_punch = 0.0
	zoom = Vector2(_base_zoom, _base_zoom)
	offset = Vector2.ZERO


## Shakes by up to `amount` px; a weaker shake never cuts a stronger one short.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Jolts the view by a velocity of `impulse` screen px/s; a spring brings it back (with a small overshoot).
func kick(impulse: Vector2) -> void:
	_kick_vel += impulse


## Pulls the view out by `amount` of the base zoom (0.1 = 10 % wider), then eases back; the stronger punch wins.
func zoom_punch(amount: float) -> void:
	_punch_goal = maxf(_punch_goal, amount)


func _update_kick(delta: float) -> void:
	_kick_vel += (-KICK_STIFFNESS * _kick - KICK_DAMPING * _kick_vel) * delta
	_kick += _kick_vel * delta


func _update_zoom_punch(delta: float) -> void:
	_punch = lerpf(_punch, _punch_goal, 1.0 - exp(-ZOOM_PUNCH_ATTACK * delta))
	_punch_goal *= exp(-ZOOM_PUNCH_DECAY * delta)
	var z := _base_zoom * (1.0 - _punch)
	zoom = Vector2(z, z)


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
	var wanted := (velocity * LEAD_TIME).limit_length(LEAD_MAX / _base_zoom)
	_lead = _lead.lerp(wanted, 1.0 - exp(-LEAD_RESPONSE * delta))
