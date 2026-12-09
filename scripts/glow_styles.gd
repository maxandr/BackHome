class_name GlowStyles
extends RefCounted
## Registry of the neon glow styles by name (ADR 0006). Each element asks for its NeonLine.Style here with its
## const preset as the default; values saved by the in-game glow tuner (SAVE_PATH) override the preset. The tuner
## lists the registered styles, changes them live and saves them, together with the tone mapping exposure.

const SAVE_PATH := "res://data/glow_styles.cfg"
const TONEMAP_SECTION := "tonemap"
const EXPOSURE_KEY := "exposure"
## Style fields the tuner edits and the file saves.
const KEYS: Array[String] = ["brightness", "core", "reach", "fade", "width"]

static var _styles: Dictionary[String, NeonLine.Style] = {}
static var _presets: Dictionary[String, Dictionary] = {}
static var _saved: ConfigFile


## The shared style named `name`, created from `preset` and the saved values on first use.
static func style(name: String, preset: Dictionary) -> NeonLine.Style:
	if _styles.has(name):
		return _styles[name]
	var s := NeonLine.Style.new(preset)
	_styles[name] = s
	_presets[name] = preset
	_apply_saved(name)
	return s


## Undoes the changes since the last save: every registered style and the exposure go back to their saved values,
## or to the const preset where nothing was saved.
static func reset() -> void:
	for name in _styles:
		var s := _styles[name]
		var defaults := NeonLine.Style.new(_presets[name])
		for key in KEYS:
			s.set(key, defaults.get(key))
		_apply_saved(name)
	NeonLine.set_exposure(_saved_values().get_value(TONEMAP_SECTION, EXPOSURE_KEY, NeonLine.EXPOSURE))


## Styles registered so far, by name in registration order.
static func registered() -> Dictionary[String, NeonLine.Style]:
	_saved_values()
	return _styles


## Writes every registered style and the exposure to SAVE_PATH, keeping saved styles of maps not loaded now.
static func save() -> Error:
	var saved := _saved_values()
	for name in _styles:
		for key in KEYS:
			saved.set_value(name, key, _styles[name].get(key))
	saved.set_value(TONEMAP_SECTION, EXPOSURE_KEY, NeonLine.exposure())
	DirAccess.make_dir_recursive_absolute(SAVE_PATH.get_base_dir())
	return saved.save(SAVE_PATH)


## Overrides the style's fields with its saved values and passes them to the shader.
static func _apply_saved(name: String) -> void:
	var saved := _saved_values()
	var s := _styles[name]
	for key in KEYS:
		if saved.has_section_key(name, key):
			s.set(key, saved.get_value(name, key))
	s.refresh()


## Loads SAVE_PATH once (a missing file means no overrides) and applies the saved exposure.
static func _saved_values() -> ConfigFile:
	if _saved == null:
		_saved = ConfigFile.new()
		_saved.load(SAVE_PATH)
		NeonLine.set_exposure(_saved.get_value(TONEMAP_SECTION, EXPOSURE_KEY, NeonLine.EXPOSURE))
	return _saved
