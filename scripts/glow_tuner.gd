extends CanvasLayer
## Autoload (GlowTuner): a drawer that slides out from the left with sliders for every registered glow style and
## the tone mapping exposure, changing them live; Save writes them to GlowStyles.SAVE_PATH, Reset undoes the changes
## since the last save (ADR 0006).
## Opens with its edge tab or the toggle_glow_tuner action (F1).

const LAYER := 100                     # Above every map's HUD.
const PANEL_WIDTH := 320.0
const SLIDE_TIME := 0.2
const TAB_SIZE := Vector2(28.0, 72.0)
const LABEL_WIDTH := 80.0
const VALUE_WIDTH := 48.0
const PANEL_COLOR := Color(0.06, 0.06, 0.1, 0.9)
const PANEL_MARGIN := 10.0
const HEADER_COLOR := Color(0.65, 0.8, 1.0)
const STATUS_OK_COLOR := Color(0.5, 1.0, 0.6)
const STATUS_ERROR_COLOR := Color(1.0, 0.45, 0.4)
## Slider range per style field: (min, max, step). Fields in LOG_FIELDS slide logarithmically: every tenfold
## (0.01..0.1, 0.1..1, 1..10) takes the same slider length, so small values are as easy to set as large ones.
const RANGES: Dictionary[String, Vector3] = {
	"brightness": Vector3(0.01, 20.0, 0.001),
	"core": Vector3(0.05, 20.0, 0.001),
	"reach": Vector3(2.0, 300.0, 0.1),
	"fade": Vector3(0.0, 0.99, 0.01),
	"width": Vector3(0.0, 40.0, 0.5),
}
const EXPOSURE_RANGE := Vector3(0.1, 10.0, 0.001)
const LOG_FIELDS: Array[String] = ["brightness", "core", "reach", "exposure"]

var _drawer: Control
var _tab: Button
var _rows: VBoxContainer
var _status: Label
var _open := false
var _tween: Tween


func _ready() -> void:
	layer = LAYER
	_build_drawer()
	_drawer.position.x = -PANEL_WIDTH
	get_tree().scene_changed.connect(_rebuild_rows)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.TOGGLE_GLOW_TUNER):
		get_viewport().set_input_as_handled()
		_toggle()


func _toggle() -> void:
	_open = not _open
	_tab.text = "<" if _open else ">"
	if _open:
		_rebuild_rows()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_ignore_time_scale()
	_tween.tween_property(_drawer, "position:x", 0.0 if _open else -PANEL_WIDTH, SLIDE_TIME)


# --- Layout ---

func _build_drawer() -> void:
	_drawer = Control.new()
	_drawer.anchor_bottom = 1.0
	_drawer.offset_right = PANEL_WIDTH
	_drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_drawer)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := StyleBoxFlat.new()
	bg.bg_color = PANEL_COLOR
	bg.set_content_margin_all(PANEL_MARGIN)
	panel.add_theme_stylebox_override("panel", bg)
	_drawer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)

	var header := HBoxContainer.new()
	box.add_child(header)
	var title := Label.new()
	title.text = "Neon glow"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var reset := _button("Reset")
	reset.tooltip_text = "Undo the changes since the last save"
	reset.pressed.connect(_reset)
	header.add_child(reset)
	var save := _button("Save")
	save.pressed.connect(_save)
	header.add_child(save)

	_status = Label.new()
	box.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)

	_tab = _button(">")
	_tab.position = Vector2(PANEL_WIDTH, 0.0)
	_tab.size = TAB_SIZE
	for state in ["normal", "hover", "pressed"]:
		_tab.add_theme_stylebox_override(state, bg)
	_tab.pressed.connect(_toggle)
	_drawer.add_child(_tab)


## One slider row per field of every style registered now (the current map's), plus the exposure.
func _rebuild_rows() -> void:
	for child in _rows.get_children():
		child.queue_free()
	_add_header("Tone mapping")
	_add_slider("exposure", GlowStyles.exposure(), EXPOSURE_RANGE, GlowStyles.set_exposure)
	var styles := GlowStyles.registered()
	for name in styles:
		var style := styles[name]
		_add_header(name.capitalize())
		for key in GlowStyles.KEYS:
			_add_slider(key, style.get(key), RANGES[key], func(value: float) -> void:
				style.set(key, value)
				style.refresh())


func _add_header(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", HEADER_COLOR)
	_rows.add_child(label)


func _add_slider(text: String, value: float, range_step: Vector3, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	_rows.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = LABEL_WIDTH
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = range_step.x
	slider.max_value = range_step.y
	slider.step = range_step.z
	slider.exp_edit = text in LOG_FIELDS
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE       # Keep the arrow keys for moving.
	row.add_child(slider)
	var shown := Label.new()
	shown.custom_minimum_size.x = VALUE_WIDTH
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	shown.text = _format(value)
	row.add_child(shown)
	slider.value_changed.connect(func(v: float) -> void:
		on_change.call(v)
		shown.text = _format(v))


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE       # Space and Enter stay game actions.
	return button


func _format(value: float) -> String:
	return "%.3f" % value if value < 1.0 else "%.2f" % value


# --- Save and reset ---

func _reset() -> void:
	GlowStyles.reset()
	_rebuild_rows()
	_status.text = "Reset to the last save"
	_status.add_theme_color_override("font_color", STATUS_OK_COLOR)


func _save() -> void:
	var err := GlowStyles.save()
	if err == OK:
		_status.text = "Saved to %s" % GlowStyles.SAVE_PATH
		_status.add_theme_color_override("font_color", STATUS_OK_COLOR)
	else:
		_status.text = "Save failed: %s" % error_string(err)
		_status.add_theme_color_override("font_color", STATUS_ERROR_COLOR)
