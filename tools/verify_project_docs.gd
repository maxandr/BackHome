extends SceneTree
## Documentation check. Run headless:
##   godot --path . --headless --script res://tools/verify_project_docs.gd
## Checks every Markdown file for broken relative links and missing #sections, and that every
## .gd script and .tscn scene is linked from a document reachable from Docs/ProjectMap.md.
## Exits with code 1 if anything is wrong.

const ENTRY_DOC := "Docs/ProjectMap.md"
const COVERED_EXTENSIONS := ["gd", "tscn"]

var _root := ""
var _link_re := RegEx.new()
var _heading_re := RegEx.new()
var _slug_strip_re := RegEx.new()
var _errors: Array[String] = []


func _init() -> void:
	_root = ProjectSettings.globalize_path("res://").simplify_path()
	_link_re.compile("\\[[^\\]]*\\]\\(([^)\\s]+)\\)")
	_heading_re.compile("^#{1,6}\\s+(.+?)\\s*#*\\s*$")
	_slug_strip_re.compile("[^\\p{L}\\p{N}\\- _]")

	var docs := _find_files(_root, ["md"])
	for doc in docs:
		_check_links(doc)

	var linked := _reachable_targets(_root.path_join(ENTRY_DOC))
	for file in _find_files(_root, COVERED_EXTENSIONS):
		if not linked.has(file):
			_errors.append("Not in any catalog reachable from %s: %s" % [ENTRY_DOC, _rel(file)])

	if _errors.is_empty():
		print("Documentation check passed: %d documents." % docs.size())
		quit(0)
	else:
		for e in _errors:
			printerr(e)
		printerr("Documentation check failed: %d problem(s)." % _errors.size())
		quit(1)


# --- Links ----------------------------------------------------------------

## Returns [target_path, anchor] pairs for the relative links in a Markdown file.
func _links(doc: String) -> Array:
	var result := []
	var in_fence := false
	for line in FileAccess.get_file_as_string(doc).split("\n"):
		if line.strip_edges().begins_with("```"):
			in_fence = not in_fence
			continue
		if in_fence:
			continue
		for m in _link_re.search_all(line):
			var url := m.get_string(1)
			if url.contains("://") or url.begins_with("mailto:"):
				continue
			var anchor := ""
			var hash := url.find("#")
			if hash >= 0:
				anchor = url.substr(hash + 1)
				url = url.substr(0, hash)
			var target := doc if url.is_empty() else doc.get_base_dir().path_join(url.uri_decode()).simplify_path()
			result.append([target, anchor])
	return result


func _check_links(doc: String) -> void:
	for link in _links(doc):
		var target: String = link[0]
		var anchor: String = link[1]
		if not FileAccess.file_exists(target) and not DirAccess.dir_exists_absolute(target):
			_errors.append("%s: broken link to %s" % [_rel(doc), _rel(target)])
		elif not anchor.is_empty() and target.get_extension() == "md" and not _anchors(target).has(anchor):
			_errors.append("%s: missing section #%s in %s" % [_rel(doc), anchor, _rel(target)])


func _anchors(doc: String) -> Array[String]:
	var result: Array[String] = []
	var in_fence := false
	for line in FileAccess.get_file_as_string(doc).split("\n"):
		if line.strip_edges().begins_with("```"):
			in_fence = not in_fence
			continue
		var m := _heading_re.search(line) if not in_fence else null
		if m:
			var slug := _slug_strip_re.sub(m.get_string(1).to_lower(), "", true).replace(" ", "-")
			result.append(slug)
	return result


## Every file linked from a document reachable from the entry document.
func _reachable_targets(entry: String) -> Dictionary:
	var linked := {}
	var visited := {}
	var queue: Array[String] = [entry]
	while not queue.is_empty():
		var doc: String = queue.pop_back()
		if visited.has(doc) or not FileAccess.file_exists(doc):
			continue
		visited[doc] = true
		for link in _links(doc):
			var target: String = link[0]
			linked[target] = true
			if target.get_extension() == "md":
				queue.append(target)
	return linked


# --- Files ----------------------------------------------------------------

## Files with the given extensions, skipping hidden folders such as .godot and .git.
func _find_files(dir: String, extensions: Array) -> Array[String]:
	var result: Array[String] = []
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			result.append_array(_find_files(dir.path_join(sub), extensions))
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in extensions:
			result.append(dir.path_join(file))
	return result


func _rel(path: String) -> String:
	return path.trim_prefix(_root).trim_prefix("/")
