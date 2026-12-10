class_name Player
extends RefCounted
## Player: a blue frame ring around a small character ring (it shows moods), gear modules on a 3D wireframe ship hull
## that turns, rolls and stretches with movement (each module fires its own kind of weapon, the core fires plain bullets), lives,
## a forward dash that rams darts (and shields the ship while it is strong), and a blink while invulnerable. Every layer adds weight (slower) and size (a bigger hit radius): shedding gear
## makes the player smaller and faster but weaker.
## Plain data class (ADR 0001): it gets its input direction, bounds and target state as arguments
## and knows nothing about the root script, the scene tree, the viewport or the enemies.

const COLOR := Color(0.25, 1.0, 1.0)
const FRAME_COLOR := Color(0.2, 0.35, 1.0)

const RADIUS := 9.0                # The frame ring; the hit radius with no layers.
const RING_WIDTH := 2.5            # Solid ring of the emotion lab.
const RING_SEGMENTS := 32
const SPEED := 860.0
const SPEED_PER_LAYER := 0.85      # Move speed factor for each worn layer.
# Inertia: the velocity steers toward the input and, with no input, glides to a stop at FRICTION, so the ship
# coasts after the stick is released (~speed^2 / (2 * FRICTION) px). Steering blends from ACCELERATION (speeding up
# along the motion) to TURN_ACCELERATION (the change points against the motion), so a turn bites instead of skating.
const ACCELERATION := 2600.0       # px/s^2 toward the wanted velocity when the change goes along the motion.
const TURN_ACCELERATION := 8000.0  # px/s^2 when the change points straight against the motion (a reversal).
const FRICTION := 450.0            # px/s^2 of slowdown with no input.
const MAX_LIVES := 5
const INVULN_TIME := 1.5
const BLINK_RATE := 16.0
const FIRE_INTERVAL := 0.22
const MUZZLE_OFFSET := 4.0
# The ship's hull (a 3D wireframe where gear modules are bolted): turns toward the move direction, rolls into turns
# (a real roll of the 3D hull) and stretches along its heading while moving.
const HULL_SCALE := 1.3            # Gear module coordinates to screen px.
const TURN_RATE := 10.0           # rad/s toward the move direction.
const BANK_RESPONSE := 10.0        # Per second: how fast the bank follows the turn.
const MAX_ROLL := 0.45             # rad of roll at full bank (~26°).
const STRETCH := 0.12              # Extra length at full speed.
const STRETCH_THIN := 0.02         # Width lost at full speed.
const STRETCH_RESPONSE := 8.0      # Per second: how fast the stretch follows the speed.
# Dash: a sharp burst forward along the hull's nose. A short wind-up where the speed grows as (t / DASH_WINDUP)^
# DASH_WINDUP_POWER, so the acceleration itself keeps growing and the ship snaps to DASH_SPEED at the end of it;
# then the speed fades by DASH_DECAY (~DASH_SPEED * (DASH_WINDUP / (DASH_WINDUP_POWER + 1) + 1 / DASH_DECAY) px in total).
const DASH_SPEED := 2200.0        # px/s at the dash's peak, added on top of the normal movement.
const DASH_WINDUP := 0.08          # s from the press to the peak speed.
const DASH_WINDUP_POWER := 3.0     # Curve of the wind-up: 1 = constant acceleration, higher = slower start, sharper snap.
const DASH_DECAY := 8.0            # Per second: how fast the dash speed fades after the peak.
const DASH_COOLDOWN := 0.7         # s between dashes.
const BLOCKED_EPSILON := 0.01      # px: a move shorter than asked by more than this was blocked by a wall.
const DASH_STRETCH := 1.5         # Extra stretch target at the dash's peak speed.
const DASH_GLOW_BOOST := 1.5       # The hull glows this much brighter (times the dash strength) while dashing.
# Ramming: while the dash is at least this strong the ship cannot be hit and damages every dart it touches.
const DASH_RAM_MIN_STRENGTH := 0.25
const DASH_RAM_DAMAGE := 2         # Dart hp taken by one ram (once per dart per dash).
const DASH_RAM_REACH := 6.0        # Px added to the hit radius for the ram test.
const CORE_WEAPON :={"interval": FIRE_INTERVAL, "count": 1, "spread": 0.0, "aimed": true, "color": COLOR}

# The character: the inner ring whose outline follows a RingMood, scaled down so it never touches the frame.
const CHARACTER_RADIUS := 5.0
const CHARACTER_POINTS := 24
const CHARACTER_IDLE := {"color": Color(1.0, 0.9, 0.3)}
const MOOD_SCALE := 0.5
const MOOD_BLEND_TIME := 0.2

const GLOW := {"brightness": 4.0, "core": 1.5, "reach": 50.0}   # NeonLine.Style preset: the frame is only light.
const CHARACTER_GLOW := {"brightness": 4.0, "core": 1.2, "reach": 24.0}

static var _glow := GlowStyles.style("player", GLOW)
static var _character_glow := GlowStyles.style("player_character", CHARACTER_GLOW)

## Moods for the root's events; built once and shared.
static var mood_fear := RingMood.new(RingMood.FEAR)
static var mood_joy := RingMood.new(RingMood.JOY)
static var mood_anger := RingMood.new(RingMood.ANGER)
static var _mood_idle := RingMood.new(CHARACTER_IDLE)

var pos: Vector2
var lives := MAX_LIVES
var invuln := INVULN_TIME
var layers: Array[GearLayer] = []   ## Innermost first.
var _core := BulletWeapon.new(CORE_WEAPON)
var _mood := MoodBlend.new(_mood_idle, MOOD_BLEND_TIME)
var _mood_timer := 0.0
var _clock := 0.0
var _heading := -PI * 0.5   ## Hull nose direction, rad; starts pointing up.
var _bank := 0.0            ## -1..1, positive while turning clockwise.
var _stretch := 0.0         ## 0..1, follows the move speed (more while dashing).
var _dash_axis := Vector2.ZERO    ## Dash direction times the share a wall left of it (1 = untouched); zero: no dash.
var _dash_time := INF             ## s since the dash started.
var _dash_cooldown := 0.0
var _velocity := Vector2.ZERO     ## Walk velocity with inertia, px/s (the dash adds on top of it).


## `gear` is a list of GearLayer presets, innermost first; empty for an ungeared ring.
func _init(start: Vector2, gear: Array[Dictionary] = []) -> void:
	pos = start
	for preset in gear:
		layers.append(GearLayer.new(preset))


func is_alive() -> bool:
	return lives > 0


func can_be_hit() -> bool:
	return is_alive() and invuln <= 0.0 and not is_ramming()


## True while the dash is strong enough to ram darts (and shield the ship from them).
func is_ramming() -> bool:
	return is_alive() and dash_strength() >= DASH_RAM_MIN_STRENGTH


## Radius of the ram test around the ship's path.
func ram_radius() -> float:
	return hit_radius() + DASH_RAM_REACH


## Hit radius of the outermost layer, or the frame's with no layers.
func hit_radius() -> float:
	return layers.back().hit_radius if not layers.is_empty() else RADIUS


## The ship's pose: position, heading, roll (bank) and stretch. A fresh object each call, safe to keep as a snapshot.
func pose() -> ShipPose:
	var length := 1.0 + STRETCH * _stretch
	var width := 1.0 - STRETCH_THIN * _stretch
	return ShipPose.new(pos, _heading, _bank * MAX_ROLL, Vector3(length, width, 1.0) * HULL_SCALE)


func speed() -> float:
	return SPEED * pow(SPEED_PER_LAYER, layers.size())


## Hull nose direction as a unit vector.
func forward() -> Vector2:
	return Vector2.from_angle(_heading)


## 0..1: the dash's current speed relative to its peak; 0 when not dashing.
func dash_strength() -> float:
	return _dash_axis.length() * _dash_profile(_dash_time)


## True once the dash is past its wind-up (or there is no dash): from then on it only fades.
func dash_fading() -> bool:
	return _dash_time >= DASH_WINDUP


## Starts a dash along the nose; returns false (no dash) when dead or still on cooldown.
func dash() -> bool:
	if not is_alive() or _dash_cooldown > 0.0:
		return false
	_dash_axis = forward()
	_dash_time = 0.0
	_dash_cooldown = DASH_COOLDOWN
	return true


## 0..1: the dash speed `t` s after the press as a share of DASH_SPEED: the wind-up curve, then the fade.
static func _dash_profile(t: float) -> float:
	if t < DASH_WINDUP:
		return pow(t / DASH_WINDUP, DASH_WINDUP_POWER)
	return exp(-DASH_DECAY * (t - DASH_WINDUP))


## Moves by `move_dir` (length up to 1) and keeps the player inside `bounds`; an empty `bounds` (no area) leaves
## the movement unbounded. With `walls` the player stops at them and slides along them; a dash into a wall fades.
func update(delta: float, move_dir: Vector2, bounds := Rect2(), walls: ArenaWalls = null) -> void:
	invuln = maxf(0.0, invuln - delta)
	_clock += delta
	for layer in layers:
		layer.update(delta)
	_update_mood(delta)
	if not is_alive():
		return
	_steer(delta, move_dir)
	_move(delta, walls)
	_update_dash(delta)
	if bounds.has_area():
		_clamp_to(bounds)
	_update_hull(delta, move_dir)


## Eases the walk velocity toward `move_dir * speed()`: FRICTION without input; with input the rate blends from
## ACCELERATION to TURN_ACCELERATION by how much the needed change points against the current motion.
func _steer(delta: float, move_dir: Vector2) -> void:
	var wanted := move_dir * speed()
	var rate := FRICTION
	if move_dir != Vector2.ZERO:
		var against := clampf(-(wanted - _velocity).normalized().dot(_velocity.normalized()), 0.0, 1.0)
		rate = lerpf(ACCELERATION, TURN_ACCELERATION, against)
	_velocity = _velocity.move_toward(wanted, rate * delta)


## Applies the walk and dash velocity; walls shorten the move, and both velocities keep only the part that was not
## blocked (head-on they stop, glancing they keep the part along the wall).
func _move(delta: float, walls: ArenaWalls) -> void:
	var motion := (_velocity + _dash_axis * DASH_SPEED * _dash_profile(_dash_time)) * delta
	if walls == null:
		pos += motion
		return
	var target := walls.move_circle(pos, motion, hit_radius())
	var moved := target - pos
	if moved.length() < motion.length() - BLOCKED_EPSILON:
		var free := moved.length() > BLOCKED_EPSILON
		_dash_axis = _dash_axis.project(moved) if free else Vector2.ZERO
		_velocity = _velocity.project(moved) if free else Vector2.ZERO
	pos = target


## Keeps the ring inside `bounds`; the velocity into an edge it touches is dropped, so it slides along the edge.
func _clamp_to(bounds: Rect2) -> void:
	var margin := Vector2.ONE * hit_radius()
	var clamped := pos.clamp(bounds.position + margin, bounds.end - margin)
	if clamped.x != pos.x:
		_velocity.x = 0.0
	if clamped.y != pos.y:
		_velocity.y = 0.0
	pos = clamped


## Turns the nose toward the input direction (so it can point away from a slide); the turn speed sets the bank,
## the actual walk speed the stretch.
func _update_hull(delta: float, move_dir: Vector2) -> void:
	var turn := 0.0
	if move_dir != Vector2.ZERO:
		var turned := rotate_toward(_heading, move_dir.angle(), TURN_RATE * delta)
		turn = angle_difference(_heading, turned) / (TURN_RATE * delta)
		_heading = turned
	_bank = lerpf(_bank, turn, 1.0 - exp(-BANK_RESPONSE * delta))
	var stretch_target := minf(1.0, _velocity.length() / speed()) + DASH_STRETCH * dash_strength()
	_stretch = lerpf(_stretch, stretch_target, 1.0 - exp(-STRETCH_RESPONSE * delta))


func _update_dash(delta: float) -> void:
	_dash_time += delta
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)


## Advances every weapon and returns the projectiles due this frame (the core and each layer fire independently;
## a layer fires one volley from each of its muzzles). `aim_dir` is only used when `has_target` is true; a weapon
## with a limited reach also needs a dart in reach of one muzzle (`can_fire`). A layer that fires recoils (`on_fired`).
func fire(delta: float, aim_dir: Vector2, has_target: bool, darts: Array[Dart]) -> Array[Projectile]:
	var volleys: Array[Projectile] = []
	if _core.tick(delta, has_target and _core.can_fire(pos, darts)):
		volleys.append_array(_core.fire(pos, RADIUS + MUZZLE_OFFSET, aim_dir, 0.0, darts))
	var ship := pose()
	for layer in layers:
		var muzzles := layer.muzzle_frames(ship)
		var ready := muzzles.any(func(m: Transform2D) -> bool: return layer.weapon.can_fire(m.origin, darts))
		if layer.weapon.tick(delta, has_target and ready):
			for m in muzzles:
				volleys.append_array(layer.weapon.fire(m.origin, GearLayer.MUZZLE_OFFSET, aim_dir, m.get_rotation(), darts))
			layer.on_fired()
	return volleys


## Drops the outermost layer and returns it, or null if there is none.
func shed() -> GearLayer:
	return layers.pop_back() if not layers.is_empty() else null


## Applies one hit and starts the invulnerability. Breaks the outermost layer and returns it; with no layers
## it costs a life and returns null.
func take_hit() -> GearLayer:
	invuln = INVULN_TIME
	var broken := shed()
	if broken == null:
		lives -= 1
	return broken


## Shows `mood` on the character for `duration` seconds, then returns to the idle mood.
func flash_mood(mood: RingMood, duration: float) -> void:
	_mood.set_mood(mood)
	_mood_timer = duration


func _update_mood(delta: float) -> void:
	_mood.advance(delta)
	if _mood_timer > 0.0:
		_mood_timer -= delta
		if _mood_timer <= 0.0:
			_mood.set_mood(_mood_idle)


## Draws the neon glow of the frame, the character and the layers; draw it on the glow layer.
func draw_glow(ci: CanvasItem) -> void:
	if not _visible():
		return
	NeonLine.halo(ci, NeonLine.circle_points(pos, RADIUS, RING_SEGMENTS), FRAME_COLOR, _glow)
	NeonLine.halo(ci, _character_points(), _mood.color(), _character_glow)
	var ship := pose()
	ShipHull.draw_glow(ci, ship, 1.0 + DASH_GLOW_BOOST * dash_strength())
	for layer in layers:
		layer.draw_glow(ci, ship)


## The character's outline: a ring sampled with the mood's offsets, scaled down for the small ring.
func _character_points() -> PackedVector2Array:
	var center := pos + _mood.center_offset(_clock) * MOOD_SCALE
	var points := PackedVector2Array()
	for i in CHARACTER_POINTS + 1:
		var angle := TAU * i / CHARACTER_POINTS
		var r := CHARACTER_RADIUS + _mood.radius_offset(angle, _clock) * MOOD_SCALE
		points.append(center + Vector2.from_angle(angle) * r)
	return points


func _visible() -> bool:
	return is_alive() and (invuln <= 0.0 or int(invuln * BLINK_RATE) % 2 == 0)
