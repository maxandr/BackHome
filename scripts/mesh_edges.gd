class_name MeshEdges
extends RefCounted
## Feature edges of a `Mesh`: the edges that make its outline and creases, as point pairs in mesh space. Vertices are
## welded by position, so meshes with split vertices (a BoxMesh has 24) give the same edges as shared ones. An edge is
## kept if it lies on a boundary or the angle between its two faces' normals exceeds a limit; the diagonals of coplanar
## triangles are dropped. Pure and stateless; `MeshEdgeCache` caches the result per mesh.

const WELD_TOLERANCE := 0.0001   # Positions closer than this are one vertex.
const MIN_AREA := 1.0e-12        # Triangles with a smaller doubled area are skipped as degenerate.


## The feature edges of every surface of `mesh` as point pairs (a0, b0, a1, b1, ...). `sharp_angle_deg` is the smallest
## angle between two adjacent faces' normals that still counts as a crease.
static func extract(mesh: Mesh, sharp_angle_deg: float) -> PackedVector3Array:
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
	var cross := (vertices[indices[t + 1]] - vertices[indices[t]]).cross(vertices[indices[t + 2]] - vertices[indices[t]])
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
		cos_limit: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	for key in edge_normals:
		if _is_feature(edge_normals[key], cos_limit):
			result.append(positions[key.x])
			result.append(positions[key.y])
	return result


## A boundary edge (one face), or one where some pair of faces meets at more than the limit.
static func _is_feature(normals: Array, cos_limit: float) -> bool:
	if normals.size() < 2:
		return true
	for i in normals.size():
		for j in range(i + 1, normals.size()):
			if (normals[i] as Vector3).dot(normals[j]) < cos_limit:
				return true
	return false
