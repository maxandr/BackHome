extends Node2D
## Neon arena: a small neon ring auto-fires at flying neon darts.
## Move: WASD / arrows / gamepad. Restart after game over: R, Enter, Space, click or gamepad A / Start.
## Bindings are Input Map actions in project.godot (ADR 0002); their names are in InputActions.

const BG_COLOR := Color(0.015, 0.01, 0.035)
const GRID_COLOR := Color(0.45, 0.25, 1.0)
const GRID_STEP := 48.0
const GRID_SCROLL_SPEED := 12.0

const BULLET_COLOR := Color(0.65, 1.0, 1.0)
const BULLET_TAIL := 16.0
const PARTICLE_STREAK_TIME := 0.03   # A particle glows as a streak of its last this many seconds of flight...
const PARTICLE_STREAK_MIN := 1.0     # ...but at least its size times this long.
const RING_SEGMENTS := 48

# --- Neon glow of each element (NeonLine.Style presets: brightness, core px, reach px, optional fade) ---
# Everything in the arena is only light on the glow layer; the player and darts keep their presets in their scripts.
const GRID_GLOW := {"brightness": 0.08, "core": 0.8, "reach": 12.0}
const BULLET_GLOW := {"brightness": 3.0, "core": 1.0, "reach": 24.0}
const PARTICLE_GLOW := {"brightness": 4.0, "core": 1.0, "reach": 18.0}   # Times the particle's remaining life.
const RING_GLOW := {"brightness": 3.0, "core": 2.0, "reach": 40.0}       # Times the ring's remaining life.

const MUZZLE_BURST_COUNT := 2
const MUZZLE_BURST_SPEED := 90.0
const MUZZLE_BURST_SIZE := 1.5
const TARGET_SCREEN_INSET := 12.0

const BULLET_SPEED := 980.0
const BULLET_LIFE := 1.5
const BULLET_RADIUS := 3.0
const BULLET_BOUNDS_MARGIN := 50.0

const HIT_SCORE := 10
const KILL_SCORE := 100

const SHAKE_PLAYER_HIT := 14.0
const SHAKE_GAME_OVER := 20.0
const SHAKE_KILL := 8.0
const SHAKE_DECAY := 30.0

const HIT_BURST_COUNT := 6
const HIT_BURST_SPEED := 260.0
const HIT_BURST_SIZE := 2.5
const HIT_SPARK_COUNT := 3
const HIT_SPARK_SPEED := 160.0
const HIT_SPARK_SIZE := 1.5
const KILL_BURST_COUNT := 6
const KILL_BURST_SPEED := 320.0
const KILL_BURST_SIZE := 3.0
const KILL_FLASH_COUNT := 14
const KILL_FLASH_SPEED := 420.0
const KILL_FLASH_SIZE := 2.0
const KILL_RING_RADIUS := 110.0
const KILL_RING_LIFE := 0.5
const PLAYER_HIT_BURST_COUNT := 24
const PLAYER_HIT_BURST_SPEED := 380.0
const PLAYER_HIT_BURST_SIZE := 3.0

const SPAWN_FIRST_DELAY := 0.5
const SPAWN_MARGIN := 60.0
const SPAWN_BASE_CAP := 3
const SPAWN_CAP_STEP_TIME := 15.0
const SPAWN_MAX_CAP := 10
const SPAWN_INTERVAL_START := 2.4
const SPAWN_INTERVAL_MIN := 0.7
const SPAWN_INTERVAL_DECAY := 0.02
const SPAWN_SPEED_BONUS_RATE := 0.8
const SPAWN_SPEED_BONUS_MAX := 60.0


class Bullet:
	var pos: Vector2
	var prev_pos: Vector2
	var vel: Vector2
	var life: float


class Particle:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var color: Color
	var size: float


class Ring:
	var pos: Vector2
	var life: float
	var max_life: float
	var max_radius: float
	var color: Color


var _glow: Node2D
var _grid_glow := GlowStyles.style("arena_grid", GRID_GLOW)
var _bullet_glow := GlowStyles.style("arena_bullet", BULLET_GLOW)
var _particle_glow := GlowStyles.style("arena_particle", PARTICLE_GLOW)
var _ring_glow := GlowStyles.style("arena_explosion_ring", RING_GLOW)
var _score_label: Label
var _center_label: Label

var _darts: Array[Dart] = []
var _bullets: Array[Bullet] = []
var _particles: Array[Particle] = []
var _rings: Array[Ring] = []

var _player: Player
var _score := 0
var _time := 0.0
var _spawn_timer := SPAWN_FIRST_DELAY
var _shake := 0.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)

	# Additive HDR layer: the whole arena is drawn on it as neon light.
	_glow = NeonLine.add_glow(self, _draw_glow)

	_build_hud()
	_reset()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = NeonLine.TONEMAP_LAYER + 1    # Above the tone mapping, so the HUD keeps its colors.
	add_child(layer)

	_score_label = Label.new()
	_score_label.position = Vector2(18, 12)
	_style_label(_score_label, Player.COLOR, 22)
	layer.add_child(_score_label)

	_center_label = Label.new()
	_center_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_center_label, Dart.COLOR.lightened(0.2), 42)
	layer.add_child(_center_label)


func _style_label(label: Label, color: Color, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color.lightened(0.4))
	label.add_theme_color_override("font_shadow_color", Color(color, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	label.add_theme_constant_override("shadow_outline_size", 10)


func _reset() -> void:
	_darts.clear()
	_bullets.clear()
	_particles.clear()
	_rings.clear()
	_player = Player.new(get_viewport_rect().size * 0.5)
	_score = 0
	_time = 0.0
	_spawn_timer = SPAWN_FIRST_DELAY
	_shake = 0.0
	_center_label.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if not _player.is_alive() and event.is_action_pressed(InputActions.RESTART):
		get_viewport().set_input_as_handled()
		_reset()


func _process(delta: float) -> void:
	_time += delta

	_update_player(delta)
	if _player.is_alive():
		_update_spawning(delta)
	for d in _darts:
		d.update(delta, _player.pos)
	_update_bullets(delta)
	_check_bullet_hits()
	_remove_spent_bullets()
	_check_player_hits()
	_update_effects(delta)
	_remove_dead_darts()

	_shake = maxf(0.0, _shake - delta * SHAKE_DECAY)
	position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake

	_score_label.text = "SCORE  %d      LIVES  %d" % [_score, _player.lives]
	_glow.queue_redraw()


# --- Player ---------------------------------------------------------------

func _update_player(delta: float) -> void:
	_player.update(delta, InputActions.move_vector(), get_viewport_rect())
	if not _player.is_alive():
		return
	var target := _find_target()
	if _player.tick_fire(delta, target != null):
		_fire_bullet((_predict_position(target) - _player.pos).normalized())


func _fire_bullet(dir: Vector2) -> void:
	var b := Bullet.new()
	b.pos = _player.muzzle_pos(dir)
	b.prev_pos = b.pos
	b.vel = dir * BULLET_SPEED
	b.life = BULLET_LIFE
	_bullets.append(b)
	_burst(b.pos, Player.COLOR, MUZZLE_BURST_COUNT, MUZZLE_BURST_SPEED, MUZZLE_BURST_SIZE)


func _find_target() -> Dart:
	var screen := get_viewport_rect().grow(-TARGET_SCREEN_INSET)
	var best: Dart = null
	var best_dist := INF
	for d in _darts:
		if not screen.has_point(d.pos):
			continue
		var dist := d.pos.distance_squared_to(_player.pos)
		if dist < best_dist:
			best_dist = dist
			best = d
	return best


func _predict_position(d: Dart) -> Vector2:
	var t := d.pos.distance_to(_player.pos) / BULLET_SPEED
	return d.pos + d.velocity() * t


func _check_player_hits() -> void:
	if not _player.can_be_hit():
		return
	for d in _darts:
		if d.dead:
			continue
		if d.overlaps_circle(_player.pos, Player.RADIUS):
			d.kill()
			_on_dart_killed(d, false)
			_on_player_hit()
			return


func _on_player_hit() -> void:
	_shake = SHAKE_PLAYER_HIT
	_burst(_player.pos, Player.COLOR, PLAYER_HIT_BURST_COUNT, PLAYER_HIT_BURST_SPEED, PLAYER_HIT_BURST_SIZE)
	if _player.take_hit():
		_game_over()


func _game_over() -> void:
	_shake = SHAKE_GAME_OVER
	_burst(_player.pos, Player.COLOR, 60, 520.0, 3.5)
	_burst(_player.pos, Color.WHITE, 20, 300.0, 2.5)
	_add_ring(_player.pos, Player.COLOR, 160.0, 0.8)
	_center_label.text = "GAME OVER\nSCORE  %d\n\n[R] / click — restart" % _score


# --- Enemies --------------------------------------------------------------

func _update_spawning(delta: float) -> void:
	_spawn_timer -= delta
	var max_darts := mini(SPAWN_BASE_CAP + int(_time / SPAWN_CAP_STEP_TIME), SPAWN_MAX_CAP)
	if _spawn_timer <= 0.0 and _darts.size() < max_darts:
		_spawn_dart()
		_spawn_timer = maxf(SPAWN_INTERVAL_MIN, SPAWN_INTERVAL_START - _time * SPAWN_INTERVAL_DECAY)


func _spawn_dart() -> void:
	var size := get_viewport_rect().size
	var start: Vector2
	match randi() % 4:
		0: start = Vector2(randf() * size.x, -SPAWN_MARGIN)
		1: start = Vector2(randf() * size.x, size.y + SPAWN_MARGIN)
		2: start = Vector2(-SPAWN_MARGIN, randf() * size.y)
		_: start = Vector2(size.x + SPAWN_MARGIN, randf() * size.y)
	var heading := (size * 0.5 - start).angle()
	var speed_bonus := minf(_time * SPAWN_SPEED_BONUS_RATE, SPAWN_SPEED_BONUS_MAX)
	_darts.append(Dart.new(start, heading, speed_bonus))


func _on_dart_hit(_d: Dart, hit_pos: Vector2) -> void:
	_score += HIT_SCORE
	_burst(hit_pos, Dart.COLOR, HIT_BURST_COUNT, HIT_BURST_SPEED, HIT_BURST_SIZE)
	_burst(hit_pos, BULLET_COLOR, HIT_SPARK_COUNT, HIT_SPARK_SPEED, HIT_SPARK_SIZE)


func _on_dart_killed(d: Dart, by_player: bool) -> void:
	if by_player:
		_score += KILL_SCORE
	_shake = maxf(_shake, SHAKE_KILL)
	for p in d.outline_points():
		_burst(p, Dart.COLOR, KILL_BURST_COUNT, KILL_BURST_SPEED, KILL_BURST_SIZE)
	_burst(d.pos, Color.WHITE, KILL_FLASH_COUNT, KILL_FLASH_SPEED, KILL_FLASH_SIZE)
	_add_ring(d.pos, Dart.COLOR, KILL_RING_RADIUS, KILL_RING_LIFE)


func _remove_dead_darts() -> void:
	for i in range(_darts.size() - 1, -1, -1):
		if _darts[i].dead:
			_darts.remove_at(i)


# --- Bullets & effects ----------------------------------------------------

func _update_bullets(delta: float) -> void:
	for b in _bullets:
		b.prev_pos = b.pos
		b.pos += b.vel * delta
		b.life -= delta


# Runs after _check_bullet_hits, so a bullet that crossed a dart on its last frame still hits.
func _remove_spent_bullets() -> void:
	var bounds := get_viewport_rect().grow(BULLET_BOUNDS_MARGIN)
	for i in range(_bullets.size() - 1, -1, -1):
		var b := _bullets[i]
		if b.life <= 0.0 or not bounds.has_point(b.pos):
			_bullets.remove_at(i)


func _check_bullet_hits() -> void:
	for i in range(_bullets.size() - 1, -1, -1):
		var b := _bullets[i]
		for d in _darts:
			if d.dead or not d.hits_segment(b.prev_pos, b.pos, BULLET_RADIUS):
				continue
			var killed := d.take_hit()
			_on_dart_hit(d, b.pos)
			if killed:
				_on_dart_killed(d, true)
			_bullets.remove_at(i)
			break


func _burst(pos: Vector2, color: Color, count: int, speed: float, size: float) -> void:
	for i in count:
		var p := Particle.new()
		p.pos = pos
		p.vel = Vector2.from_angle(randf() * TAU) * randf_range(0.2, 1.0) * speed
		p.max_life = randf_range(0.35, 0.85)
		p.life = p.max_life
		p.color = color
		p.size = size * randf_range(0.6, 1.3)
		_particles.append(p)


func _add_ring(pos: Vector2, color: Color, radius: float, life: float) -> void:
	var r := Ring.new()
	r.pos = pos
	r.color = color
	r.max_radius = radius
	r.max_life = life
	r.life = life
	_rings.append(r)


func _update_effects(delta: float) -> void:
	var drag := pow(0.03, delta)
	for i in range(_particles.size() - 1, -1, -1):
		var p := _particles[i]
		p.pos += p.vel * delta
		p.vel *= drag
		p.life -= delta
		if p.life <= 0.0:
			_particles.remove_at(i)
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i].life -= delta
		if _rings[i].life <= 0.0:
			_rings.remove_at(i)




# --- Drawing --------------------------------------------------------------

## The whole arena is neon light on the glow layer: grid, darts, bullets, particles, rings and the player.
func _draw_glow() -> void:
	var g := _glow
	_draw_grid(g)
	for d in _darts:
		d.draw_glow(g)

	for b in _bullets:
		var tail := b.pos - b.vel.normalized() * BULLET_TAIL
		NeonLine.halo(g, PackedVector2Array([tail, b.pos]), BULLET_COLOR, _bullet_glow)

	for p in _particles:
		var k := p.life / p.max_life
		var dir := p.vel.normalized() if p.vel.length_squared() > 0.0 else Vector2.RIGHT
		var length := maxf(p.vel.length() * PARTICLE_STREAK_TIME, p.size * PARTICLE_STREAK_MIN)
		NeonLine.halo(g, PackedVector2Array([p.pos - dir * length, p.pos]), p.color, _particle_glow, k)

	for r in _rings:
		var k := r.life / r.max_life
		var radius := r.max_radius * (1.0 - k * k)
		NeonLine.halo(g, NeonLine.circle_points(r.pos, radius, RING_SEGMENTS), r.color, _ring_glow, k)

	_player.draw_glow(g)


## A dim scrolling neon grid behind everything.
func _draw_grid(ci: CanvasItem) -> void:
	var size := get_viewport_rect().size
	var shift := fmod(_time * GRID_SCROLL_SPEED, GRID_STEP)
	var x := -GRID_STEP + shift
	while x < size.x + GRID_STEP:
		NeonLine.halo(ci, PackedVector2Array([Vector2(x, -GRID_STEP), Vector2(x, size.y + GRID_STEP)]),
			GRID_COLOR, _grid_glow)
		x += GRID_STEP
	var y := -GRID_STEP + shift
	while y < size.y + GRID_STEP:
		NeonLine.halo(ci, PackedVector2Array([Vector2(-GRID_STEP, y), Vector2(size.x + GRID_STEP, y)]),
			GRID_COLOR, _grid_glow)
		y += GRID_STEP
