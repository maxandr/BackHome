class_name ShipHull
extends RefCounted
## The permanent ship body drawn under the gear: the heavy cruiser mesh (an axe-head prow, swept wings, a stepped deck
## up to a rear command tower), drawn like the cube enemy: only its feature edges that face the camera glow, as neon
## light (`MeshGlow`); faces are never drawn. Placed through a `ShipPose`, so it turns, rolls and stretches with the
## ship; the player's rings sit at the mesh origin.

const COLOR := Color(0.75, 0.55, 1.0)
const GLOW := {"brightness": 4.0, "core": 1.5, "reach": 55.0}   # NeonLine.Style preset, as the cube's edges.

# The mesh whose feature edges are the hull's light. Mesh space: nose -z, starboard +x, up +y (Godot's OBJ axes).
const MESH := preload("res://assets/meshes/heavy_cruiser.obj")
const MESH_SCALE := 10.0      # Ship-local units per mesh unit (the pose then scales units to px).
const HOVER_HEIGHT := 8.0     # Px above the floor, so the keel stays over it.
# Mesh axes to ship-local axes (+x nose, +y starboard, +z up): mesh x -> starboard, y -> up, z -> tail.
const MESH_TO_SHIP := Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0))

var _glow := GlowStyles.style("player_hull", GLOW)


## Draws the hull placed by `pose`; `strength` scales the glow (dash boost, fading dash ghosts).
func draw_glow(g: GlowCanvas, pose: ShipPose, strength := 1.0) -> void:
	var mesh_to_ship := Transform3D(MESH_TO_SHIP.scaled(Vector3.ONE * MESH_SCALE), Vector3.ZERO)
	MeshGlow.draw(g, MESH, pose.world_transform(HOVER_HEIGHT) * mesh_to_ship, COLOR, _glow, strength)
