class_name Dart
extends Enemy
## Dart enemy (an `Enemy`): an arrowhead that circles the player and periodically dives in.
## Plain data class (ADR 0001, ADR 0003): it updates, collides and draws itself through a passed GlowCanvas
## and knows nothing about the root script, the scene tree or the viewport.

const COLOR := Color(1.0, 0.1, 0.28)
const SPINE_COLOR := Color(1.0, 0.6, 0.7)

const DART_SIZE := 13.0
const HIT_RADIUS := 10.0
const MAX_HP := 3

# Local shape, nose along +X, half-length 1.0; scaled by DART_SIZE.
const SHAPE: PackedVector2Array = [
	Vector2(1.0, 0.0), # nose
	Vector2(-1.0, -0.7), # left wing
	Vector2(-0.6, 0.0), # rear notch
	Vector2(-1.0, 0.7), # right wing
]
const NOTCH_INDEX := 2
const SPINE_TIP := Vector2(0.6, 0.0)

const SPEED_MIN := 200.0
const SPEED_MAX := 260.0
const TURN_RATE_MIN := 2.0
const TURN_RATE_MAX := 3.0
const ORBIT_SPEED_MIN := 0.4
const ORBIT_SPEED_MAX := 0.9
const ORBIT_RADIUS_MIN := 180.0
const ORBIT_RADIUS_MAX := 320.0
const START_TIME_MAX := 10.0

# Orbit radius scale: DIVE_MIN at the tightest point of the dive cycle, DIVE_MIN + DIVE_RANGE at the widest.
const DIVE_MIN := 0.1
const DIVE_RANGE := 0.9
const DIVE_FREQ := 0.35

const FLASH_DECAY := 5.0
const FLASH_WHITEN := 0.7

# Neon glow (NeonLine.Style presets: brightness, core px, reach px, optional fade). The dart is hollow: only light.
const OUTLINE_GLOW := {"brightness": 4.0, "core": 1.5, "reach": 60.0}
const SPINE_GLOW := {"brightness": 3.0, "core": 1.0, "reach": 30.0}

var _outline_glow := GlowStyles.style("dart_outline", OUTLINE_GLOW)
var _spine_glow := GlowStyles.style("dart_spine", SPINE_GLOW)
## NeonLine halo of the outline in local space (nose along +X). Every dart has the same rigid shape, so it is
## built once and drawn moved and turned to the dart.
var _local_halo: NeonLine.HaloShape

var turn_rate: float
var orbit_angle: float
var orbit_speed: float
var orbit_radius: float
var phase: float
var time: float


func _init(start: Vector2, start_heading: float, speed_bonus: float) -> void:
	pos = start
	hp = MAX_HP
	heading = start_heading
	speed = randf_range(SPEED_MIN, SPEED_MAX) + speed_bonus
	turn_rate = randf_range(TURN_RATE_MIN, TURN_RATE_MAX)
	orbit_angle = randf() * TAU
	orbit_speed = randf_range(ORBIT_SPEED_MIN, ORBIT_SPEED_MAX) * (1.0 if randf() < 0.5 else -1.0)
	orbit_radius = randf_range(ORBIT_RADIUS_MIN, ORBIT_RADIUS_MAX)
	phase = randf() * TAU
	time = randf() * START_TIME_MAX


func update(delta: float, player_pos: Vector2) -> void:
	time += delta
	_decay_flash(delta, FLASH_DECAY)
	orbit_angle += orbit_speed * delta

	# Circle around the player, periodically tightening the orbit to dive in.
	var dive := DIVE_MIN + DIVE_RANGE * (sin(time * DIVE_FREQ + phase) + 1.0) * 0.5
	var target := player_pos + Vector2.from_angle(orbit_angle) * orbit_radius * dive
	heading = rotate_toward(heading, (target - pos).angle(), turn_rate * delta)
	pos += velocity() * delta


## World-space polygon of the dart (open: the first point is not repeated).
func outline_points() -> PackedVector2Array:
	var points := PackedVector2Array()
	for p in SHAPE:
		points.append(_to_world(p))
	return points


## The dart is only light: its outline and spine glow on the glow layer.
func draw_glow(g: GlowCanvas) -> void:
	if _local_halo == null:
		var local := PackedVector2Array()
		for p in SHAPE:
			local.append(p * DART_SIZE)
		_local_halo = NeonLine.halo_shape(_closed(local), _outline_glow)
	g.set_transform(Transform2D(heading, pos))
	NeonLine.draw_halo(g, _local_halo, _outline_color(), _outline_glow)
	g.set_transform(Transform2D.IDENTITY)
	var spine := PackedVector2Array([_to_world(SHAPE[NOTCH_INDEX]), _to_world(SPINE_TIP)])
	NeonLine.halo(g, spine, SPINE_COLOR.lerp(Color.WHITE, flash), _spine_glow)


func _outline_color() -> Color:
	return COLOR.lerp(Color.WHITE, flash * FLASH_WHITEN)


func _to_world(local: Vector2) -> Vector2:
	return pos + (local * DART_SIZE).rotated(heading)


func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var closed := points.duplicate()
	closed.append(points[0])
	return closed


func hit_radius() -> float:
	return HIT_RADIUS


func color() -> Color:
	return COLOR
