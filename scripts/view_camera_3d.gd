class_name ViewCamera3D
extends Camera3D
## A perspective camera looking straight down at the arena's ground plane (y = 0), placed so the plane shows exactly
## the 2D view rect. The 2D `FollowCamera` stays the view's driver (follow, shake, zoom, the debug zoom): this camera
## only follows the viewport's canvas transform. Screen-right is +X and screen-down is +Z, the 2D +y.

const FOV := 40.0           # Degrees of vertical field of view.
const NEAR := 1.0
const FAR_MARGIN := 500.0   # The far plane lies this far beyond the ground (twice the camera's height away).


func _init() -> void:
	fov = FOV
	keep_aspect = Camera3D.KEEP_HEIGHT
	near = NEAR


func _enter_tree() -> void:
	# Runs after every _process, the 2D camera's smoothing and the debug zoom, so this camera is never a frame behind
	# the canvas transform. Anything else that reads the view rect in _process (the grid, the billboards' view_origin)
	# still uses the rect from that _process.
	RenderingServer.frame_pre_draw.connect(_sync_to_canvas)
	_sync_to_canvas()


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_sync_to_canvas)


func _sync_to_canvas() -> void:
	var viewport := get_viewport()
	if viewport == null:
		return
	var view := viewport.canvas_transform.affine_inverse() * viewport.get_visible_rect()
	var eye := eye_for(view)
	far = eye.y * 2.0 + FAR_MARGIN
	global_transform = Transform3D(Basis.looking_at(Vector3.DOWN, Vector3(0, 0, -1)), eye)


## The camera position that shows the ground plane as exactly the 2D `view` rect.
static func eye_for(view: Rect2) -> Vector3:
	var center := view.get_center()
	return Vector3(center.x, view.size.y * 0.5 / tan(deg_to_rad(FOV) * 0.5), center.y)
