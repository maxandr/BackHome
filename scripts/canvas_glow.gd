class_name CanvasGlow
extends GlowCanvas
## A `GlowCanvas` that draws onto a 2D `CanvasItem`: create it around the glow layer from `NeonLine.add_glow` and use
## it inside that layer's `draw` signal handler.

var _item: CanvasItem


func _init(item: CanvasItem) -> void:
	_item = item


func add_quad(quad: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array,
		style: NeonLine.Style) -> void:
	_item.draw_primitive(quad, colors, uvs, style.data)


## Orthographic fallback: the segment is flattened to 2D, (x, height, y) becoming (x, y).
func add_segment_3d(a: Vector3, b: Vector3, color: Color, style: NeonLine.Style, strength: float) -> void:
	NeonLine.halo(self, PackedVector2Array([Vector2(a.x, a.z), Vector2(b.x, b.z)]), color, style, strength)


func set_transform(xf: Transform2D) -> void:
	_item.draw_set_transform_matrix(xf)
