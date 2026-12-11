class_name SideDrawer
extends Control
## A full-height panel that slides in from the left or right screen edge, with a tab sticking out of its inner side
## that opens and closes it. Owners fill `content` and call `toggle()` from their hotkey. Used by the glow tuner
## (left) and the cheats panel (right).

signal toggled(open: bool)

enum Edge { LEFT, RIGHT }

const SLIDE_TIME := 0.2
const TAB_SIZE := Vector2(28.0, 72.0)

var content: VBoxContainer
var tab: Button
var is_open := false

var _edge: Edge
var _width: float
var _shown := 0.0                      # 0 = hidden behind the edge, 1 = fully out.
var _tween: Tween


## `tab_top` is the tab's distance from the top of the screen; `bg_color` and `margin` style the panel and the tab.
func _init(edge: Edge, width: float, tab_top: float, bg_color: Color, margin: float) -> void:
	_edge = edge
	_width = width
	anchor_bottom = 1.0
	anchor_left = 1.0 if edge == Edge.RIGHT else 0.0
	anchor_right = anchor_left
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_set_shown(0.0)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_color
	bg.set_content_margin_all(margin)
	panel.add_theme_stylebox_override("panel", bg)
	add_child(panel)
	content = VBoxContainer.new()
	panel.add_child(content)

	tab = Button.new()
	tab.focus_mode = Control.FOCUS_NONE       # Space and Enter stay game actions.
	tab.position = Vector2(width if edge == Edge.LEFT else -TAB_SIZE.x, tab_top)
	tab.size = TAB_SIZE
	for state in ["normal", "hover", "pressed"]:
		tab.add_theme_stylebox_override(state, bg)
	tab.pressed.connect(toggle)
	add_child(tab)
	_update_tab_text()


func toggle() -> void:
	is_open = not is_open
	_update_tab_text()
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_ignore_time_scale()
	_tween.tween_method(_set_shown, _shown, 1.0 if is_open else 0.0, SLIDE_TIME)
	toggled.emit(is_open)


## Offsets from the anchored edge, so the drawer stays at its edge when the window is resized.
func _set_shown(shown: float) -> void:
	_shown = shown
	var hidden := _width * (1.0 - shown)
	if _edge == Edge.LEFT:
		offset_left = -hidden
		offset_right = offset_left + _width
	else:
		offset_right = hidden
		offset_left = offset_right - _width


## The arrow points the way the drawer will move.
func _update_tab_text() -> void:
	var points_out := not is_open
	tab.text = ">" if points_out == (_edge == Edge.LEFT) else "<"
