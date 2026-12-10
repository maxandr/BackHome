extends CanvasLayer
## Autoload (DebugControls): debug game speed and view zoom on every map, with a readout at the top right.
## Mouse wheel changes the game speed (Engine.time_scale), a wheel click sets it back to 1; with Shift the wheel
## zooms the view about the screen center and Shift + wheel click sets the zoom back to 1 (actions time_scale_* and
## zoom_*, ADR 0002). The zoom is applied on top of whatever the map's camera set, so maps need no changes.

const LAYER := 100                     # Above every map's HUD, like the glow tuner.
## Runs after the maps and their cameras, so the zoom wraps the canvas transform they set this frame.
const PROCESS_PRIORITY := 1000
const SPEED_STEPS: Array[float] = [0.05, 0.1, 0.25, 0.5, 0.75, 1.0, 1.5, 2.0, 3.0, 4.0, 6.0, 8.0]
const ZOOM_STEP := 1.15                # Zoom factor per wheel notch.
const ZOOM_MIN := 0.1
const ZOOM_MAX := 8.0
const READOUT_MARGIN := 12.0
const READOUT_FONT_SIZE := 16
const READOUT_COLOR := Color(0.75, 0.9, 1.0)
const READOUT_CHANGED_COLOR := Color(1.0, 0.8, 0.35)  # Speed or zoom away from 1.
const READOUT_BG := Color(0.04, 0.04, 0.08, 0.7)
const READOUT_PADDING := 8.0

var _speed_index := SPEED_STEPS.find(1.0)
var _zoom := 1.0
var _base := Transform2D.IDENTITY      # The canvas transform the map or its camera set.
var _applied := Transform2D.IDENTITY   # What this script last wrote, to tell it apart from a camera update.
var _readout: Label


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = PROCESS_PRIORITY
	_build_readout()
	get_tree().scene_changed.connect(_on_scene_changed)


func _unhandled_input(event: InputEvent) -> void:
	# Exact match: the plain wheel actions must not fire while Shift is held, and the other way round.
	if event.is_action_pressed(InputActions.TIME_SCALE_UP, false, true):
		_set_speed_index(_speed_index + 1)
	elif event.is_action_pressed(InputActions.TIME_SCALE_DOWN, false, true):
		_set_speed_index(_speed_index - 1)
	elif event.is_action_pressed(InputActions.TIME_SCALE_RESET, false, true):
		_set_speed_index(SPEED_STEPS.find(1.0))
	elif event.is_action_pressed(InputActions.ZOOM_IN, false, true):
		_zoom = clampf(_zoom * ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
	elif event.is_action_pressed(InputActions.ZOOM_OUT, false, true):
		_zoom = clampf(_zoom / ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
	elif event.is_action_pressed(InputActions.ZOOM_RESET, false, true):
		_zoom = 1.0
	else:
		return
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	_apply_zoom()
	_update_readout()


# --- Speed ---

func _set_speed_index(index: int) -> void:
	_speed_index = clampi(index, 0, SPEED_STEPS.size() - 1)
	Engine.time_scale = SPEED_STEPS[_speed_index]


# --- Zoom ---

## A camera rewrites the canvas transform every frame; a map without one leaves it alone. Whatever differs from
## what this script wrote last frame is the new base, and the zoom is wrapped around it.
func _apply_zoom() -> void:
	var viewport := get_viewport()
	if viewport.canvas_transform != _applied:
		_base = viewport.canvas_transform
	var center := viewport.get_visible_rect().size * 0.5
	var zoom := Transform2D(0.0, Vector2(_zoom, _zoom), 0.0, center - center * _zoom)
	_applied = zoom * _base
	viewport.canvas_transform = _applied


func _on_scene_changed() -> void:
	_base = get_viewport().canvas_transform
	_applied = _base


# --- Readout ---

func _build_readout() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # Widens to the left as the text grows.
	panel.offset_left = -READOUT_MARGIN
	panel.offset_right = -READOUT_MARGIN
	panel.offset_top = READOUT_MARGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = READOUT_BG
	bg.set_content_margin_all(READOUT_PADDING)
	panel.add_theme_stylebox_override("panel", bg)
	add_child(panel)

	_readout = Label.new()
	_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_readout.add_theme_font_size_override("font_size", READOUT_FONT_SIZE)
	panel.add_child(_readout)


func _update_readout() -> void:
	var speed := SPEED_STEPS[_speed_index]
	_readout.text = "speed x%.2f   [wheel, click = 1]\nzoom x%.2f   [Shift + wheel, click = 1]\nfps %d" % [
		speed, _zoom, Engine.get_frames_per_second()]
	var changed := not is_equal_approx(speed, 1.0) or not is_equal_approx(_zoom, 1.0)
	_readout.add_theme_color_override("font_color", READOUT_CHANGED_COLOR if changed else READOUT_COLOR)
