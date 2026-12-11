class_name WorldGlow
extends GlowCanvas
## A `GlowCanvas` that draws into the 3D world: its quads become one mesh, rebuilt every frame, that lights the ground
## plane. A 2D point (x, y) goes to (x, `height`, y). Create it with the node that should hold its MeshInstance3D, call
## `begin`, let the entities draw, then `commit`.

const GLOW_SHADER := preload("res://shaders/neon_glow_3d.gdshader")
const CULL_EXTENT := 1.0e6   # Half size of the mesh's bounds: so large that it is never frustum-culled.
const MIN_SEGMENT := 0.001   # 3D segments shorter than this, or seen end-on, are skipped.
const CUSTOM0_FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

## The 3D height (y) the 2D quads are lifted to.
var height := 0.0
## The camera position that 3D segments face; the arena sets it every frame before drawing.
var view_origin := Vector3.ZERO

var _instance := MeshInstance3D.new()
var _mesh := ArrayMesh.new()
var _transform := Transform2D.IDENTITY
var _vertices := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _styles := PackedFloat32Array()   ## The style (4 floats) of each vertex.
var _indices := PackedInt32Array()


func _init(parent: Node3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = GLOW_SHADER
	_instance.mesh = _mesh
	_instance.material_override = mat
	_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_instance.custom_aabb = AABB(Vector3.ONE * -CULL_EXTENT, Vector3.ONE * CULL_EXTENT * 2.0)
	parent.add_child(_instance)


## Starts a frame: forgets the quads of the last one.
func begin() -> void:
	_vertices.clear()
	_colors.clear()
	_uvs.clear()
	_styles.clear()
	_indices.clear()
	_transform = Transform2D.IDENTITY


## Uploads the frame's quads to the mesh.
func commit() -> void:
	_mesh.clear_surfaces()
	if _vertices.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_CUSTOM0] = _styles
	arrays[Mesh.ARRAY_INDEX] = _indices
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, CUSTOM0_FORMAT)


func add_quad(quad: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array,
		style: NeonLine.Style) -> void:
	var first := _vertices.size()
	var data := style.data_color()
	for i in 4:
		var p := _transform * quad[i]
		_vertices.append(Vector3(p.x, height, p.y))
		_styles.append_array([data.r, data.g, data.b, data.a])
	_colors.append_array(colors)
	_uvs.append_array(uvs)
	_indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


## A billboard quad facing `view_origin`, laid out like the 2D halo quad.
func add_segment_3d(a: Vector3, b: Vector3, color: Color, style: NeonLine.Style, strength: float) -> void:
	var length := a.distance_to(b)
	if length < MIN_SEGMENT:
		return
	var dir := (b - a) / length
	var side := dir.cross(view_origin - (a + b) * 0.5)
	if side.length() < MIN_SEGMENT:
		return
	var extent := style.extent()
	side = side.normalized() * extent
	var back := a - dir * extent
	var front := b + dir * extent
	var first := _vertices.size()
	var data := style.data_color()
	_vertices.append_array([back + side, front + side, front - side, back - side])
	for i in 4:
		_styles.append_array([data.r, data.g, data.b, data.a])
	_colors.append_array(NeonLine.quad_colors(color, strength))
	_uvs.append_array(NeonLine.segment_uvs(length, extent))
	_indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])


func set_transform(xf: Transform2D) -> void:
	_transform = xf
