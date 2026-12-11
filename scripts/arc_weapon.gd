class_name ArcWeapon
extends Weapon
## Chain lightning: strikes the nearest enemy within `reach`, then jumps to the nearest unhit enemy within
## `chain_range` of the last one, `chain` more times. Fires only when an enemy is in reach.

const LIFE := 0.22
const JITTER_INTERVAL := 0.03
const SEGMENTS_PER_LINK := 6
const JAG := 10.0             # Largest sideways offset of a jagged point.
const FLASH_RADIUS := 7.0
const FLASH_SEGMENTS := 12

const GLOW := {"brightness": 4.0, "core": 1.5, "reach": 30.0}        # NeonLine.Style presets.
const CORE_GLOW := {"brightness": 6.0, "core": 1.0, "reach": 8.0}

var _glow := GlowStyles.style("weapon_arc", GLOW)
var _core_glow := GlowStyles.style("weapon_arc_core", CORE_GLOW)

var reach := 300.0           ## First jump, from the player.
var chain := 4               ## Extra jumps.
var chain_range := 180.0     ## Longest jump between enemies.


## One lightning strike: damages the chained enemies on its first update and shows a flickering jagged path.
class Arc extends Projectile:
	var nodes := PackedVector2Array()    # Start point, then the chained enemies' positions at fire time.
	var targets: Array[Enemy] = []
	var life := LIFE
	var _jitter_timer := 0.0
	var _points := PackedVector2Array()
	var _struck := false
	var _glow: NeonLine.Style
	var _core_glow: NeonLine.Style

	func _init(start: Vector2, chained: Array[Enemy], arc_color: Color, glow: NeonLine.Style,
			core_glow: NeonLine.Style) -> void:
		_glow = glow
		_core_glow = core_glow
		nodes.append(start)
		for d in chained:
			nodes.append(d.pos)
		targets = chained
		color = arc_color

	func update(delta: float, _enemies: Array[Enemy], walls: ArenaWalls) -> Array[Hit]:
		var hits: Array[Hit] = []
		if not _struck:
			_struck = true
			_cut_at_wall(walls)
			for i in targets.size():
				if targets[i].dead:
					continue
				var hit := Hit.new()
				hit.enemy = targets[i]
				hit.pos = nodes[i + 1]
				hit.color = color
				hits.append(hit)
		life -= delta
		_jitter_timer -= delta
		if _jitter_timer <= 0.0:
			_jitter_timer = JITTER_INTERVAL
			_points = _jagged()
		return hits

	func is_spent(_bounds: Rect2) -> bool:
		return life <= 0.0

	func muzzle_pos() -> Vector2:
		return nodes[0]

	func draw_glow(g: GlowCanvas) -> void:
		var k := clampf(life / LIFE, 0.0, 1.0)
		NeonLine.halo(g, _points, color, _glow, k)
		NeonLine.halo(g, _points, Color.WHITE, _core_glow, k)
		for i in range(1, nodes.size()):
			NeonLine.halo(g, NeonLine.circle_points(nodes[i], FLASH_RADIUS * k, FLASH_SEGMENTS), color, _core_glow, k)

	## The lightning stops at the first wall on its way: the path ends there and the enemies beyond it are not hit.
	func _cut_at_wall(walls: ArenaWalls) -> void:
		for i in nodes.size() - 1:
			var wall_hit := walls.segment_hit(nodes[i], nodes[i + 1], 0.0)
			if wall_hit == Vector2.INF:
				continue
			nodes = nodes.slice(0, i + 1)
			nodes.append(wall_hit)
			targets = targets.slice(0, i)
			return

	## The nodes joined by links, each link split into points with random sideways offsets (the ends stay put).
	func _jagged() -> PackedVector2Array:
		var result := PackedVector2Array([nodes[0]])
		for i in nodes.size() - 1:
			var a := nodes[i]
			var b := nodes[i + 1]
			var side := (b - a).normalized().orthogonal()
			for j in range(1, SEGMENTS_PER_LINK):
				var p := a.lerp(b, float(j) / SEGMENTS_PER_LINK)
				result.append(p + side * randf_range(-JAG, JAG))
			result.append(b)
		return result


func can_fire(origin: Vector2, enemies: Array[Enemy]) -> bool:
	return Projectile.nearest_enemy(enemies, origin, reach) != null


func fire(origin: Vector2, muzzle_radius: float, _aim_dir: Vector2, _base_angle: float,
		enemies: Array[Enemy]) -> Array[Projectile]:
	var first := Projectile.nearest_enemy(enemies, origin, reach)
	if first == null:
		return []
	var chained: Array[Enemy] = [first]
	for i in chain:
		var next := Projectile.nearest_enemy(enemies, chained.back().pos, chain_range, chained)
		if next == null:
			break
		chained.append(next)
	var start := origin + (first.pos - origin).normalized() * muzzle_radius
	var arc := Arc.new(start, chained, color, _glow, _core_glow)
	arc.leader = true
	return [arc]
