class_name BulletWeapon
extends Weapon
## Fires plain bullets in a pattern: count, spread (TAU = evenly around the circle), aimed or along the layer's
## angle, parallel lanes. The pattern is data, a new pattern is a preset.

const SPEED := 980.0
const LIFE := 1.5
const RADIUS := 3.0
const TAIL := 16.0
const BOUNDS_MARGIN := 50.0

const GLOW := {"brightness": 3.0, "core": 1.0, "reach": 24.0}   # NeonLine.Style preset.

var _glow := GlowStyles.style("arena_bullet", GLOW)

var count := 1               ## Bullets per volley.
var spread := 0.0            ## Total angle across the bullets, rad; TAU spreads them evenly around the circle.
var aimed := true            ## true: the volley is centered on the aim direction, false: on the passed base angle.
var lanes := 0.0             ## Sideways spacing between the bullets' start points, 0 = all from one point.


## One bullet: flies straight, hits the first enemy its swept segment touches.
class Bullet extends Projectile:
	var pos: Vector2
	var prev_pos: Vector2
	var vel: Vector2
	var life := LIFE
	var _start: Vector2
	var _spent := false
	var _glow: NeonLine.Style

	func _init(start: Vector2, dir: Vector2, bullet_color: Color, glow: NeonLine.Style) -> void:
		_glow = glow
		pos = start
		prev_pos = start
		_start = start
		vel = dir * SPEED
		color = bullet_color

	func update(delta: float, enemies: Array[Enemy], walls: ArenaWalls) -> Array[Hit]:
		prev_pos = pos
		pos += vel * delta
		life -= delta
		var wall_hit := walls.segment_hit(prev_pos, pos, RADIUS)
		if wall_hit != Vector2.INF:
			pos = wall_hit   # An enemy before the wall is still hit: the test below only covers up to the wall.
			_spent = true
		var hits: Array[Hit] = []
		for d in enemies:
			if d.dead or not d.hits_segment(prev_pos, pos, RADIUS):
				continue
			var hit := Hit.new()
			hit.enemy = d
			hit.pos = pos
			hit.color = color
			hits.append(hit)
			_spent = true
			break
		return hits

	func is_spent(bounds: Rect2) -> bool:
		return _spent or life <= 0.0 or not bounds.grow(BOUNDS_MARGIN).has_point(pos)

	func muzzle_pos() -> Vector2:
		return _start

	func draw_glow(g: GlowCanvas) -> void:
		var tail := pos - vel.normalized() * TAIL
		NeonLine.halo(g, PackedVector2Array([tail, pos]), color, _glow)


func fire(origin: Vector2, muzzle_radius: float, aim_dir: Vector2, base_angle: float,
		_enemies: Array[Enemy]) -> Array[Projectile]:
	var bullets: Array[Projectile] = []
	var dirs := directions(aim_dir, base_angle)
	for i in dirs.size():
		var start := origin + dirs[i] * muzzle_radius + dirs[i].orthogonal() * lane_offset(i)
		var b := Bullet.new(start, dirs[i], color, _glow)
		b.leader = i == 0
		bullets.append(b)
	return bullets


## Directions of one volley. With `spread` == TAU the bullets are evenly spaced around the circle, otherwise
## evenly across [-spread / 2, spread / 2] around the center; a single bullet goes straight along the center.
func directions(aim_dir: Vector2, base_angle: float) -> Array[Vector2]:
	var center := aim_dir.angle() if aimed else base_angle
	var dirs: Array[Vector2] = []
	for i in count:
		var angle := center
		if is_equal_approx(spread, TAU):
			angle += TAU * i / count
		elif count > 1:
			angle += lerpf(-spread * 0.5, spread * 0.5, float(i) / (count - 1))
		dirs.append(Vector2.from_angle(angle))
	return dirs


## Sideways offset of bullet `i`; the lanes are centered on the muzzle.
func lane_offset(i: int) -> float:
	return (i - (count - 1) * 0.5) * lanes
