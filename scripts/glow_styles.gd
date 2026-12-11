extends Node
## Autoload: registry of the neon glow styles by name (ADR 0006). Each element asks for its NeonLine.Style here with
## its const preset as the default; values saved by the in-game glow tuner (SAVE_PATH) override the preset. The tuner
## lists the registered styles, changes them live and saves them, together with the tone mapping exposure. It also
## owns the one tone mapping material shared by every map. As an autoload it is freed at exit with what it holds.

const SAVE_PATH := "res://data/glow_styles.cfg"
const TONEMAP_SECTION := "tonemap"
const EXPOSURE_KEY := "exposure"
## Style fields the tuner edits and the file saves.
const KEYS: Array[String] = ["brightness", "core", "reach", "fade", "width"]

var _styles: Dictionary[String, NeonLine.Style] = {}
var _presets: Dictionary[String, Dictionary] = {}
var _saved: ConfigFile
## One tone mapping material shared by every map, so an exposure change applies everywhere.
var _tonemap: ShaderMaterial


## The shared style named `name`, created from `preset` and the saved values on first use.
func style(name: String, preset: Dictionary) -> NeonLine.Style:
	if _styles.has(name):
		return _styles[name]
	var s := NeonLine.Style.new(preset)
	_styles[name] = s
	_presets[name] = preset
	_apply_saved(name)
	return s


## Undoes the changes since the last save: every registered style and the exposure go back to their saved values,
## or to the const preset where nothing was saved.
func reset() -> void:
	for name in _styles:
		var s := _styles[name]
		var defaults := NeonLine.Style.new(_presets[name])
		for key in KEYS:
			s.set(key, defaults.get(key))
		_apply_saved(name)
	set_exposure(_saved_values().get_value(TONEMAP_SECTION, EXPOSURE_KEY, NeonLine.EXPOSURE))


## Styles registered so far, by name in registration order.
func registered() -> Dictionary[String, NeonLine.Style]:
	_saved_values()
	return _styles


## Writes every registered style and the exposure to SAVE_PATH, keeping saved styles of maps not loaded now.
func save() -> Error:
	var saved := _saved_values()
	for name in _styles:
		for key in KEYS:
			saved.set_value(name, key, _styles[name].get(key))
	saved.set_value(TONEMAP_SECTION, EXPOSURE_KEY, exposure())
	DirAccess.make_dir_recursive_absolute(SAVE_PATH.get_base_dir())
	return saved.save(SAVE_PATH)


## The tone mapping material for `NeonLine.add_glow`, created on first use.
func tonemap_material() -> ShaderMaterial:
	if _tonemap == null:
		_tonemap = ShaderMaterial.new()
		_tonemap.shader = NeonLine.TONEMAP_SHADER
		_tonemap.set_shader_parameter("exposure", NeonLine.EXPOSURE)
		_saved_values()
	return _tonemap


func exposure() -> float:
	return tonemap_material().get_shader_parameter("exposure")


func set_exposure(value: float) -> void:
	tonemap_material().set_shader_parameter("exposure", value)


## Overrides the style's fields with its saved values and passes them to the shader.
func _apply_saved(name: String) -> void:
	var saved := _saved_values()
	var s := _styles[name]
	for key in KEYS:
		if saved.has_section_key(name, key):
			s.set(key, saved.get_value(name, key))
	s.refresh()


## Loads SAVE_PATH once (a missing file means no overrides) and applies the saved exposure.
func _saved_values() -> ConfigFile:
	if _saved == null:
		_saved = ConfigFile.new()
		_saved.load(SAVE_PATH)
		set_exposure(_saved.get_value(TONEMAP_SECTION, EXPOSURE_KEY, NeonLine.EXPOSURE))
	return _saved
