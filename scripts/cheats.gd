extends CanvasLayer
## Autoload (Cheats): debug cheats on every map, in a drawer that slides out from the right edge (its tab or the
## toggle_cheats action, F3). Each row is a checkbox with the cheat's hotkey; the hotkey works with the drawer closed,
## and the tab turns highlighted while any cheat is on. A cheat is an entry in CHEATS (its Input Map action and a
## label); a map asks `is_on(action)` where the cheat applies. States persist across map switches.

const LAYER := 100                     # Above every map's HUD, like the glow tuner and the debug readout.
## Each cheat: its toggle action (InputActions.CHEAT_*) and the label shown in the drawer.
const CHEATS: Array[Dictionary] = [
	{"action": InputActions.CHEAT_NO_FIRE, "label": "Player never fires"},
]
const PANEL_WIDTH := 280.0
const PANEL_MARGIN := 10.0
const PANEL_COLOR := Color(0.06, 0.06, 0.1, 0.9)
const TAB_TOP := 120.0                 # Below the debug readout at the top right.
const TITLE_COLOR := Color(0.65, 0.8, 1.0)
const OFF_COLOR := Color(0.75, 0.8, 0.9)
const ON_COLOR := Color(1.0, 0.8, 0.35)
const HOTKEY_COLOR := Color(0.5, 0.55, 0.65)

var _drawer: SideDrawer
var _on: Dictionary[StringName, bool] = {}
var _boxes: Dictionary[StringName, CheckBox] = {}


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	for cheat in CHEATS:
		_on[cheat.action] = false
	_build_drawer()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.TOGGLE_CHEATS):
		get_viewport().set_input_as_handled()
		_drawer.toggle()
		return
	for cheat in CHEATS:
		if event.is_action_pressed(cheat.action):
			get_viewport().set_input_as_handled()
			_set_on(cheat.action, not _on[cheat.action])
			return


func is_on(action: StringName) -> bool:
	return _on.get(action, false)


func _set_on(action: StringName, on: bool) -> void:
	_on[action] = on
	var box := _boxes[action]
	box.set_pressed_no_signal(on)
	_paint(box, on)
	_paint(_drawer.tab, _on.values().has(true))


# --- Layout ---

func _build_drawer() -> void:
	_drawer = SideDrawer.new(SideDrawer.Edge.RIGHT, PANEL_WIDTH, TAB_TOP, PANEL_COLOR, PANEL_MARGIN)
	add_child(_drawer)
	_paint(_drawer.tab, false)
	var title := Label.new()
	title.text = "Cheats"
	title.add_theme_color_override("font_color", TITLE_COLOR)
	_drawer.content.add_child(title)
	for cheat in CHEATS:
		_add_row(cheat)


func _add_row(cheat: Dictionary) -> void:
	var row := HBoxContainer.new()
	_drawer.content.add_child(row)
	var box := CheckBox.new()
	box.text = cheat.label
	box.focus_mode = Control.FOCUS_NONE       # Space and Enter stay game actions.
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.toggled.connect(func(on: bool) -> void: _set_on(cheat.action, on))
	row.add_child(box)
	_boxes[cheat.action] = box
	_paint(box, false)
	var hotkey := Label.new()
	hotkey.text = "[%s]" % InputActions.binding_text(cheat.action)
	hotkey.add_theme_color_override("font_color", HOTKEY_COLOR)
	row.add_child(hotkey)


func _paint(button: Button, on: bool) -> void:
	var color := ON_COLOR if on else OFF_COLOR
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, color)
