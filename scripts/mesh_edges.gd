class_name MeshEdges
extends RefCounted
## Feature edges of a `Mesh`: the edges that make its outline and creases, as point pairs in mesh space. Vertices are
## welded by position, so meshes with split vertices (a BoxMesh has 24) give the same edges as shared ones. An edge is
## kept if it lies on a boundary or the angle between its two faces' normals exceeds a limit; the diagonals of coplanar
## triangles are dropped. Each edge also keeps the normals of the two faces that make it a feature, so a drawer can
## skip back edges (`is_front_facing`). `extract` is pure; `MeshEdgeCache` caches the result per mesh.

const WELD_TOLERANCE := 0.0001   # Positions closer than this are one vertex.
const MIN_AREA := 1.0e-12        # Triangles with a smaller doubled area are skipped as degenerate.

## The edges as point pairs in mesh space (a0, b0, a1, b1, ...).
var points := PackedVector3Array()
## Per edge, the normals of its two faces (n0a, n0b, n1a, n1b, ...), aligned with `points`. A boundary edge has one
## face; its second normal is zero, so it never counts as a back edge.
var normals := PackedVector3Array()


## Whether edge `i` (points `2i`, `2i + 1`) faces `eye`: some face of the edge turns toward it. Everything is in mesh
## space; for a world eye pass `xf.affine_inverse() * eye`.
func is_front_facing(i: int, eye: Vector3) -> bool:
	var to_eye := eye - points[i * 2]
	return normals[i * 2].dot(to_eye) >= 0.0 or normals[i * 2 + 1].dot(to_eye) >= 0.0


## The feature edges of every surface of `mesh`. `sharp_angle_deg` is the smallest angle between two adjacent faces'
## normals that still counts as a crease.
static func extract(mesh: Mesh, sharp_angle_deg: float) -> MeshEdges:
	var ids: Dictionary[Vector3i, int] = {}
	var positions := PackedVector3Array()
	var edge_normals: Dictionary[Vector2i, Array] = {}   # Welded vertex id pair (low, high) -> face normals.
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(vertices.size())
			for i in indices.size():
				indices[i] = i
		var welded := PackedInt32Array()
		for v in vertices:
			welded.append(_weld(v, ids, positions))
		for t in range(0, indices.size() - 2, 3):
			_add_triangle(vertices, indices, welded, t, edge_normals)
	return _keep_sharp(edge_normals, positions, cos(deg_to_rad(sharp_angle_deg)))


static func _weld(v: Vector3, ids: Dictionary[Vector3i, int], positions: PackedVector3Array) -> int:
	var key := Vector3i((v / WELD_TOLERANCE).round())
	if not ids.has(key):
		ids[key] = positions.size()
		positions.append(v)
	return ids[key]


static func _add_triangle(vertices: PackedVector3Array, indices: PackedInt32Array, welded: PackedInt32Array, t: int,
		edge_normals: Dictionary[Vector2i, Array]) -> void:
	# Godot's front faces wind clockwise, so this order gives the outward normal.
	var cross := (vertices[indices[t + 2]] - vertices[indices[t]]).cross(vertices[indices[t + 1]] - vertices[indices[t]])
	if cross.length_squared() < MIN_AREA:
		return
	var normal := cross.normalized()
	for i in 3:
		var a := welded[indices[t + i]]
		var b := welded[indices[t + (i + 1) % 3]]
		if a == b:
			continue
		var key := Vector2i(mini(a, b), maxi(a, b))
		if not edge_normals.has(key):
			edge_normals[key] = []
		edge_normals[key].append(normal)


static func _keep_sharp(edge_normals: Dictionary[Vector2i, Array], positions: PackedVector3Array,
		cos_limit: float) -> MeshEdges:
	var result := MeshEdges.new()
	for key in edge_normals:
		var pair := _feature_normals(edge_normals[key], cos_limit)
		if pair.is_empty():
			continue
		result.points.append(positions[key.x])
		result.points.append(positions[key.y])
		result.normals.append_array(pair)
	return result


## The two normals that make an edge a feature, or empty if it is none: a boundary edge (one face, its normal and
## zero), or the first pair of faces that meets at more than the limit.
static func _feature_normals(normals: Array, cos_limit: float) -> PackedVector3Array:
	if normals.size() < 2:
		return PackedVector3Array([normals[0], Vector3.ZERO])
	for i in normals.size():
		for j in range(i + 1, normals.size()):
			if (normals[i] as Vector3).dot(normals[j]) < cos_limit:
				return PackedVector3Array([normals[i], normals[j]])
	return PackedVector3Array()
