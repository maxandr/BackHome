extends Node2D
## Neon tunnel: a separate map (numpad 4) that flies forever down a glowing square tunnel with wireframe solids
## tumbling towards the camera. Pseudo-3D in a 2D scene: points in tunnel space (x, y across, z depth ahead of the
## camera) are projected with screen = center + (x, y) * focal / z, and every line is a NeonLine halo.
## Move (WASD / arrows / gamepad) steers the camera inside the tunnel.

const BG_COLOR := Color(0.008, 0.004, 0.02)

# Tunnel space: the cross-section is the square from (-1, -1) to (1, 1); the camera looks down +z.
const FOCAL := 0.55                              # Times the viewport height: smaller is a wider lens.
const Z_NEAR := 0.12                             # Lines closer than this are clipped.
const Z_FAR := 14.0                              # Where the tunnel fades out.
const RING_STEP := 0.7                           # Depth between the grid's cross rings.
const WALL_LINES := 4                            # Long lines along each wall, between its corners.
const SPEED := 2.4                               # Depth units per second.
const FADE_POWER := 1.1                         # How fast lines dim with depth.
const FADE_IN := 0.15                            # Last part of the depth (0..1 of Z_FAR) where new lines appear.

const HUE_SPEED := 0.04                          # Hue cycles per second.
const HUE_PER_DEPTH := 0.07                     # Hue shift per depth unit: the colors flow down the tunnel.
const SATURATION := 0.85

# The tunnel's centerline winds: per axis a sum of sine waves (amplitude, wavelength, phase), in depth units.
# The camera flies along it looking down its tangent, so the tunnel ahead visibly bends away.
const BEND_X: Array[Vector3] = [Vector3(1.6, 18.0, 0.0), Vector3(0.9, 27.0, 1.3)]
const BEND_Y: Array[Vector3] = [Vector3(1.1, 22.0, 2.1), Vector3(0.45, 13.0, 0.4)]
const BEND_PROBE := 0.05                         # Depth step for the centerline's slope and curvature.
const BANK := 1.2                                # Roll per unit of sideways curvature: the view leans into turns.
const STEER := 0.45                              # How far the move input shifts the camera.
const STEER_SMOOTHING := 4.0

const PULSE_BPM := 120.0
const PULSE_SHARPNESS := 8.0                     # Higher is a shorter flash on the beat.
const PULSE_GAIN := 0.5                          # Extra brightness on the beat.

const SOLID_COUNT := 7
const SOLID_SIZE := Vector2(0.1, 0.2)            # Half size range.
const SOLID_SPREAD := 0.6                        # Max |x| and |y| of a solid's center.
const SOLID_SPIN := Vector2(0.6, 1.8)            # Radians per second range.
const SOLID_SPEED := 0.8                         # Times SPEED: solids drift a little against the flight.

const SPARK_COUNT := 80
const SPARK_SPREAD := 0.95
const SPARK_SPEED := 1.8                         # Times SPEED: sparks streak past faster than the walls.
const SPARK_LENGTH := 0.5                        # Depth length of a streak.
const SPARK_COLOR := Color(1.0, 0.92, 0.85)
const SPARK_STRENGTH := 0.7

const GRID_GLOW := {"brightness": 2.5, "core": 1.2, "reach": 40.0}
const SOLID_GLOW := {"brightness": 4.0, "core": 1.5, "reach": 55.0}
const SPARK_GLOW := {"brightness": 3.0, "core": 0.8, "reach": 18.0}

# Wireframe solids: vertices in a unit box and edges as vertex index pairs. A new solid is a new entry here.
const SOLIDS: Array[Dictionary] = [
	{   # Cube.
		"vertices": [Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1),
			Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(-1, 1, 1), Vector3(1, 1, 1)],
		"edges": [0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, 4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7],
	},
	{   # Square pyramid.
		"vertices": [Vector3(-1, 1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(0, -1, 0)],
		"edges": [0, 1, 1, 2, 2, 3, 3, 0, 0, 4, 1, 4, 2, 4, 3, 4],
	},
	{   # Tetrahedron.
		"vertices": [Vector3(1, 1, 1), Vector3(1, -1, -1), Vector3(-1, 1, -1), Vector3(-1, -1, 1)],
		"edges": [0, 1, 0, 2, 0, 3, 1, 2, 1, 3, 2, 3],
	},
	{   # Octahedron.
		"vertices": [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0),
			Vector3(0, 0, 1), Vector3(0, 0, -1)],
		"edges": [0, 2, 0, 3, 0, 4, 0, 5, 1, 2, 1, 3, 1, 4, 1, 5, 2, 4, 2, 5, 3, 4, 3, 5],
	},
]


## A wireframe solid flying down the tunnel.
class Solid:
	var shape: Dictionary
	var pos: Vector3
	var size: float
	var axis: Vector3
	var spin: float
	var angle: float
	var hue: float


var _glow: Node2D   ## The glow layer: redraw it each frame.
var _glow_canvas: CanvasGlow
var _grid_glow := GlowStyles.style("tunnel_grid", GRID_GLOW)
var _solid_glow := GlowStyles.style("tunnel_solid", SOLID_GLOW)
var _spark_glow := GlowStyles.style("tunnel_spark", SPARK_GLOW)
var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _travel := 0.0
var _steer := Vector2.ZERO

# The cross-section points the long lines run through.
var _rails := PackedVector2Array()
var _solids: Array[Solid] = []
var _sparks := PackedVector3Array()

# The view for this frame: computed in _process, read while drawing.
var _center := Vector2.ZERO
var _focal := 1.0
var _bend_base := Vector2.ZERO                   # Centerline at the camera.
var _bend_slope := Vector2.ZERO                  # Its slope there: the direction the camera looks.
var _roll := 0.0
var _pulse := 0.0
var _ring_depths := PackedFloat32Array()


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)
	_rng.randomize()
	_build_rails()
	for i in SOLID_COUNT:
		_solids.append(_new_solid(lerpf(Z_NEAR, Z_FAR, (i + _rng.randf()) / SOLID_COUNT)))
	for i in SPARK_COUNT:
		_sparks.append(_new_spark(_rng.randf_range(Z_NEAR, Z_FAR)))
	_glow = NeonLine.add_glow(self, _draw_glow, GlowStyles.tonemap_material())
	_glow_canvas = CanvasGlow.new(_glow)
	_update_view(0.0)


# --- Setup ---

## Corners of the square cross-section and WALL_LINES evenly spaced points on each wall between them.
func _build_rails() -> void:
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for side in corners.size():
		var a := corners[side]
		var b := corners[(side + 1) % corners.size()]
		for i in WALL_LINES + 1:
			_rails.append(a.lerp(b, float(i) / (WALL_LINES + 1)))


func _new_solid(depth: float) -> Solid:
	var s := Solid.new()
	s.shape = SOLIDS[_rng.randi() % SOLIDS.size()]
	s.pos = Vector3(_rng.randf_range(-SOLID_SPREAD, SOLID_SPREAD), _rng.randf_range(-SOLID_SPREAD, SOLID_SPREAD), depth)
	s.size = _rng.randf_range(SOLID_SIZE.x, SOLID_SIZE.y)
	s.axis = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()
	if s.axis.is_zero_approx():
		s.axis = Vector3.UP
	s.spin = _rng.randf_range(SOLID_SPIN.x, SOLID_SPIN.y) * (1.0 if _rng.randf() < 0.5 else -1.0)
	s.angle = _rng.randf() * TAU
	s.hue = _rng.randf()
	return s


func _new_spark(depth: float) -> Vector3:
	return Vector3(_rng.randf_range(-SPARK_SPREAD, SPARK_SPREAD), _rng.randf_range(-SPARK_SPREAD, SPARK_SPREAD), depth)


# --- Frame ---

func _process(delta: float) -> void:
	_time += delta
	_travel += SPEED * delta
	_update_solids(delta)
	_update_sparks(delta)
	_update_view(delta)
	_glow.queue_redraw()


func _update_solids(delta: float) -> void:
	for i in _solids.size():
		var s := _solids[i]
		s.pos.z -= SPEED * SOLID_SPEED * delta
		s.angle += s.spin * delta
		if s.pos.z < Z_NEAR:
			_solids[i] = _new_solid(Z_FAR)


func _update_sparks(delta: float) -> void:
	for i in _sparks.size():
		var p := _sparks[i]
		p.z -= SPEED * SPARK_SPEED * delta
		_sparks[i] = _new_spark(Z_FAR) if p.z + SPARK_LENGTH < Z_NEAR else p


## Bend, steering, banking, beat and the depths of the grid rings for this frame.
func _update_view(delta: float) -> void:
	var size := get_viewport_rect().size
	_center = size * 0.5
	_focal = FOCAL * size.y
	_steer = _steer.lerp(InputActions.move_vector() * STEER, minf(1.0, STEER_SMOOTHING * delta))

	_bend_base = _centerline(_travel)
	var ahead := _centerline(_travel + BEND_PROBE)
	var behind := _centerline(_travel - BEND_PROBE)
	_bend_slope = (ahead - behind) / (2.0 * BEND_PROBE)
	var curvature := (ahead - 2.0 * _bend_base + behind) / (BEND_PROBE * BEND_PROBE)
	_roll = -curvature.x * BANK

	_pulse = PULSE_GAIN * pow(0.5 + 0.5 * cos(TAU * _time * PULSE_BPM / 60.0), PULSE_SHARPNESS)

	_ring_depths.clear()
	var z := RING_STEP - fposmod(_travel, RING_STEP)
	while z < Z_FAR:
		_ring_depths.append(z)
		z += RING_STEP


# --- Projection ---

## Tunnel-space points are relative to the centerline at their depth; relative to the camera they are shifted by
## how far the centerline has bent away from the camera's line of sight by then.
func _project(p: Vector3) -> Vector2:
	var bend := _centerline(_travel + p.z) - _bend_base - _bend_slope * p.z
	return _center + ((Vector2(p.x, p.y) + bend - _steer) * (_focal / p.z)).rotated(_roll)


func _centerline(depth: float) -> Vector2:
	return Vector2(_waves(BEND_X, depth), _waves(BEND_Y, depth))


static func _waves(waves: Array[Vector3], depth: float) -> float:
	var sum := 0.0
	for w in waves:
		sum += w.x * sin(TAU * depth / w.y + w.z)
	return sum


## Brightness by depth: full near the camera, dimming with depth, appearing from zero at the far end.
func _fade(z: float) -> float:
	var t := clampf(z / Z_FAR, 0.0, 1.0)
	return pow(1.0 - t, FADE_POWER) * clampf((1.0 - t) / FADE_IN, 0.0, 1.0)


## Tunnel color at depth `z`: the hue drifts with time and flows with the tunnel.
func _hue_color(hue: float, z: float) -> Color:
	return Color.from_hsv(fposmod(hue + HUE_SPEED * _time + (z + _travel) * HUE_PER_DEPTH, 1.0), SATURATION, 1.0)


## Glow of a 3D segment, clipped at Z_NEAR.
func _segment(a: Vector3, b: Vector3, color: Color, style: NeonLine.Style, strength: float) -> void:
	if a.z < Z_NEAR and b.z < Z_NEAR:
		return
	if a.z < Z_NEAR:
		a = a.lerp(b, (Z_NEAR - a.z) / (b.z - a.z))
	elif b.z < Z_NEAR:
		b = b.lerp(a, (Z_NEAR - b.z) / (a.z - b.z))
	NeonLine.halo(_glow_canvas, PackedVector2Array([_project(a), _project(b)]), color, style, strength)


# --- Drawing ---

func _draw_glow() -> void:
	_draw_grid()
	_draw_solids()
	_draw_sparks()


## Cross rings, and the long lines split between rings so their color and fade follow the depth.
func _draw_grid() -> void:
	var beat := 1.0 + _pulse
	for z in _ring_depths:
		var points := PackedVector2Array()
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
			points.append(_project(Vector3(corner.x, corner.y, z)))
		NeonLine.halo(_glow_canvas, points, _hue_color(0.0, z), _grid_glow, _fade(z) * beat)

	var near := Z_NEAR
	for far in _ring_depths:
		var mid := (near + far) * 0.5
		var color := _hue_color(0.0, mid)
		var strength := _fade(mid) * beat
		for r in _rails:
			_segment(Vector3(r.x, r.y, near), Vector3(r.x, r.y, far), color, _grid_glow, strength)
		near = far


func _draw_solids() -> void:
	var beat := 1.0 + _pulse
	for s in _solids:
		var basis := Basis(s.axis, s.angle)
		var points: Array[Vector3] = []
		for v: Vector3 in s.shape["vertices"]:
			points.append(s.pos + basis * v * s.size)
		var color := _hue_color(s.hue, s.pos.z)
		var strength := _fade(s.pos.z) * beat
		var edges: Array = s.shape["edges"]
		for i in range(0, edges.size(), 2):
			_segment(points[edges[i]], points[edges[i + 1]], color, _solid_glow, strength)


func _draw_sparks() -> void:
	for p in _sparks:
		_segment(p, p + Vector3(0.0, 0.0, SPARK_LENGTH), SPARK_COLOR, _spark_glow, _fade(p.z) * SPARK_STRENGTH)
