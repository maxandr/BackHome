extends Node
## Autoload: the feature edges of meshes, extracted once per `Mesh` resource (`MeshEdges`). Entities drawn as neon
## edges ask for `edges(MESH)` every frame; as an autoload the cache is freed at exit with what it holds.

const SHARP_ANGLE := 30.0   # Degrees between adjacent faces' normals from which an edge is drawn.

var _edges: Dictionary[Mesh, MeshEdges] = {}


## The feature edges of `mesh` in mesh space, with their faces' normals.
func edges(mesh: Mesh) -> MeshEdges:
	if not _edges.has(mesh):
		_edges[mesh] = MeshEdges.extract(mesh, SHARP_ANGLE)
	return _edges[mesh]
