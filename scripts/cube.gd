class_name Cube
extends Enemy
## Cube enemy: a tumbling cube that hovers over the floor and homes in on the player. Slower than a dart and sturdier.
## Its shape is a `Mesh` resource; only the mesh's feature edges are drawn, as neon light (faces are transparent).
## Plain data class (ADR 0001, ADR 0003, ADR 0008): it updates, collides and draws itself through a passed
## GlowCanvas and knows nothing about the root script, the scene tree or the viewport.

const COLOR := Color(0.75, 1.0, 0.15)

# The mesh whose feature edges are the cube's light: a 2 x 2 x 2 box, scaled by CUBE_SIZE. Faces are never drawn.
const MESH := preload("res://assets/meshes/cube_enemy.tres")

const CUBE_SIZE := 32.0      # Half an edge, px.
const HOVER_HEIGHT := 100.0  # The cube floats this high above the floor.
const HIT_RADIUS := 36.0
const MAX_HP := 5

const SPEED_MIN := 110.0
const SPEED_MAX := 150.0
const TURN_RATE := 1.5       # rad/s: it homes in, but a sidestep dodges it.
const SPIN_MIN := 1.5        # rad/s around each of the three axes, random signs.
const SPIN_MAX := 3.0

const FLASH_DECAY := 5.0
const FLASH_WHITEN := 0.7
const BACK_EDGE_STRENGTH := 0.5   # Edges below the cube's middle are dimmer, which gives depth.
const CORNER_KEY_SCALE := 100.0   # Mesh-space corners closer than 1 / this are one corner.

# Neon glow (NeonLine.Style preset: brightness, core px, reach px, optional fade). The cube is hollow: only light.
const EDGE_GLOW := {"brightness": 4.0, "core": 1.5, "reach": 55.0}

var _edge_glow := GlowStyles.style("cube_edge", EDGE_GLOW)

var _basis: Basis      # Orientation of the cube in 3D.
var _spin: Vector3     # Angular velocity (axis * rad/s) in world space.


func _init(start: Vector2, start_heading: float, speed_bonus: float) -> void:
	pos = start
	hp = MAX_HP
	heading = start_heading
	speed = randf_range(SPEED_MIN, SPEED_MAX) + speed_bonus
	_basis = Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU))
	_spin = Vector3(_random_spin(), _random_spin(), _random_spin())


func update(delta: float, player_pos: Vector2) -> void:
	_decay_flash(delta, FLASH_DECAY)
	heading = rotate_toward(heading, (player_pos - pos).angle(), TURN_RATE * delta)
	pos += velocity() * delta
	_basis = (Basis(_spin.normalized(), _spin.length() * delta) * _basis).orthonormalized()


func hit_radius() -> float:
	return HIT_RADIUS


func color() -> Color:
	return COLOR


## The cube's transform in the world: mesh space scaled by `CUBE_SIZE`, turned, and hovering over `pos` (2D (x, y)
## is 3D (x, height, y)).
func world_transform() -> Transform3D:
	return Transform3D(_basis.scaled(Vector3.ONE * CUBE_SIZE), Vector3(pos.x, HOVER_HEIGHT, pos.y))


## The mesh's corners (the edges' unique endpoints) flattened onto the floor plane as (x, z).
func outline_points() -> PackedVector2Array:
	var xf := world_transform()
	var seen: Dictionary[Vector3i, bool] = {}
	var points := PackedVector2Array()
	for v in MeshEdgeCache.edges(MESH):
		var key := Vector3i((v * CORNER_KEY_SCALE).round())
		if seen.has(key):
			continue
		seen[key] = true
		var p := xf * v
		points.append(Vector2(p.x, p.z))
	return points


## The cube is only light: the mesh's feature edges glow on the glow layer; the lower ones dimmer.
func draw_glow(g: GlowCanvas) -> void:
	var edge_color := COLOR.lerp(Color.WHITE, flash * FLASH_WHITEN)
	var xf := world_transform()
	var edges := MeshEdgeCache.edges(MESH)
	var upper := PackedVector3Array()
	var lower := PackedVector3Array()
	for i in range(0, edges.size() - 1, 2):
		var a := xf * edges[i]
		var b := xf * edges[i + 1]
		var target := upper if (a.y + b.y) * 0.5 >= HOVER_HEIGHT else lower
		target.append(a)
		target.append(b)
	NeonLine.halo_3d(g, upper, edge_color, _edge_glow)
	NeonLine.halo_3d(g, lower, edge_color, _edge_glow, BACK_EDGE_STRENGTH)


func _random_spin() -> float:
	return randf_range(SPIN_MIN, SPIN_MAX) * (1.0 if randf() < 0.5 else -1.0)
