extends Node
## Autoload (MapSwitcher): switches the current map on the map_* actions (numpad 1, 2, ...; ADR 0002, ADR 0004).
## A new map is a new entry in MAPS plus its Input Map action.

const MAPS: Dictionary[StringName, String] = {
	InputActions.MAP_1: "res://2dScene.tscn",
	InputActions.MAP_2: "res://emotion_lab.tscn",
	InputActions.MAP_3: "res://family_walk.tscn",
	InputActions.MAP_4: "res://neon_tunnel.tscn",
	InputActions.MAP_5: "res://ship_gallery.tscn",
}


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in MAPS:
		if event.is_action_pressed(action):
			get_viewport().set_input_as_handled()
			_open(MAPS[action])
			return


func _open(path: String) -> void:
	var current := get_tree().current_scene
	if current != null and current.scene_file_path == path:
		return
	get_tree().change_scene_to_file(path)
