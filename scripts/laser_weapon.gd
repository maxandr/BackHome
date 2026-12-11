class_name LaserWeapon
extends Weapon
## Scissor lasers: `beams` beams leave the player and sweep across the aim, each in the opposite direction to the
## previous one, so they cross over the target.

const WIDTH := 5.0            # Half thickness of the damaging beam.
const FADE_IN := 0.05         # Seconds of the beam's light fading in...
const FADE_OUT := 0.15        # ...and out at the end.
const FLARE_RADIUS := 6.0
const FLARE_SEGMENTS := 12
const CORE_LIGHTEN := 0.6

const GLOW := {"brightness": 4.0, "core": 2.0, "reach": 30.0}        # NeonLine.Style presets.
const CORE_GLOW := {"brightness": 6.0, "core": 1.0, "reach": 8.0}

var _glow := GlowStyles.style("weapon_laser", GLOW)
var _core_glow := GlowStyles.style("weapon_laser_core", CORE_GLOW)

var beams := 2
var sweep := 0.9             ## Angle swept by each beam, rad.
var duration := 0.5          ## Seconds one sweep lasts.
var length := 900.0
var hit_cooldown := 0.12     ## An enemy is hit by one beam at most once per this time.


## One sweeping beam; it follows the player through `set_anchor`.
class Beam extends Projectile:
	var origin: Vector2
	var t := 0.0
	var _start_angle: float
	var _end_angle: float
	var _duration: float
	var _length: float
	var _cooldown: float
	var _muzzle_radius: float
	var _cooldowns: Dictionary[Enemy, float] = {}
	var _end: Vector2   # The beam's tip, clipped at the first wall.
	var _glow: NeonLine.Style
	var _core_glow: NeonLine.Style

	func _init(start_origin: Vector2, muzzle_radius: float, from_angle: float, to_angle: float, sweep_time: float,
			beam_length: float, hit_cooldown: float, beam_color: Color, glow: NeonLine.Style, core_glow: NeonLine.Style) -> void:
		_glow = glow
		_core_glow = core_glow
		origin = start_origin
		_muzzle_radius = muzzle_radius
		_start_angle = from_angle
		_end_angle = to_angle
		_duration = sweep_time
		_length = beam_length
		_cooldown = hit_cooldown
		color = beam_color
		_end = _tip()

	func update(delta: float, enemies: Array[Enemy], walls: ArenaWalls) -> Array[Hit]:
		t += delta
		for d: Enemy in _cooldowns.keys():
			_cooldowns[d] -= delta
			if _cooldowns[d] <= 0.0 or d.dead:
				_cooldowns.erase(d)
		var hits: Array[Hit] = []
		var tip := _tip()
		var wall_hit := walls.segment_hit(origin, tip, 0.0)
		_end = wall_hit if wall_hit != Vector2.INF else tip
		for d in enemies:
			if d.dead or _cooldowns.has(d) or not d.hits_segment(origin, _end, WIDTH):
				continue
			var hit := Hit.new()
			hit.enemy = d
			hit.pos = Geometry2D.get_closest_point_to_segment(d.pos, origin, _end)
			hit.color = color
			hits.append(hit)
			_cooldowns[d] = _cooldown
		return hits

	func is_spent(_bounds: Rect2) -> bool:
		return t >= _duration

	func muzzle_pos() -> Vector2:
		return origin

	func set_anchor(pos: Vector2) -> void:
		origin = pos + _dir() * _muzzle_radius

	func draw_glow(g: GlowCanvas) -> void:
		var k := clampf(minf(t / FADE_IN, (_duration - t) / FADE_OUT), 0.0, 1.0)
		var line := PackedVector2Array([origin, _end])
		NeonLine.halo(g, line, color, _glow, k)
		NeonLine.halo(g, line, color.lightened(CORE_LIGHTEN), _core_glow, k)
		NeonLine.halo(g, NeonLine.circle_points(origin, FLARE_RADIUS * k, FLARE_SEGMENTS), color, _core_glow, k)

	func _angle() -> float:
		return lerpf(_start_angle, _end_angle, smoothstep(0.0, 1.0, t / _duration))

	func _dir() -> Vector2:
		return Vector2.from_angle(_angle())

	func _tip() -> Vector2:
		return origin + _dir() * _length


func fire(origin: Vector2, muzzle_radius: float, aim_dir: Vector2, _base_angle: float,
		_enemies: Array[Enemy]) -> Array[Projectile]:
	var result: Array[Projectile] = []
	var aim_angle := aim_dir.angle()
	for k in beams:
		var direction := 1.0 if k % 2 == 0 else -1.0
		var from_angle := aim_angle - direction * sweep * 0.5
		var to_angle := aim_angle + direction * sweep * 0.5
		var start := origin + Vector2.from_angle(from_angle) * muzzle_radius
		var b := Beam.new(start, muzzle_radius, from_angle, to_angle, duration, length, hit_cooldown, color, _glow, _core_glow)
		b.leader = k == 0
		result.append(b)
	return result
