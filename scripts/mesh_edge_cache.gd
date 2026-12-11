extends Node
## Autoload: the feature edges of meshes, extracted once per `Mesh` resource (`MeshEdges`). Entities drawn as neon
## edges ask for `edges(MESH)` every frame; as an autoload the cache is freed at exit with what it holds.

const SHARP_ANGLE := 30.0   # Degrees between adjacent faces' normals from which an edge is drawn.

var _edges: Dictionary[Mesh, PackedVector3Array] = {}


## The feature edges of `mesh` as point pairs in mesh space.
func edges(mesh: Mesh) -> PackedVector3Array:
	if not _edges.has(mesh):
		_edges[mesh] = MeshEdges.extract(mesh, SHARP_ANGLE)
	return _edges[mesh]
