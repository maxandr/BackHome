class_name ToonActor
extends RefCounted
## A character of the family walk cartoon: a faceless neon outline of any shape that acts with its whole body.
## Plain data class (ADR 0001): it walks along the ground toward a target x, leans toward what it looks at,
## nods (the top bends, the base stays) and jumps. Its outline moves with a RingMood through a MoodBlend, so the shared ring emotions
## (joy hops, squash) work on any shape. Draws itself through a passed CanvasItem and knows nothing about the scene.

const OUTLINE_STEP := 3.0           # Outline resample step, so moods deform straight edges smoothly.
const CIRCLE_POINTS := 48
const MOOD_BLEND_TIME := 0.4

const LINE_WIDTH := 3.0
const GLOW_WIDTH := 11.0
const GLOW_ALPHA := 0.22
const HALO_ALPHA := 0.05
const FILL_TINT := 0.08             # How much of the line color tints the body fill.

const WALK_STEP_LENGTH := 26.0      # World units per step.
const WALK_BOB := 0.07              # Step bob, relative to half height.
const WALK_TILT := 0.07             # Step sway, rad.
const WALK_SETTLE := 8.0            # How fast an unfinished step settles after stopping, rad/s.
const LOOK_LEAN := 0.08             # Bend toward what the actor looks at (top shift, relative to height).
const LEAN_EASE := 5.0              # How fast the lean follows, 1/s.
const NOD_TIME := 1.6               # Whole nod: NOD_COUNT bends of the top while the base stays put.
const NOD_COUNT := 3
const NOD_BEND := 0.2               # Top shift toward the facing side at the bottom of a nod, relative to height.
const BEND_DROP := 0.4              # How much the bent top drops, relative to its sideways shift.
const GRAVITY := 1400.0

var pos: Vector2                    ## Feet on the ground.
var facing := 1.0                   ## 1 right, -1 left.
var target_x: float
var speed := 0.0

# Body layout (set from the constructor's `body` dictionary).
var mood_scale := 1.0               ## Mood offsets are tuned for the player ring; scales them to this size.

var _outline: PackedVector2Array
var _bottom: float                  ## Distance from the shape's centre to its lowest point.
var _top: float                     ## Distance from the shape's centre to its highest point.
var _mood: MoodBlend
var _gaze := Callable()             ## Returns the world point to look at; invalid = look ahead.
var _time := 0.0
var _walk_phase := 0.0
var _lean := 0.0
var _jump_y := 0.0
var _jump_v := 0.0
var _nod := 1.0


func _init(outline: PackedVector2Array, start_mood: RingMood, start_pos: Vector2, body: Dictionary) -> void:
	_outline = outline
	_mood = MoodBlend.new(start_mood, MOOD_BLEND_TIME)
	pos = start_pos
	target_x = start_pos.x
	for key: String in body:
		set(key, body[key])
	_top = 0.0
	_bottom = 0.0
	for p in outline:
		_top = maxf(_top, -p.y)
		_bottom = maxf(_bottom, p.y)


# --- Shapes ---

static func circle(radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CIRCLE_POINTS:
		points.append(Vector2.from_angle(TAU * i / CIRCLE_POINTS) * radius)
	return points


## Upright triangle, apex at the top, centred on the middle of its height.
static func triangle(width: float, height: float) -> PackedVector2Array:
	var h := height * 0.5
	var w := width * 0.5
	return _resample(PackedVector2Array([Vector2(0.0, -h), Vector2(w, h), Vector2(-w, h)]))


static func rect(width: float, height: float) -> PackedVector2Array:
	var h := height * 0.5
	var w := width * 0.5
	return _resample(PackedVector2Array([Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h)]))


static func _resample(corners: PackedVector2Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		var steps := maxi(1, ceili(a.distance_to(b) / OUTLINE_STEP))
		for s in steps:
			points.append(a.lerp(b, float(s) / steps))
	return points


# --- Commands ---

func walk_to(x: float, walk_speed: float) -> void:
	target_x = x
	speed = walk_speed


func stop() -> void:
	target_x = pos.x


func set_mood(mood: RingMood) -> void:
	_mood.set_mood(mood)


func look_at(target: Callable) -> void:
	_gaze = target


func look_at_actor(other: ToonActor) -> void:
	_gaze = other.center


func look_ahead() -> void:
	_gaze = Callable()


func nod() -> void:
	_nod = 0.0


func jump(velocity: float) -> void:
	_jump_v = -velocity


# --- Update ---

func update(delta: float) -> void:
	_time += delta
	_mood.advance(delta)
	var dx := target_x - pos.x
	var step := signf(dx) * minf(absf(dx), speed * delta)
	pos.x += step
	if absf(dx) > 0.01:
		_walk_phase = fmod(_walk_phase + absf(step) / WALK_STEP_LENGTH * PI, TAU)
	else:
		# Finish the step instead of snapping: ease to the nearest standing pose.
		_walk_phase = move_toward(_walk_phase, roundf(_walk_phase / PI) * PI, WALK_SETTLE * delta)

	var lean_to := 0.0
	if _gaze.is_valid():
		var gx: float = (_gaze.call() as Vector2).x - pos.x
		if absf(gx) > 1.0:
			facing = signf(gx)
		lean_to = facing * LOOK_LEAN
	elif absf(dx) > 0.01:
		facing = signf(dx)
	_lean = lerpf(_lean, lean_to, 1.0 - exp(-LEAN_EASE * delta))

	if _jump_y < 0.0 or _jump_v < 0.0:
		_jump_v += GRAVITY * delta
		_jump_y += _jump_v * delta
		if _jump_y >= 0.0:
			_jump_y = 0.0
			_jump_v = 0.0

	_nod = minf(1.0, _nod + delta / NOD_TIME)


# --- Geometry ---

func center() -> Vector2:
	var bob := -absf(sin(_walk_phase)) * WALK_BOB * _bottom
	return pos + Vector2(0.0, -_bottom + _jump_y + bob) \
		+ _mood.center_offset(_time) * mood_scale


## Top of the head, where a ball rests.
func top() -> Vector2:
	return center() + Vector2(0.0, -_top)


func color() -> Color:
	return _mood.color()


## 0 upright .. 1 at the bottom of one of the NOD_COUNT nods.
func _nod_amount() -> float:
	return absf(sin(PI * NOD_COUNT * _nod)) if _nod < 1.0 else 0.0


## Top shift relative to height: leaning toward the gaze plus the nod, toward the facing side.
func _bend() -> float:
	return _lean + facing * NOD_BEND * _nod_amount()


func _tilt() -> float:
	return sin(_walk_phase) * WALK_TILT


func _world_outline() -> PackedVector2Array:
	var c := center()
	var tilt := _tilt()
	var height := _top + _bottom
	var bend := _bend()
	var points := PackedVector2Array()
	points.resize(_outline.size() + 1)
	for i in _outline.size():
		var p := _outline[i]
		var offset := _mood.radius_offset(p.angle(), _time) * mood_scale
		var q := p + p.normalized() * offset
		# Bend: the base stays on the ground, higher points shift (and drop) more, like a neck bending.
		var up := clampf((_bottom - p.y) / height, 0.0, 1.0)
		var shift := bend * up * up * height
		q += Vector2(shift, absf(shift) * BEND_DROP)
		points[i] = c + q.rotated(tilt)
	points[_outline.size()] = points[0]
	return points


# --- Drawing ---

func draw_glow(ci: CanvasItem) -> void:
	var col := color()
	ci.draw_polyline(_world_outline(), Color(col, GLOW_ALPHA), GLOW_WIDTH, true)
	ci.draw_circle(center(), (_top + _bottom) * 0.9, Color(col, HALO_ALPHA))


## `backdrop` is the scene's background color: the body is filled with it, lightly tinted, so what is behind
## the figure does not show through.
func draw(ci: CanvasItem, backdrop: Color) -> void:
	var col := color()
	var points := _world_outline()
	ci.draw_colored_polygon(points.slice(0, points.size() - 1), backdrop.lerp(col, FILL_TINT))
	ci.draw_polyline(points, col, LINE_WIDTH, true)
	# Round joints: thick polylines leave notches at sharp corners.
	for p in points:
		ci.draw_circle(p, LINE_WIDTH * 0.5, col, true, -1.0, true)
