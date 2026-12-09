extends Node2D
## Neon arena: a small glowing orb auto-fires at flying neon snakes.
## Move: WASD / arrows. Restart after game over: R, Enter or click.

const BG_COLOR := Color(0.015, 0.01, 0.035)
const GRID_COLOR := Color(0.45, 0.25, 1.0, 0.07)
const GRID_STEP := 48.0

const PLAYER_COLOR := Color(0.25, 1.0, 1.0)
const BULLET_COLOR := Color(0.65, 1.0, 1.0)
const ENEMY_COLOR := Color(1.0, 0.1, 0.28)
const ENEMY_FILL := Color(0.22, 0.01, 0.06)
const ENEMY_CORE := Color(1.0, 0.6, 0.7)

const PLAYER_RADIUS := 9.0
const PLAYER_SPEED := 330.0
const PLAYER_MAX_LIVES := 5
const INVULN_TIME := 1.5
const FIRE_INTERVAL := 0.22
const BULLET_SPEED := 980.0
const BULLET_LIFE := 1.5

const SEGMENT_SPACING := 10.0
const HEAD_RADIUS := 9.0
const TAIL_RADIUS := 3.0
const MIN_SEGMENTS := 3


class Bullet:
	var pos: Vector2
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


class Snake:
	var segments: Array[Vector2] = []
	var heading := 0.0
	var speed := 150.0
	var turn_rate := 2.4
	var wiggle_freq := 6.0
	var wiggle_amp := 0.7
	var time := 0.0
	var orbit_angle := 0.0
	var orbit_speed := 0.6
	var orbit_radius := 220.0
	var offset := 0.0
	var flash := 0.0
	var dead := false

	func radius_at(i: int) -> float:
		var n := segments.size()
		if n <= 1:
			return HEAD_RADIUS
		return lerpf(HEAD_RADIUS, TAIL_RADIUS, float(i) / float(n - 1))

	func move_dir() -> Vector2:
		return Vector2.from_angle(heading + sin(time * wiggle_freq) * wiggle_amp)


var _bg: Node2D
var _glow: Node2D
var _score_label: Label
var _center_label: Label

var _snakes: Array[Snake] = []
var _bullets: Array[Bullet] = []
var _particles: Array[Particle] = []
var _rings: Array[Ring] = []

var _player_pos := Vector2.ZERO
var _aim_dir := Vector2.RIGHT
var _alive := true
var _lives := PLAYER_MAX_LIVES
var _invuln := 0.0
var _score := 0
var _time := 0.0
var _fire_timer := 0.0
var _spawn_timer := 1.0
var _shake := 0.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)

	_bg = Node2D.new()
	_bg.z_index = -1
	add_child(_bg)
	_bg.draw.connect(_draw_background)

	# Additive layer for the glow halos, drawn behind the solid cores.
	_glow = Node2D.new()
	_glow.show_behind_parent = true
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	add_child(_glow)
	_glow.draw.connect(_draw_glow)

	_build_hud()
	_reset()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_score_label = Label.new()
	_score_label.position = Vector2(18, 12)
	_style_label(_score_label, PLAYER_COLOR, 22)
	layer.add_child(_score_label)

	_center_label = Label.new()
	_center_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label(_center_label, ENEMY_COLOR.lightened(0.2), 42)
	layer.add_child(_center_label)


func _style_label(label: Label, color: Color, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color.lightened(0.4))
	label.add_theme_color_override("font_shadow_color", Color(color, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	label.add_theme_constant_override("shadow_outline_size", 10)


func _reset() -> void:
	_snakes.clear()
	_bullets.clear()
	_particles.clear()
	_rings.clear()
	_player_pos = get_viewport_rect().size * 0.5
	_alive = true
	_lives = PLAYER_MAX_LIVES
	_invuln = INVULN_TIME
	_score = 0
	_time = 0.0
	_fire_timer = 0.0
	_spawn_timer = 0.5
	_center_label.text = ""


func _unhandled_input(event: InputEvent) -> void:
	if _alive:
		return
	var restart := false
	if event is InputEventKey and event.pressed and not event.echo:
		restart = event.physical_keycode in [KEY_R, KEY_ENTER, KEY_SPACE]
	elif event is InputEventMouseButton and event.pressed:
		restart = true
	if restart:
		_reset()


func _process(delta: float) -> void:
	_time += delta
	_invuln = maxf(0.0, _invuln - delta)

	if _alive:
		_update_player(delta)
		_update_spawning(delta)
	for s in _snakes:
		_update_snake(s, delta)
	_update_bullets(delta)
	_check_bullet_hits()
	if _alive:
		_check_player_hits()
	_update_effects(delta)
	_remove_dead_snakes()

	_shake = maxf(0.0, _shake - delta * 30.0)
	position = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake

	_score_label.text = "SCORE  %d      LIVES  %d" % [_score, _lives]
	queue_redraw()
	_glow.queue_redraw()
	_bg.queue_redraw()


# --- Player ---------------------------------------------------------------

func _input_vector() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.normalized()


func _update_player(delta: float) -> void:
	var size := get_viewport_rect().size
	var margin := Vector2(PLAYER_RADIUS, PLAYER_RADIUS)
	_player_pos = (_player_pos + _input_vector() * PLAYER_SPEED * delta).clamp(margin, size - margin)

	_fire_timer -= delta
	var target := _find_target()
	if target == null:
		return
	_aim_dir = (_predict_head(target) - _player_pos).normalized()
	if _fire_timer <= 0.0:
		_fire_timer = FIRE_INTERVAL
		var b := Bullet.new()
		b.pos = _player_pos + _aim_dir * (PLAYER_RADIUS + 4.0)
		b.vel = _aim_dir * BULLET_SPEED
		b.life = BULLET_LIFE
		_bullets.append(b)
		_burst(b.pos, PLAYER_COLOR, 2, 90.0, 1.5)


func _find_target() -> Snake:
	var screen := get_viewport_rect().grow(-12.0)
	var best: Snake = null
	var best_dist := INF
	for s in _snakes:
		var head := s.segments[0]
		if not screen.has_point(head):
			continue
		var d := head.distance_squared_to(_player_pos)
		if d < best_dist:
			best_dist = d
			best = s
	return best


func _predict_head(s: Snake) -> Vector2:
	var head := s.segments[0]
	var t := head.distance_to(_player_pos) / BULLET_SPEED
	return head + s.move_dir() * s.speed * t


func _check_player_hits() -> void:
	if _invuln > 0.0:
		return
	for s in _snakes:
		if s.dead:
			continue
		for i in s.segments.size():
			var r := s.radius_at(i) + PLAYER_RADIUS
			if s.segments[i].distance_squared_to(_player_pos) < r * r:
				_kill_snake(s, false)
				_lives -= 1
				_invuln = INVULN_TIME
				_shake = 14.0
				_burst(_player_pos, PLAYER_COLOR, 24, 380.0, 3.0)
				if _lives <= 0:
					_game_over()
				return


func _game_over() -> void:
	_alive = false
	_shake = 20.0
	_burst(_player_pos, PLAYER_COLOR, 60, 520.0, 3.5)
	_burst(_player_pos, Color.WHITE, 20, 300.0, 2.5)
	_add_ring(_player_pos, PLAYER_COLOR, 160.0, 0.8)
	_center_label.text = "GAME OVER\nSCORE  %d\n\n[R] / click — restart" % _score


# --- Snakes ---------------------------------------------------------------

func _update_spawning(delta: float) -> void:
	_spawn_timer -= delta
	var max_snakes := mini(3 + int(_time / 15.0), 10)
	if _spawn_timer <= 0.0 and _snakes.size() < max_snakes:
		_spawn_snake()
		_spawn_timer = maxf(0.7, 2.4 - _time * 0.02)


func _spawn_snake() -> void:
	var size := get_viewport_rect().size
	var margin := 60.0
	var start: Vector2
	match randi() % 4:
		0: start = Vector2(randf() * size.x, -margin)
		1: start = Vector2(randf() * size.x, size.y + margin)
		2: start = Vector2(-margin, randf() * size.y)
		_: start = Vector2(size.x + margin, randf() * size.y)

	var s := Snake.new()
	s.heading = (size * 0.5 - start).angle()
	s.speed = randf_range(130.0, 190.0) + minf(_time * 0.8, 60.0)
	s.turn_rate = randf_range(2.0, 3.0)
	s.wiggle_freq = randf_range(5.0, 7.5)
	s.wiggle_amp = randf_range(0.5, 0.85)
	s.orbit_angle = randf() * TAU
	s.orbit_speed = randf_range(0.4, 0.9) * (1.0 if randf() < 0.5 else -1.0)
	s.orbit_radius = randf_range(180.0, 320.0)
	s.offset = randf() * TAU
	s.time = randf() * 10.0

	var count := randi_range(8, 13) + mini(int(_time / 20.0), 6)
	var back := -Vector2.from_angle(s.heading)
	for i in count:
		s.segments.append(start + back * SEGMENT_SPACING * i)
	_snakes.append(s)


func _update_snake(s: Snake, delta: float) -> void:
	s.time += delta
	s.flash = maxf(0.0, s.flash - delta * 5.0)
	s.orbit_angle += s.orbit_speed * delta

	# Circle around the player, periodically tightening the orbit to dive in.
	var dive := 0.1 + 0.9 * (0.5 + 0.5 * sin(s.time * 0.35 + s.offset))
	var target := _player_pos + Vector2.from_angle(s.orbit_angle) * s.orbit_radius * dive
	s.heading = rotate_toward(s.heading, (target - s.segments[0]).angle(), s.turn_rate * delta)
	s.segments[0] += s.move_dir() * s.speed * delta

	# Each segment trails the previous one at a fixed distance.
	for i in range(1, s.segments.size()):
		var d := s.segments[i] - s.segments[i - 1]
		if d.length_squared() > 0.0001:
			s.segments[i] = s.segments[i - 1] + d.normalized() * SEGMENT_SPACING


func _damage_snake(s: Snake, hit_pos: Vector2) -> void:
	s.flash = 1.0
	_score += 10
	_burst(hit_pos, ENEMY_COLOR, 6, 260.0, 2.5)
	_burst(hit_pos, BULLET_COLOR, 3, 160.0, 1.5)
	if s.segments.size() > MIN_SEGMENTS:
		var tail: Vector2 = s.segments.pop_back()
		_burst(tail, ENEMY_COLOR, 5, 140.0, 2.0)
	else:
		_kill_snake(s, true)


func _kill_snake(s: Snake, by_player: bool) -> void:
	if s.dead:
		return
	s.dead = true
	if by_player:
		_score += 100
	_shake = maxf(_shake, 8.0)
	for seg in s.segments:
		_burst(seg, ENEMY_COLOR, 6, 320.0, 3.0)
	_burst(s.segments[0], Color.WHITE, 14, 420.0, 2.0)
	_add_ring(s.segments[0], ENEMY_COLOR, 110.0, 0.5)


func _remove_dead_snakes() -> void:
	for i in range(_snakes.size() - 1, -1, -1):
		if _snakes[i].dead:
			_snakes.remove_at(i)


# --- Bullets & effects ----------------------------------------------------

func _update_bullets(delta: float) -> void:
	var bounds := get_viewport_rect().grow(50.0)
	for i in range(_bullets.size() - 1, -1, -1):
		var b := _bullets[i]
		b.pos += b.vel * delta
		b.life -= delta
		if b.life <= 0.0 or not bounds.has_point(b.pos):
			_bullets.remove_at(i)


func _check_bullet_hits() -> void:
	for i in range(_bullets.size() - 1, -1, -1):
		var b := _bullets[i]
		var hit := false
		for s in _snakes:
			if s.dead:
				continue
			for j in s.segments.size():
				var r := s.radius_at(j) + 3.0
				if b.pos.distance_squared_to(s.segments[j]) < r * r:
					hit = true
					break
			if hit:
				_damage_snake(s, b.pos)
				break
		if hit:
			_bullets.remove_at(i)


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

func _draw_background() -> void:
	var size := get_viewport_rect().size
	var shift := fmod(_time * 12.0, GRID_STEP)
	var x := -GRID_STEP + shift
	while x < size.x + GRID_STEP:
		_bg.draw_line(Vector2(x, -GRID_STEP), Vector2(x, size.y + GRID_STEP), GRID_COLOR, 1.0)
		x += GRID_STEP
	var y := -GRID_STEP + shift
	while y < size.y + GRID_STEP:
		_bg.draw_line(Vector2(-GRID_STEP, y), Vector2(size.x + GRID_STEP, y), GRID_COLOR, 1.0)
		y += GRID_STEP


func _player_visible() -> bool:
	return _alive and (_invuln <= 0.0 or int(_time * 16.0) % 2 == 0)


func _snake_color(s: Snake) -> Color:
	return ENEMY_COLOR.lerp(Color.WHITE, s.flash * 0.7)


func _draw_glow() -> void:
	var g := _glow
	for s in _snakes:
		var col := _snake_color(s)
		for i in s.segments.size():
			var r := s.radius_at(i)
			g.draw_circle(s.segments[i], r * 3.6, Color(col, 0.06))
			g.draw_circle(s.segments[i], r * 2.1, Color(col, 0.14))

	for b in _bullets:
		var tail := b.pos - b.vel.normalized() * 16.0
		g.draw_line(tail, b.pos, Color(BULLET_COLOR, 0.25), 9.0)
		g.draw_circle(b.pos, 9.0, Color(BULLET_COLOR, 0.2))

	for p in _particles:
		var k := p.life / p.max_life
		g.draw_circle(p.pos, p.size * 3.0 * k, Color(p.color, 0.22 * k))

	for r in _rings:
		var k := r.life / r.max_life
		var radius := r.max_radius * (1.0 - k * k)
		g.draw_arc(r.pos, radius, 0.0, TAU, 48, Color(r.color, 0.35 * k), 10.0)

	if _player_visible():
		var pulse := 1.0 + 0.12 * sin(_time * 6.0)
		g.draw_circle(_player_pos, 40.0 * pulse, Color(PLAYER_COLOR, 0.09))
		g.draw_circle(_player_pos, 22.0 * pulse, Color(PLAYER_COLOR, 0.2))
		g.draw_circle(_player_pos, 13.0, Color(PLAYER_COLOR, 0.25))


func _draw() -> void:
	# Snakes: tail first so the head ends up on top; overlapping rings read as scales.
	for s in _snakes:
		var col := _snake_color(s)
		for i in range(s.segments.size() - 1, -1, -1):
			var p := s.segments[i]
			var r := s.radius_at(i)
			draw_circle(p, r, ENEMY_FILL, true, -1.0, true)
			draw_arc(p, r, 0.0, TAU, 20, col, 1.6 if i > 0 else 2.4, true)
			if i > 0:
				draw_circle(p, r * 0.3, ENEMY_CORE.lerp(Color.WHITE, s.flash), true, -1.0, true)
		var head := s.segments[0]
		var fwd := s.move_dir()
		var side := fwd.orthogonal()
		for e in [-1.0, 1.0]:
			draw_circle(head + fwd * 3.5 + side * 3.8 * e, 1.9, Color.WHITE, true, -1.0, true)

	for b in _bullets:
		var tail := b.pos - b.vel.normalized() * 14.0
		draw_line(tail, b.pos, BULLET_COLOR, 2.5, true)
		draw_circle(b.pos, 2.4, Color.WHITE, true, -1.0, true)

	for p in _particles:
		var k := p.life / p.max_life
		draw_circle(p.pos, maxf(0.5, p.size * k), Color(p.color.lightened(0.3), k), true, -1.0, true)

	for r in _rings:
		var k := r.life / r.max_life
		var radius := r.max_radius * (1.0 - k * k)
		draw_arc(r.pos, radius, 0.0, TAU, 48, Color(r.color.lightened(0.3), k), 2.0, true)

	if _player_visible():
		draw_circle(_player_pos, PLAYER_RADIUS, Color(PLAYER_COLOR, 0.25), true, -1.0, true)
		draw_arc(_player_pos, PLAYER_RADIUS, 0.0, TAU, 32, PLAYER_COLOR, 2.5, true)
		draw_circle(_player_pos, PLAYER_RADIUS * 0.4, Color.WHITE, true, -1.0, true)
		# Aim notch and a spinning orbit arc.
		draw_line(_player_pos + _aim_dir * (PLAYER_RADIUS + 3.0), _player_pos + _aim_dir * (PLAYER_RADIUS + 9.0), PLAYER_COLOR, 2.5, true)
		var a := _time * 4.0
		draw_arc(_player_pos, PLAYER_RADIUS + 6.0, a, a + 1.3, 12, Color(PLAYER_COLOR, 0.8), 1.5, true)
		draw_arc(_player_pos, PLAYER_RADIUS + 6.0, a + PI, a + PI + 1.3, 12, Color(PLAYER_COLOR, 0.8), 1.5, true)
