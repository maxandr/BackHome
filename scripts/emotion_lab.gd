extends Node2D
## Emotion lab: a separate map with only the player ring, the camera zoomed in on it (the ring keeps its
## normal size). The ring is plain by default or shows one of three emotions as waves along its outline.
## Move: WASD / arrows / gamepad. 1 neutral, 2 fear, 3 joy, 4 anger (gamepad A / X / Y / B);
## Input Map actions (ADR 0002).

const MAP_SIZE := Vector2(1600.0, 1000.0)
const CAMERA_ZOOM := 3.5
const CAMERA_SMOOTHING := 6.0
const BG_COLOR := Color(0.015, 0.01, 0.035)

const RING_POINTS := 128
const MOOD_BLEND_TIME := 0.35

var _camera: Camera2D
var _player: Player
var _moods: Dictionary[StringName, RingMood] = {}
var _mood: RingMood
var _prev_mood: RingMood
var _blend := 1.0
var _time := 0.0

# Ring shape for this frame: computed in _process, read by _draw.
var _ring_dirs := PackedVector2Array()
var _ring_radii := PackedFloat32Array()
var _ring_center := Vector2.ZERO
var _ring_color := Color.WHITE


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)

	_moods = {
		InputActions.EMOTION_NEUTRAL: RingMood.new(RingMood.NEUTRAL),
		InputActions.EMOTION_FEAR: RingMood.new(RingMood.FEAR),
		InputActions.EMOTION_JOY: RingMood.new(RingMood.JOY),
		InputActions.EMOTION_ANGER: RingMood.new(RingMood.ANGER),
	}
	_mood = _moods[InputActions.EMOTION_NEUTRAL]
	_prev_mood = _mood

	_ring_dirs.resize(RING_POINTS + 1)
	_ring_radii.resize(RING_POINTS + 1)
	for i in RING_POINTS + 1:
		_ring_dirs[i] = Vector2.from_angle(TAU * i / RING_POINTS)

	_player = Player.new(MAP_SIZE * 0.5)
	_build_camera()
	_update_ring()


func _build_camera() -> void:
	_camera = Camera2D.new()
	_camera.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = CAMERA_SMOOTHING
	_camera.position = _player.pos
	add_child(_camera)
	_camera.make_current()


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in _moods:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			_set_mood(_moods[action])
			return


func _set_mood(mood: RingMood) -> void:
	if mood == _mood:
		return
	_prev_mood = _mood
	_mood = mood
	_blend = 0.0


func _process(delta: float) -> void:
	_time += delta
	_player.update(delta, InputActions.move_vector(), Rect2(Vector2.ZERO, MAP_SIZE))
	_camera.position = _player.pos
	_blend = minf(1.0, _blend + delta / MOOD_BLEND_TIME)
	_update_ring()
	queue_redraw()


## Samples the outline of both moods and cross-fades them while a mood change is blending in.
func _update_ring() -> void:
	var w := smoothstep(0.0, 1.0, _blend)
	_ring_center = _player.pos + _prev_mood.center_offset(_time).lerp(_mood.center_offset(_time), w)
	for i in RING_POINTS + 1:
		var angle := TAU * i / RING_POINTS
		var offset := lerpf(_prev_mood.radius_offset(angle, _time), _mood.radius_offset(angle, _time), w)
		_ring_radii[i] = Player.RADIUS + offset
	_ring_color = _prev_mood.color.lerp(_mood.color, w)


## The ring is a band of quads laid along the radius, so sharp waves have no polyline joint artifacts.
func _draw() -> void:
	var h := Player.RING_WIDTH * 0.5
	var c := _ring_center
	for i in RING_POINTS:
		var d0 := _ring_dirs[i]
		var d1 := _ring_dirs[i + 1]
		var r0 := _ring_radii[i]
		var r1 := _ring_radii[i + 1]
		draw_colored_polygon(PackedVector2Array([
			c + d0 * (r0 - h), c + d0 * (r0 + h), c + d1 * (r1 + h), c + d1 * (r1 - h),
		]), _ring_color)
