class_name ArenaWalls
extends RefCounted
## Neon walls scattered over the endless arena as obstacles: generated lazily per world chunk, answers collision
## queries and draws itself.
## Plain data class (ADR 0001): it knows nothing about the root script; the root passes in the visible rect and the
## players / darts / projectiles ask it questions.

const CHUNK_SIZE := 640.0
const WALLS_PER_CHUNK_MAX := 2      # Each chunk gets 0..this many walls.
const LENGTH_MIN := 140.0
const LENGTH_MAX := 360.0
const HALF_WIDTH := 6.0
const SAFE_RADIUS := 260.0          # No wall comes closer than this to the spawn point.
const MOVE_STEP := 6.0              # Longest sub-step of `move_circle`, px.
const KEEP_CHUNKS := 2.0            # Chunks are dropped this many chunk sizes outside the view.
const COLOR := Color(1.0, 0.6, 0.2)

const GLOW := {"brightness": 3.0, "core": 2.0, "reach": 36.0}   # NeonLine.Style preset.

static var _glow := GlowStyles.style("arena_wall", GLOW)


## One wall: the center line a-b, thickened by HALF_WIDTH.
class Wall:
	var a: Vector2
	var b: Vector2

	func _init(from: Vector2, to: Vector2) -> void:
		a = from
		b = to

	## The rectangle around the segment, thickened by `HALF_WIDTH + extra` on each side and extended by the same at
	## both ends.
	func corners(extra: float) -> PackedVector2Array:
		var reach := HALF_WIDTH + extra
		var dir := (b - a).normalized()
		var side := dir.orthogonal() * reach
		var start := a - dir * reach
		var end := b + dir * reach
		return PackedVector2Array([start + side, end + side, end - side, start - side])

	func bounds() -> Rect2:
		return Rect2(a, Vector2.ZERO).expand(b).grow(HALF_WIDTH)


var _spawn: Vector2
var _layout_seed: int
var _chunks: Dictionary[Vector2i, Array] = {}   # Chunk coordinates -> Array of Wall.


func _init(spawn: Vector2, layout_seed: int) -> void:
	_spawn = spawn
	_layout_seed = layout_seed


## Makes sure every chunk near `view` exists and drops the ones far outside it.
func update(view: Rect2) -> void:
	var near := view.grow(CHUNK_SIZE)
	var first := _chunk_of(near.position)
	var last := _chunk_of(near.end)
	for cx in range(first.x, last.x + 1):
		for cy in range(first.y, last.y + 1):
			var key := Vector2i(cx, cy)
			if not _chunks.has(key):
				_chunks[key] = _generate_chunk(key)
	var keep := view.grow(CHUNK_SIZE * KEEP_CHUNKS)
	for key: Vector2i in _chunks.keys():
		if not keep.intersects(Rect2(Vector2(key) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE)):
			_chunks.erase(key)


## Pushes a circle out of every nearby wall; returns `pos` itself when there is no contact.
func resolve_circle(pos: Vector2, radius: float) -> Vector2:
	return _resolve(pos, radius, _walls_near(Rect2(pos, Vector2.ZERO).grow(radius)))


## Moves a circle by `motion` in small sub-steps, so it slides along walls and cannot tunnel through them even at
## dash speed. Returns the final position.
func move_circle(from: Vector2, motion: Vector2, radius: float) -> Vector2:
	var near := _walls_near(Rect2(from, Vector2.ZERO).expand(from + motion).grow(radius))
	var steps := maxi(1, ceili(motion.length() / MOVE_STEP))
	var step := motion / steps
	var pos := from
	for i in steps:
		pos = _resolve(pos + step, radius, near)
	return pos


## The first point along `from` -> `to` where a circle of `radius` enters a wall; `Vector2.INF` if nothing is hit.
func segment_hit(from: Vector2, to: Vector2, radius: float) -> Vector2:
	var best := Vector2.INF
	var best_dist := INF
	for w in _walls_near(Rect2(from, Vector2.ZERO).expand(to).grow(radius)):
		var poly := w.corners(radius)
		if Geometry2D.is_point_in_polygon(from, poly):
			return from
		for i in poly.size():
			var hit: Variant = Geometry2D.segment_intersects_segment(from, to, poly[i], poly[(i + 1) % poly.size()])
			if hit == null:
				continue
			var dist := from.distance_squared_to(hit)
			if dist < best_dist:
				best_dist = dist
				best = hit
	return best


## The walls on screen as neon outlines.
func draw_glow(ci: CanvasItem, view: Rect2) -> void:
	for w in _walls_near(view):
		if not w.bounds().intersects(view):
			continue
		var outline := w.corners(0.0)
		outline.append(outline[0])
		NeonLine.halo(ci, outline, COLOR, _glow)


func _resolve(pos: Vector2, radius: float, walls: Array[Wall]) -> Vector2:
	var min_dist := radius + HALF_WIDTH
	for pass_index in 2:   # The second pass settles corners between two walls.
		for w in walls:
			var closest := Geometry2D.get_closest_point_to_segment(pos, w.a, w.b)
			var offset := pos - closest
			var dist := offset.length()
			if dist >= min_dist:
				continue
			var normal := offset / dist if dist > 0.0 else (w.b - w.a).orthogonal().normalized()
			if normal == Vector2.ZERO:
				normal = Vector2.UP
			pos = closest + normal * min_dist
	return pos


## Walls of the loaded chunks that can reach `area`: a wall belongs to the chunk of its center, so the chunks are
## searched out to one wall length around it.
func _walls_near(area: Rect2) -> Array[Wall]:
	var reach := area.grow(LENGTH_MAX)
	var first := _chunk_of(reach.position)
	var last := _chunk_of(reach.end)
	var result: Array[Wall] = []
	for cx in range(first.x, last.x + 1):
		for cy in range(first.y, last.y + 1):
			var chunk: Array = _chunks.get(Vector2i(cx, cy), [])
			for w: Wall in chunk:
				result.append(w)
	return result


## The same chunk always gets the same walls: its generator is seeded from the layout seed and its coordinates.
func _generate_chunk(key: Vector2i) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_layout_seed, key.x, key.y])
	var walls: Array = []
	for i in rng.randi_range(0, WALLS_PER_CHUNK_MAX):
		var center := (Vector2(key) + Vector2(rng.randf(), rng.randf())) * CHUNK_SIZE
		var half := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(LENGTH_MIN, LENGTH_MAX) * 0.5
		var wall := Wall.new(center - half, center + half)
		if Geometry2D.get_closest_point_to_segment(_spawn, wall.a, wall.b).distance_to(_spawn) >= SAFE_RADIUS:
			walls.append(wall)
	return walls


func _chunk_of(point: Vector2) -> Vector2i:
	return Vector2i((point / CHUNK_SIZE).floor())
