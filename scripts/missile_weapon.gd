class_name MissileWeapon
extends Weapon
## Swarm: homing missiles launched along the muzzle's direction (`count` > 1 fans them evenly around it); each
## flies straight for a moment, then
## turns toward the nearest enemy and explodes on contact, damaging every enemy in the blast.

const LAUNCH_SPEED := 260.0
const MAX_SPEED := 760.0
const ACCEL := 1400.0
const ARM_TIME := 0.18       # Flies straight this long, then homes.
const TURN_RATE := 7.0       # rad/s
const SEEK_RANGE := 900.0
const LIFE := 2.2            # A missile still flying after this long explodes.
const HIT_RADIUS := 4.0
const BLAST_RADIUS := 46.0
const BLAST_TIME := 0.3
const TRAIL_POINTS := 10
const TRAIL_STRENGTH := 0.5
const HEAD_LENGTH := 10.0
const BLAST_SEGMENTS := 24
const BOUNDS_MARGIN := 80.0

const GLOW := {"brightness": 3.5, "core": 1.2, "reach": 22.0}         # NeonLine.Style presets.
const BLAST_GLOW := {"brightness": 4.0, "core": 2.0, "reach": 36.0}

var _glow := GlowStyles.style("weapon_missile", GLOW)
var _blast_glow := GlowStyles.style("weapon_missile_blast", BLAST_GLOW)

var count := 5               ## Missiles per volley from one muzzle, evenly around its direction.


## One missile: flying (then homing), then exploding.
class Missile extends Projectile:
	var pos: Vector2
	var prev_pos: Vector2
	var heading: float
	var speed := LAUNCH_SPEED
	var age := 0.0
	var trail := PackedVector2Array()
	var exploding := false
	var blast_time := 0.0
	var _start: Vector2
	var _glow: NeonLine.Style
	var _blast_glow: NeonLine.Style

	func _init(start: Vector2, launch_heading: float, missile_color: Color, glow: NeonLine.Style,
			blast_glow: NeonLine.Style) -> void:
		_glow = glow
		_blast_glow = blast_glow
		pos = start
		prev_pos = start
		_start = start
		heading = launch_heading
		color = missile_color
		trail.append(start)

	func update(delta: float, enemies: Array[Enemy], walls: ArenaWalls) -> Array[Hit]:
		if exploding:
			blast_time += delta
			return []
		age += delta
		prev_pos = pos
		if age >= ARM_TIME:
			var target := Projectile.nearest_enemy(enemies, pos, SEEK_RANGE)
			if target != null:
				heading = rotate_toward(heading, (target.pos - pos).angle(), TURN_RATE * delta)
		speed = minf(speed + ACCEL * delta, MAX_SPEED)
		pos += Vector2.from_angle(heading) * speed * delta
		var wall_hit := walls.segment_hit(prev_pos, pos, HIT_RADIUS)
		var hit_wall := wall_hit != Vector2.INF
		if hit_wall:
			pos = wall_hit
		trail.append(pos)
		if trail.size() > TRAIL_POINTS:
			trail.remove_at(0)
		if hit_wall or age >= LIFE or _touches_enemy(enemies):
			return _explode(enemies)
		return []

	func is_spent(bounds: Rect2) -> bool:
		if exploding:
			return blast_time >= BLAST_TIME
		return not bounds.grow(BOUNDS_MARGIN).has_point(pos)

	func muzzle_pos() -> Vector2:
		return _start

	func draw_glow(g: GlowCanvas) -> void:
		if exploding:
			var k := clampf(blast_time / BLAST_TIME, 0.0, 1.0)
			var radius := BLAST_RADIUS * (1.0 - (1.0 - k) * (1.0 - k))
			NeonLine.halo(g, NeonLine.circle_points(pos, radius, BLAST_SEGMENTS), color, _blast_glow, 1.0 - k)
			return
		NeonLine.halo(g, trail, color, _glow, TRAIL_STRENGTH)
		var head := pos - Vector2.from_angle(heading) * HEAD_LENGTH
		NeonLine.halo(g, PackedVector2Array([head, pos]), color.lightened(0.5), _glow)

	func _touches_enemy(enemies: Array[Enemy]) -> bool:
		for d in enemies:
			if not d.dead and d.hits_segment(prev_pos, pos, HIT_RADIUS):
				return true
		return false

	func _explode(enemies: Array[Enemy]) -> Array[Hit]:
		exploding = true
		var hits: Array[Hit] = []
		for d in enemies:
			if d.dead or not d.overlaps_circle(pos, BLAST_RADIUS):
				continue
			var hit := Hit.new()
			hit.enemy = d
			hit.pos = d.pos
			hit.color = color
			hits.append(hit)
		return hits


func fire(origin: Vector2, muzzle_radius: float, _aim_dir: Vector2, base_angle: float,
		_enemies: Array[Enemy]) -> Array[Projectile]:
	var result: Array[Projectile] = []
	for i in count:
		var angle := base_angle + TAU * i / count
		var m := Missile.new(origin + Vector2.from_angle(angle) * muzzle_radius, angle, color, _glow, _blast_glow)
		m.leader = i == 0
		result.append(m)
	return result
