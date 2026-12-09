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

## One tone mapping material shared by every map, so an exposure change applies everywhere.
static var _tonemap: ShaderMaterial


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

	func _data_image() -> Image:
		var e := extent()
		var img := Image.create(1, 1, false, Image.FORMAT_RGBAF)
		img.set_pixel(0, 0, Color(core / e, fade, brightness, width * 0.5 / e * BAND_SCALE))
		return img


## The cached geometry of a line's halo: one quad per segment, with the shader's segment coordinates as UVs.
## It keeps its points, so `draw_halo` rebuilds it when the style's extent (reach, width) changes.
class HaloShape:
	var points: PackedVector2Array
	var extent: float
	var quads: Array[PackedVector2Array] = []
	var uvs: Array[PackedVector2Array] = []


## Sets up neon glow for a map: turns on HDR 2D for its viewport, adds an additive glow layer behind `root` whose
## `draw` signal calls `draw_glow` (plain draw calls add as usual, halos are lit by the neon integral), and a
## full-screen tone mapping pass on `TONEMAP_LAYER`. Returns the glow layer to draw on and queue redraws of.
static func add_glow(root: Node2D, draw_glow: Callable) -> Node2D:
	root.get_viewport().use_hdr_2d = true
	var glow := Node2D.new()
	glow.show_behind_parent = true
	glow.material = _shader_material(GLOW_SHADER)
	root.add_child(glow)
	glow.draw.connect(draw_glow)

	var layer := CanvasLayer.new()
	layer.layer = TONEMAP_LAYER
	var screen := ColorRect.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.material = _tonemap_material()
	layer.add_child(screen)
	root.add_child(layer)
	return glow


static func exposure() -> float:
	return _tonemap_material().get_shader_parameter("exposure")


static func set_exposure(value: float) -> void:
	_tonemap_material().set_shader_parameter("exposure", value)


static func _tonemap_material() -> ShaderMaterial:
	if _tonemap == null:
		_tonemap = _shader_material(TONEMAP_SHADER)
		_tonemap.set_shader_parameter("exposure", EXPOSURE)
	return _tonemap


static func _shader_material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


## Glow of a line; draw it on the layer from `add_glow`. `strength` scales the color (fading, dimming).
static func halo(ci: CanvasItem, points: PackedVector2Array, color: Color, style: Style, strength := 1.0) -> void:
	draw_halo(ci, halo_shape(points, style), color, style, strength)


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
		# UV = ((L/2 - x) / E, (L/2 + x) / E), E the extent, x from the midpoint: at the back end x = -(L/2 + E).
		var far := length / extent + 1.0
		shape.uvs.append(PackedVector2Array([Vector2(far, -1.0), Vector2(-1.0, far), Vector2(-1.0, far),
			Vector2(far, -1.0)]))


## Draws a halo shape with `style`; rebuilds the shape first if the style's extent changed since it was built.
static func draw_halo(ci: CanvasItem, shape: HaloShape, color: Color, style: Style, strength := 1.0) -> void:
	if shape.extent != style.extent():
		_build_quads(shape, style.extent())
	var colors := PackedColorArray()
	for s in QUAD_SIDES:
		colors.append(Color(color.r * strength, color.g * strength, color.b * strength, s))
	for i in shape.quads.size():
		ci.draw_primitive(shape.quads[i], colors, shape.uvs[i], style.data)


## Points of an arc from angle `from` to `to` (radians), `segments` segments.
static func arc_points(center: Vector2, radius: float, from: float, to: float, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in segments + 1:
		points.append(center + Vector2.from_angle(lerpf(from, to, float(i) / segments)) * radius)
	return points


## A closed circle of `segments` segments (the first point repeated at the end).
static func circle_points(center: Vector2, radius: float, segments: int) -> PackedVector2Array:
	return arc_points(center, radius, 0.0, TAU, segments)
