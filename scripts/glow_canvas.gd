class_name GlowCanvas
extends RefCounted
## The target `NeonLine` draws its halo quads into. Entities draw neon light into a GlowCanvas and know nothing about
## what renders it (`CanvasGlow` renders onto a 2D layer, `WorldGlow` into the 3D world); subclasses override both methods.

## The camera position in world 3D: 3D segments face it and mesh drawers skip edges turned away from it. The owner of
## a 3D view sets it every frame before drawing; a 2D canvas leaves it at zero.
var view_origin := Vector3.ZERO


## Adds one halo quad: 4 points, per-vertex `colors` and shader `uvs` as `NeonLine` builds them, `style.data` is the
## style texture. The points are transformed by the current `set_transform`.
func add_quad(_quad: PackedVector2Array, _colors: PackedColorArray, _uvs: PackedVector2Array,
		_style: NeonLine.Style) -> void:
	pass


## Adds the halo of one segment from `a` to `b` in world 3D, where a 2D point (x, y) is (x, height, y).
## `strength` scales the color.
func add_segment_3d(_a: Vector3, _b: Vector3, _color: Color, _style: NeonLine.Style, _strength: float) -> void:
	pass


## Sets the transform applied to the points of the following quads; `Transform2D.IDENTITY` resets it.
func set_transform(_xf: Transform2D) -> void:
	pass
