class_name ShipHull
extends RefCounted
## The permanent ship body drawn under the gear: a neon wireframe in ship-local 3D units (+x nose, +y starboard,
## +z up), projected through a `ShipPose`. The Claw (design B5 of the ship gallery): a round crescent hull around the
## player's ring, open to the front, with straight pincers, a dagger spike between them and four spokes from the ring
## to the hull. The ring sits at the origin (the hull keeps 9 units clear of it). Static only: the geometry is built
## once.

const COLOR := Color(0.75, 0.55, 1.0)
const GLOW := {"brightness": 3.0, "core": 0.4, "reach": 18.0, "width": 1.0}   # As in the ship gallery.

## Centerline strokes, drawn once.
const CENTER: Array = []

## Starboard strokes (y >= 0): drawn as is and mirrored with y negated.
const HALF: Array = [
	# Outline, tail to tail: inner arc (r18, every 10 degrees), pincer up to its tip and back, outer arc (r28).
	[Vector3(-18, 0, 0), Vector3(-17.7, 3.1, 0), Vector3(-16.9, 6.2, 0), Vector3(-15.6, 9, 0), Vector3(-13.8, 11.6, 0),
		Vector3(-11.6, 13.8, 0), Vector3(-9, 15.6, 0), Vector3(-6.2, 16.9, 0), Vector3(-3.1, 17.7, 0),
		Vector3(0, 18, 0), Vector3(3.1, 17.7, 0), Vector3(6.2, 16.9, 0), Vector3(9, 15.6, 0), Vector3(11.6, 13.8, 0),
		Vector3(13.8, 11.6, 0), Vector3(14.7, 10.3, 0), Vector3(35, 8, 0), Vector3(22.9, 16.1, 0),
		Vector3(21.4, 18, 0), Vector3(18, 21.4, 0), Vector3(14, 24.2, 0), Vector3(9.6, 26.3, 0), Vector3(4.9, 27.6, 0),
		Vector3(0, 28, 0), Vector3(-4.9, 27.6, 0), Vector3(-9.6, 26.3, 0), Vector3(-14, 24.2, 0), Vector3(-18, 21.4, 0),
		Vector3(-21.4, 18, 0), Vector3(-24.2, 14, 0), Vector3(-26.3, 9.6, 0), Vector3(-27.6, 4.9, 0),
		Vector3(-28, 0, 0)],
	# Dagger spike in front of the ring.
	[Vector3(10, 0, 0), Vector3(16, 3, 0), Vector3(36, 0, 0)],
	# Spokes from the ring to the inner arc.
	[Vector3(0, 9, 0), Vector3(0, 18, 0)],
	[Vector3(-7.8, 4.5, 0), Vector3(-15.6, 9, 0)],
]

static var _glow := GlowStyles.style("player_claw", GLOW)
static var _strokes: Array[PackedVector3Array] = _build_strokes()


## Draws the hull projected through `pose`; each stroke is dimmed by its depth.
static func draw_glow(ci: CanvasItem, pose: ShipPose, strength := 1.0) -> void:
	for stroke in _strokes:
		NeonLine.halo(ci, pose.project_points(stroke), COLOR, _glow, strength * pose.shade(stroke))


static func _build_strokes() -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	for stroke: Array in CENTER:
		result.append(PackedVector3Array(stroke))
	for stroke: Array in HALF:
		var side := PackedVector3Array(stroke)
		var mirrored := PackedVector3Array()
		for p in side:
			mirrored.append(Vector3(p.x, -p.y, p.z))
		result.append(side)
		result.append(mirrored)
	return result
