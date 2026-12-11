class_name NeonLine
extends RefCounted
## Neon look for code-drawn lines: a line is only its glow, drawn on an additive glow layer; there is no solid
## stroke. Its thin white-hot core and colored halo both come from the light.
##
## The halo is lit analytically, after Tim Gott's "Neon Integrals" (https://timgott.github.io/neon/): every segment
## is a line light hovering over the wall, and the glow shader (GLOW_SHADER) integrates the point-light falloff along
## it in closed form. Each segment is one quad; the light of adjacent segments adds up to the light of the whole
## polyline, so joints and corners need no special care. The light is HDR; `add_glow` sets up the glow layer, HDR 2D
## and the tone mapping that turns hot cores white.
##
## How a line glows is a `Style`, built from a preset dictionary that each element keeps as a const next to its
## other tuning, e.g. `const GLOW := {"brightness": 4.0, "core": 1.5, "reach": 60.0}`, and gets by name from
## `GlowStyles`, so the in-game glow tuner can change and save it.

const GLOW_SHADER := preload("res://shaders/neon_glow.gdshader")
const TONEMAP_SHADER := preload("res://shaders/neon_tonemap.gdshader")
const TONEMAP_LAYER := 1                               # Above the map (layer 0); HUD layers go above this.
const EXPOSURE := 1.6                                  # Tone mapping 1 - exp(-light * exposure).
const DEFAULT_FADE := 0.3
const DEFAULT_WIDTH := 0.0
# The band's half width (0..1 of the extent) goes to the shader in alpha, scaled below 0.5 (the halo marker).
const BAND_SCALE := 0.25
# Per-vertex across-the-line coordinate of a halo quad, encoded in alpha (see the shader): right side, then left.
const QUAD_SIDES: Array[float] = [1.0, 1.0, 0.0, 0.0]

## How a line glows. Preset keys:
## - `brightness`: light right over a long line (HDR: above 1 the core turns white in the tone mapping);
## - `core` (px): height of the light over the wall; smaller is a thinner, sharper core, larger a softer, wider one;
## - `reach` (px): how far the halo reaches from the line; light beyond it is cut off;
## - `fade` (optional, 0..1 of `reach`): where the halo starts fading out to zero at `reach`;
## - `width` (optional, px): width of the line's fully lit band; 0 is a hairline light.
## After changing a value, call `refresh` to pass it to the shader.
class Style:
	var brightness: float
	var core: float
	var reach: float
	var fade: float
	var width: float
	## A 1x1 float texture carrying the style to the shader, lengths in units of `extent()`:
	## (core, fade, brightness, half width * BAND_SCALE); the alpha stays below 0.5, which marks a halo.
	var data: ImageTexture

	func _init(preset: Dictionary) -> void:
		brightness = preset["brightness"]
		core = preset["core"]
		reach = preset["reach"]
		fade = preset.get("fade", DEFAULT_FADE)
		width = preset.get("width", DEFAULT_WIDTH)
		data = ImageTexture.create_from_image(_data_image())

	func refresh() -> void:
		data.update(_data_image())

	## How far the halo quads reach from the line's center: half the band plus the halo.
	func extent() -> float:
		return width * 0.5 + reach

	## The style as one color (core, fade, brightness, half width * BAND_SCALE): the data texture's pixel, and the
	## per-vertex style of `WorldGlow`.
	func data_color() -> Color:
		var e := extent()
		return Color(core / e, fade, brightness, width * 0.5 / e * BAND_SCALE)

	func _data_image() -> Image:
		var img := Image.create(1, 1, false, Image.FORMAT_RGBAF)
		img.set_pixel(0, 0, data_color())
		return img


## The cached geometry of a line's halo: one quad per segment, with the shader's segment coordinates as UVs.
## It keeps its points, so `draw_halo` rebuilds it when the style's extent (reach, width) changes.
class HaloShape:
	var points: PackedVector2Array
	var extent: float
	var quads: Array[PackedVector2Array] = []
	var uvs: Array[PackedVector2Array] = []


## Sets up neon glow for a map: turns on HDR 2D for its viewport, adds an additive glow layer behind `root` whose
## `draw` signal calls `draw_glow` (halos are lit by the neon integral; wrap the layer in a `CanvasGlow` to add them,
## plain draw calls on the layer add as usual), and a
## full-screen tone mapping pass on `TONEMAP_LAYER` that uses `tonemap`: one material shared by every map, so an
## exposure change applies everywhere (`GlowStyles` owns it). Returns the glow layer to wrap in a `CanvasGlow` and queue redraws of.
static func add_glow(root: Node2D, draw_glow: Callable, tonemap: ShaderMaterial) -> Node2D:
	root.get_viewport().use_hdr_2d = true
	var glow := Node2D.new()
	glow.show_behind_parent = true
	glow.material = _shader_material(GLOW_SHADER)
	root.add_child(glow)
	glow.draw.connect(draw_glow)

	add_tonemap(root, tonemap)
	return glow


## Adds the full-screen tone mapping pass on `TONEMAP_LAYER` under `root` (a 2D or 3D map); `add_glow` and the 3D
## arena use it. The map's viewport needs `use_hdr_2d`.
static func add_tonemap(root: Node, tonemap: ShaderMaterial) -> void:
	var layer := CanvasLayer.new()
	layer.layer = TONEMAP_LAYER
	var screen := ColorRect.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.material = tonemap
	layer.add_child(screen)
	root.add_child(layer)


static func _shader_material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


## Glow of a line, added to `target` (for the layer from `add_glow`, a `CanvasGlow` around it). `strength` scales the color (fading, dimming).
static func halo(target: GlowCanvas, points: PackedVector2Array, color: Color, style: Style, strength := 1.0) -> void:
	draw_halo(target, halo_shape(points, style), color, style, strength)


## The halo's geometry for `style`'s extent. Cache it for lines that do not change shape.
static func halo_shape(points: PackedVector2Array, style: Style) -> HaloShape:
	var shape := HaloShape.new()
	shape.points = points
	_build_quads(shape, style.extent())
	return shape


static func _build_quads(shape: HaloShape, extent: float) -> void:
	shape.extent = extent
	shape.quads.clear()
	shape.uvs.clear()
	var points := shape.points
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		var length := a.distance_to(b)
		if length < 0.001:
			continue
		var dir := (b - a) / length
		var side := dir.orthogonal() * extent
		var back := a - dir * extent
		var front := b + dir * extent
		shape.quads.append(PackedVector2Array([back + side, front + side, front - side, back - side]))
		shape.uvs.append(segment_uvs(length, extent))


## The shader's segment coordinates for the 4 corners of a halo quad (back + side, front + side, front - side,
## back - side) of a segment `length` long with halo `extent`:
## UV = ((L/2 - x) / E, (L/2 + x) / E), x from the midpoint: at the back end x = -(L/2 + E).
static func segment_uvs(length: float, extent: float) -> PackedVector2Array:
	var far := length / extent + 1.0
	return PackedVector2Array([Vector2(far, -1.0), Vector2(-1.0, far), Vector2(-1.0, far), Vector2(far, -1.0)])


## The per-vertex colors of a halo quad: `color` scaled by `strength`, the across-the-line coordinate in alpha.
static func quad_colors(color: Color, strength: float) -> PackedColorArray:
	var colors := PackedColorArray()
	for s in QUAD_SIDES:
		colors.append(Color(color.r * strength, color.g * strength, color.b * strength, s))
	return colors


## Glow of 3D segments given as point pairs (a0, b0, a1, b1, ...) in world space, added to `target`.
static func halo_3d(target: GlowCanvas, segments: PackedVector3Array, color: Color, style: Style,
		strength := 1.0) -> void:
	for i in range(0, segments.size() - 1, 2):
		target.add_segment_3d(segments[i], segments[i + 1], color, style, strength)


## Draws a halo shape with `style`; rebuilds the shape first if the style's extent changed since it was built.
static func draw_halo(target: GlowCanvas, shape: HaloShape, color: Color, style: Style, strength := 1.0) -> void:
	if shape.extent != style.extent():
		_build_quads(shape, style.extent())
	var colors := quad_colors(color, strength)
	for i in shape.quads.size():
		target.add_quad(shape.quads[i], colors, shape.uvs[i], style)


## Points of an arc from angle `from` to `to` (radians), `segments` segments.
static func arc_points(center: Vector2, radius: float, from: float, to: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in segments + 1:
		points.append(center + Vector2.from_angle(lerpf(from, to, float(i) / segments)) * radius)
	return points


## A closed circle of `segments` segments (the first point repeated at the end).
static func circle_points(center: Vector2, radius: float, segments: int) -> PackedVector2Array:
	return arc_points(center, radius, 0.0, TAU, segments)
