class_name MeshGlow
extends RefCounted
## Draws a `Mesh` as neon light: its feature edges (`MeshEdgeCache`) that face the camera glow as 3D segments; back
## edges are hidden, so a convex mesh reads as a solid. Concave meshes can still show front edges that the mesh itself
## hides. Pure and stateless: entities pass the mesh, its world transform and the target canvas.


## Draws the front-facing feature edges of `mesh`, placed in the world by `xf`, into `g` (facing `g.view_origin`).
static func draw(g: GlowCanvas, mesh: Mesh, xf: Transform3D, color: Color, style: NeonLine.Style,
		strength := 1.0) -> void:
	NeonLine.halo_3d(g, front_edges(mesh, xf, g.view_origin), color, style, strength)


## The feature edges of `mesh` that face `eye` (world space), as world point pairs (a0, b0, a1, b1, ...).
static func front_edges(mesh: Mesh, xf: Transform3D, eye: Vector3) -> PackedVector3Array:
	var edges := MeshEdgeCache.edges(mesh)
	var local_eye := xf.affine_inverse() * eye
	var result := PackedVector3Array()
	for i in edges.points.size() / 2:
		if edges.is_front_facing(i, local_eye):
			result.append(xf * edges.points[i * 2])
			result.append(xf * edges.points[i * 2 + 1])
	return result
