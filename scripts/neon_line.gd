class_name NeonLine
extends RefCounted
## Neon tube look for code-drawn lines: a soft colored halo of stacked strokes, drawn on an additive glow layer,
## and a colored line with a hot, near-white core. Halo and core widths scale with the line width.

const HALO_WIDTHS: Array[float] = [7.0, 4.0, 2.2]     # Halo strokes, widest first, relative to the line width.
const HALO_ALPHAS: Array[float] = [0.05, 0.11, 0.24]
const ROUND_PASSES := 3                                # Corner-cutting passes on the halo path.
const CORE_WIDTH := 0.4                                # Relative to the line width.
const CORE_WHITE := 0.75                               # How far the core is lightened toward white.


## Halo behind a line; draw it on an additive layer. `strength` scales every halo stroke's alpha.
static func halo(ci: CanvasItem, points: PackedVector2Array, color: Color, width: float,
		strength := 1.0) -> void:
	var rounded := _rounded(points)
	for i in HALO_WIDTHS.size():
		ci.draw_polyline(rounded, Color(color, HALO_ALPHAS[i] * strength), width * HALO_WIDTHS[i], true)


## Corner cutting (Chaikin): wide polyline joints grow long spikes at sharp corners, rounded ones do not.
## A closed line (last point equal to the first) stays closed.
static func _rounded(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() < 3:
		return points
	var closed := points[0].is_equal_approx(points[points.size() - 1])
	for pass_index in ROUND_PASSES:
		var out := PackedVector2Array()
		if not closed:
			out.append(points[0])
		for i in points.size() - 1:
			out.append(points[i].lerp(points[i + 1], 0.25))
			out.append(points[i].lerp(points[i + 1], 0.75))
		out.append(out[0] if closed else points[points.size() - 1])
		points = out
	return points


## The line itself with its white-hot core.
static func tube(ci: CanvasItem, points: PackedVector2Array, color: Color, width: float) -> void:
	ci.draw_polyline(points, color, width, true)
	ci.draw_polyline(points, color.lerp(Color.WHITE, CORE_WHITE), width * CORE_WIDTH, true)
