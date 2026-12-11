class_name ShipPose
extends RefCounted
## The ship's pose for one frame: position, heading, roll and local scale; projects ship-local 3D points to the
## screen (the camera looks straight down, slight perspective) and shades strokes by depth.
## Local axes: +x = nose, +y = starboard, +z = up toward the camera.

const PERSPECTIVE := 0.006   # Extra size per px of height toward the camera.
const DEPTH_RANGE := 16.0    # Px below the hull plane at which a stroke reaches DEPTH_DIM.
const DEPTH_DIM := 0.5     # Brightness of strokes turned away (underside, the lowered side).

var origin: Vector2
var heading: float           ## rad, screen angle of the nose.
var roll: float              ## rad, positive leans into a clockwise turn (local up tilts toward +y).
var scale: Vector3           ## Local scale (length, width, height) in px per unit, applied before rotation.


func _init(origin_: Vector2, heading_: float, roll_: float, scale_: Vector3) -> void:
	origin = origin_
	heading = heading_
	roll = roll_
	scale = scale_


## A ship-local point in px relative to the origin; z is the height toward the camera.
func rotate(p: Vector3) -> Vector3:
	var s := p * scale
	var y1 := s.y * cos(roll) + s.z * sin(roll)
	var z1 := -s.y * sin(roll) + s.z * cos(roll)
	var v := Vector2(s.x, y1).rotated(heading)
	return Vector3(v.x, v.y, z1)


## Ship-local space (scaled, rolled and turned like `rotate`) placed in the 3D world over `origin`, `height` above the
## floor: a 2D point (x, y) is (x, height, y) and the local height goes up the world's y.
func world_transform(height: float) -> Transform3D:
	var columns: Array[Vector3] = []
	for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var r := rotate(axis)
		columns.append(Vector3(r.x, r.z, r.y))
	return Transform3D(Basis(columns[0], columns[1], columns[2]), Vector3(origin.x, height, origin.y))


func project(p: Vector3) -> Vector2:
	var r := rotate(p)
	return origin + Vector2(r.x, r.y) * (1.0 + r.z * PERSPECTIVE)


func project_points(points: PackedVector3Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in points:
		result.append(project(p))
	return result


## Brightness factor of a stroke: 1 when it faces the camera, DEPTH_DIM when it is well below the hull plane.
func shade(points: PackedVector3Array) -> float:
	if points.is_empty():
		return 1.0
	var sum := 0.0
	for p in points:
		sum += rotate(p).z
	return lerpf(DEPTH_DIM, 1.0, clampf((sum / points.size() + DEPTH_RANGE) / DEPTH_RANGE, 0.0, 1.0))
