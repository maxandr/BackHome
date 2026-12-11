extends Node3D
## Neon arena: a small neon ring auto-fires at flying neon enemies.
## Move: WASD / arrows / gamepad. Drop the outermost gear layer: Q / gamepad LB. Dash forward: Shift / gamepad RB. Restart after game over: R, Enter, Space, click or gamepad A / Start.
## Bindings are Input Map actions in project.godot (ADR 0002); their names are in InputActions.

const BG_COLOR := Color(0.015, 0.01, 0.035)
const GRID_COLOR := Color(0.45, 0.25, 1.0)
const GRID_STEP := 48.0
const GRID_SCROLL_SPEED := 12.0

const PARTICLE_STREAK_TIME := 0.03   # A particle glows as a streak of its last this many seconds of flight...
const PARTICLE_STREAK_MIN := 1.0     # ...but at least its size times this long.
const RING_SEGMENTS := 48
const CAMERA_ZOOM := 0.5             # The arena's base view: zoomed out to see more around the ship.

# --- Neon glow of each element (NeonLine.Style presets: brightness, core px, reach px, optional fade) ---
# Everything in the arena is only light on the glow layer; the player and enemies keep their presets in their scripts.
const GRID_GLOW := {"brightness": 0.08, "core": 0.8, "reach": 12.0}
const PARTICLE_GLOW := {"brightness": 4.0, "core": 1.0, "reach": 18.0}   # Times the particle's remaining life.
const RING_GLOW := {"brightness": 3.0, "core": 2.0, "reach": 40.0}       # Times the ring's remaining life.

const MUZZLE_BURST_COUNT := 2
const MUZZLE_BURST_SPEED := 90.0
const MUZZLE_BURST_SIZE := 1.5
const TARGET_SCREEN_INSET := 12.0

const HIT_SCORE := 10
const KILL_SCORE := 100

const SHAKE_PLAYER_HIT := 14.0
const SHAKE_GAME_OVER := 20.0
const SHAKE_KILL := 8.0
const SHAKE_DASH := 3.0
const DASH_CAMERA_KICK := 650.0      # Screen px/s the view is jolted backward against the dash.
const DASH_ZOOM_PUNCH := 0.15        # The view pulls out by this share of its zoom and eases back.

const DASH_BURST_OFFSET := 14.0      # Px behind the ship's center, at the tail.
const DASH_EXHAUST_COUNT := 22       # Exhaust thrown backward in a cone...
const DASH_EXHAUST_SPEED := 520.0
const DASH_EXHAUST_SIZE := 2.5
const DASH_EXHAUST_SPREAD := 0.45    # ...of +-this many rad around the tail direction.
const DASH_FLASH_COUNT := 8          # White-hot sparks all around the tail.
const DASH_FLASH_SPEED := 260.0
const DASH_FLASH_SIZE := 1.8
const DASH_RING_RADIUS := 70.0       # Shock ring left at the start of the dash.
const DASH_RING_LIFE := 0.3
const DASH_TRAIL_LIFE := 0.5         # s each point of the dash trail glows before it is gone.
const DASH_TRAIL_MIN_STRENGTH := 0.1 # The trail stops growing once the dash fades below this share of its peak.
const DASH_TRAIL_FADE := 0.35        # Share of the trail's glow that depends on the dash strength (brighter at the start).
const DASH_TRAIL_GLOW := {"brightness": 3.0, "core": 2.5, "reach": 30.0}   # Times the point's remaining life.
const DASH_GHOST_INTERVAL := 0.03    # s between afterimages of the ship while the dash is strong.
const DASH_GHOST_LIFE := 0.25
const DASH_GHOST_BRIGHTNESS := 0.7   # Times the ghost's remaining life and the dash strength it was left at.
const DASH_GHOST_SPARK_SPEED := 300.0   # Each afterimage sheds one spark backward.
const DASH_GHOST_SPARK_SIZE := 1.5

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

const START_GEAR := 1                # GearLayer.PRESETS the player starts with, innermost first (1 = wings only).
const DROP_LIFE := 0.6               # A dropped layer drifts away from the ship and fades over this time.
const DROP_DRIFT := 40.0              # Px it has drifted at the end of its life (hull parts backward, drones outward).
const DROP_BURST_PER_TIP := 3
const DROP_BURST_SPEED := 200.0
const DROP_BURST_SIZE := 2.0
const MOOD_FEAR_TIME := 1.2
const MOOD_JOY_TIME := 0.6
const MOOD_ANGER_TIME := 0.8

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
const CUBE_SPAWN_AFTER := 0.0     # Cubes join the darts after this many seconds (0: from the start)...
const CUBE_SPAWN_CHANCE := 0.3    # ...and make up this share of the spawns.


class DroppedLayer:
	var layer: GearLayer
	var pose: ShipPose   ## The ship's pose when the layer came off; the layer drifts outward from it.
	var life: float


## The glowing line a dash leaves behind: points dropped at the ship's tail, each fading on its own.
class DashTrail:
	var points := PackedVector2Array()
	var ages := PackedFloat32Array()
	var strengths := PackedFloat32Array()   ## The dash strength when each point was dropped.
	var growing := true   ## Still gets new points while the dash lasts.


## A fading afterimage of the ship left along a dash.
class DashGhost:
	var pose: ShipPose
	var layers: Array[GearLayer]
	var strength: float   ## The dash strength it was left at.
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


var _world_glow: WorldGlow   ## The arena's light as one mesh over the ground, rebuilt each frame.
var _camera: FollowCamera
var _grid_glow := GlowStyles.style("arena_grid", GRID_GLOW)
var _particle_glow := GlowStyles.style("arena_particle", PARTICLE_GLOW)
var _ring_glow := GlowStyles.style("arena_explosion_ring", RING_GLOW)
var _trail_glow := GlowStyles.style("arena_dash_trail", DASH_TRAIL_GLOW)
var _score_label: Label
var _center_label: Label

var _enemies: Array[Enemy] = []
var _projectiles: Array[Projectile] = []
var _particles: Array[Particle] = []
var _rings: Array[Ring] = []
var _dropped: Array[DroppedLayer] = []
var _trails: Array[DashTrail] = []
var _ghosts: Array[DashGhost] = []
var _ghost_timer := 0.0
var _dash_snapped := true   ## False from a dash press until its wind-up ends.
var _rammed: Array[Enemy] = []   ## Enemies already hit by the current dash (a dash rams each enemy once).
var _ram_from := Vector2.ZERO   ## Player position at the start of the frame: the ram test sweeps from here.

var _player: Player
var _walls: ArenaWalls
var _score := 0
var _time := 0.0
var _spawn_timer := SPAWN_FIRST_DELAY


func _ready() -> void:
	_build_world()

	_build_hud()
	# Follows the player through an endless field (no outer border, only scattered walls); it also carries the screen shake.
	_camera = FollowCamera.new(_view_rect().get_center(), CAMERA_ZOOM)
	add_child(_camera)
	_reset()


## The rendering infrastructure (ADR 0009): an HDR viewport, a linear environment, the camera that follows the 2D view,
## the glow mesh and the tone mapping pass. The whole arena is neon light on that mesh.
func _build_world() -> void:
	get_viewport().use_hdr_2d = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BG_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var view_camera := ViewCamera3D.new()
	add_child(view_camera)
	view_camera.make_current()
	_world_glow = WorldGlow.new(self)
	NeonLine.add_tonemap(self, GlowStyles.tonemap_material())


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
	_enemies.clear()
	_projectiles.clear()
	_particles.clear()
	_rings.clear()
	_dropped.clear()
	_trails.clear()
	_ghosts.clear()
	_dash_snapped = true
	_rammed.clear()
	_player = Player.new(_view_rect().get_center(), GearLayer.PRESETS.slice(0, START_GEAR))
	_walls = ArenaWalls.new(_player.pos, randi())   # A new layout every run.
	_walls.update(_view_rect())
	_score = 0
	_time = 0.0
	_spawn_timer = SPAWN_FIRST_DELAY
	_center_label.text = ""
	_camera.snap_to(_player.pos)


func _unhandled_input(event: InputEvent) -> void:
	if not _player.is_alive() and event.is_action_pressed(InputActions.RESTART):
		get_viewport().set_input_as_handled()
		_reset()
	elif _player.is_alive() and event.is_action_pressed(InputActions.SHED_LAYER):
		get_viewport().set_input_as_handled()
		var layer := _player.shed()
		if layer != null:
			_on_layer_dropped(layer, false)
	elif event.is_action_pressed(InputActions.DASH):
		get_viewport().set_input_as_handled()
		if _player.dash():
			_on_dash()


func _process(delta: float) -> void:
	_time += delta
	_walls.update(_view_rect())

	_update_player(delta)
	if _player.is_alive():
		_update_spawning(delta)
	for d in _enemies:
		d.update(delta, _player.pos)
	_bounce_enemies_off_walls()
	_update_projectiles(delta)
	_remove_spent_projectiles()
	_check_dash_rams()
	_check_player_hits()
	_update_effects(delta)
	_remove_dead_enemies()

	_score_label.text = "SCORE  %d      LIVES  %d      GEAR  %d" % [_score, _player.lives, _player.layers.size()]
	_world_glow.begin()
	_world_glow.view_origin = ViewCamera3D.eye_for(_view_rect())
	_draw_glow(_world_glow)
	_world_glow.commit()


# --- Player ---------------------------------------------------------------

func _update_player(delta: float) -> void:
	_ram_from = _player.pos
	_player.update(delta, InputActions.move_vector(), Rect2(), _walls)
	if not _player.is_alive():
		return
	_camera.follow(_player.pos)
	_check_dash_snap()
	_extend_trail()
	_drop_ghosts(delta)
	if Cheats.is_on(InputActions.CHEAT_NO_FIRE):
		return
	var target := _find_target()
	var aim_dir := Vector2.ZERO
	if target != null:
		aim_dir = (_predict_position(target) - _player.pos).normalized()
	for p in _player.fire(delta, aim_dir, target != null, _enemies):
		_launch(p)


## A dash was pressed: a new trail starts with the wind-up; the bang waits for the snap (`_check_dash_snap`).
func _on_dash() -> void:
	for t in _trails:
		t.growing = false
	_trails.append(DashTrail.new())
	_ghost_timer = 0.0
	_dash_snapped = false
	_rammed.clear()
	_extend_trail()


## While the dash rams, every enemy touched by the ship's path this frame takes the ram damage, once per dash.
## The path is swept, so a fast dash cannot skip an enemy between two frames.
func _check_dash_rams() -> void:
	if not _player.is_ramming():
		return
	for d in _enemies:
		if d.dead or _rammed.has(d) or not d.hits_segment(_ram_from, _player.pos, _player.ram_radius()):
			continue
		_rammed.append(d)
		_damage_enemy(d, d.pos, Player.COLOR, Player.DASH_RAM_DAMAGE)


## Fires the dash's bang once, on the frame its wind-up ends and the ship snaps to full speed.
func _check_dash_snap() -> void:
	if _dash_snapped or not _player.dash_fading():
		return
	_dash_snapped = true
	_on_dash_snap()


## Exhaust thrown back from the tail, a shock ring, and the camera shaken, jolted backward and pulled out.
func _on_dash_snap() -> void:
	var tail := _dash_tail()
	var back := -_player.forward()
	_burst(tail, Player.COLOR, DASH_EXHAUST_COUNT, DASH_EXHAUST_SPEED, DASH_EXHAUST_SIZE, back, DASH_EXHAUST_SPREAD)
	_burst(tail, Color.WHITE, DASH_FLASH_COUNT, DASH_FLASH_SPEED, DASH_FLASH_SIZE)
	_add_ring(tail, Player.COLOR, DASH_RING_RADIUS, DASH_RING_LIFE)
	_camera.shake(SHAKE_DASH)
	_camera.kick(back * DASH_CAMERA_KICK)
	_camera.zoom_punch(DASH_ZOOM_PUNCH)


func _dash_tail() -> Vector2:
	return _player.pos - _player.forward() * DASH_BURST_OFFSET


## Adds the ship's tail to the newest trail from the dash's run-up until it has faded.
func _extend_trail() -> void:
	if _trails.is_empty() or not _trails.back().growing:
		return
	var t: DashTrail = _trails.back()
	if not _player.is_alive() or (_player.dash_fading() and _player.dash_strength() < DASH_TRAIL_MIN_STRENGTH):
		t.growing = false
		return
	t.points.append(_dash_tail())
	t.ages.append(0.0)
	t.strengths.append(_player.dash_strength())


## Ages the trail points and drops the faded ones from the old end.
func _update_trails(delta: float) -> void:
	for i in range(_trails.size() - 1, -1, -1):
		var t := _trails[i]
		for j in t.ages.size():
			t.ages[j] += delta
		while not t.ages.is_empty() and t.ages[0] >= DASH_TRAIL_LIFE:
			t.ages.remove_at(0)
			t.points.remove_at(0)
			t.strengths.remove_at(0)
		if t.points.is_empty() and not t.growing:
			_trails.remove_at(i)


## Each segment glows by the remaining life of its newer end, so the trail fades from the far end, and by the dash
## strength it was dropped at, so it is brightest where the dash began.
func _draw_trails(g: GlowCanvas) -> void:
	for t in _trails:
		for j in range(1, t.points.size()):
			var k := (1.0 - t.ages[j] / DASH_TRAIL_LIFE) * (1.0 - DASH_TRAIL_FADE * (1.0 - t.strengths[j]))
			NeonLine.halo(g, PackedVector2Array([t.points[j - 1], t.points[j]]), Player.COLOR, _trail_glow, k)


## Leaves an afterimage of the ship every DASH_GHOST_INTERVAL while the dash is strong (not yet during the first
## frames of the run-up); each sheds a spark backward.
func _drop_ghosts(delta: float) -> void:
	var strength := _player.dash_strength()
	if strength < DASH_TRAIL_MIN_STRENGTH:
		return
	_ghost_timer -= delta
	if _ghost_timer > 0.0:
		return
	_ghost_timer += DASH_GHOST_INTERVAL
	var g := DashGhost.new()
	g.pose = _player.pose()
	g.layers = _player.layers.duplicate()
	g.strength = strength
	g.life = DASH_GHOST_LIFE
	_ghosts.append(g)
	_burst(_dash_tail(), Player.COLOR, 1, DASH_GHOST_SPARK_SPEED, DASH_GHOST_SPARK_SIZE,
		-_player.forward(), DASH_EXHAUST_SPREAD)


func _update_ghosts(delta: float) -> void:
	for i in range(_ghosts.size() - 1, -1, -1):
		_ghosts[i].life -= delta
		if _ghosts[i].life <= 0.0:
			_ghosts.remove_at(i)


func _draw_ghosts(canvas: GlowCanvas) -> void:
	for ghost in _ghosts:
		var k := ghost.life / DASH_GHOST_LIFE * ghost.strength * DASH_GHOST_BRIGHTNESS
		_player.hull.draw_glow(canvas, ghost.pose, k)
		for layer in ghost.layers:
			layer.draw_glow(canvas, ghost.pose, k)


## Adds a fresh projectile; the first one of a volley makes the muzzle burst.
func _launch(p: Projectile) -> void:
	_projectiles.append(p)
	if p.leader:
		_burst(p.muzzle_pos(), p.color, MUZZLE_BURST_COUNT, MUZZLE_BURST_SPEED, MUZZLE_BURST_SIZE)


func _find_target() -> Enemy:
	var screen := _view_rect().grow(-TARGET_SCREEN_INSET)
	var best: Enemy = null
	var best_dist := INF
	for d in _enemies:
		if not screen.has_point(d.pos):
			continue
		var dist := d.pos.distance_squared_to(_player.pos)
		if dist < best_dist:
			best_dist = dist
			best = d
	return best


func _predict_position(d: Enemy) -> Vector2:
	var t := d.pos.distance_to(_player.pos) / BulletWeapon.SPEED
	return d.pos + d.velocity() * t


func _check_player_hits() -> void:
	if not _player.can_be_hit():
		return
	for d in _enemies:
		if d.dead:
			continue
		if d.overlaps_circle(_player.pos, _player.hit_radius()):
			d.kill()
			_on_enemy_killed(d, false)
			_on_player_hit()
			return


func _on_player_hit() -> void:
	_camera.shake(SHAKE_PLAYER_HIT)
	_burst(_player.pos, Player.COLOR, PLAYER_HIT_BURST_COUNT, PLAYER_HIT_BURST_SPEED, PLAYER_HIT_BURST_SIZE)
	var broken := _player.take_hit()
	_player.flash_mood(_player.mood_fear, MOOD_FEAR_TIME)
	if broken != null:
		_on_layer_dropped(broken, true)
	elif not _player.is_alive():
		_game_over()


## A layer left the player (broken by a hit or shed on purpose): it flies apart as an effect.
func _on_layer_dropped(layer: GearLayer, broken: bool) -> void:
	var d := DroppedLayer.new()
	d.layer = layer
	d.pose = _player.pose()
	d.life = DROP_LIFE
	_dropped.append(d)
	for p in layer.tips(d.pose):
		_burst(p, layer.color, DROP_BURST_PER_TIP, DROP_BURST_SPEED, DROP_BURST_SIZE)
	if broken:
		_camera.shake(SHAKE_PLAYER_HIT)
	else:
		_player.flash_mood(_player.mood_anger, MOOD_ANGER_TIME)


func _game_over() -> void:
	_camera.shake(SHAKE_GAME_OVER)
	_burst(_player.pos, Player.COLOR, 60, 520.0, 3.5)
	_burst(_player.pos, Color.WHITE, 20, 300.0, 2.5)
	_add_ring(_player.pos, Player.COLOR, 160.0, 0.8)
	_center_label.text = "GAME OVER\nSCORE  %d\n\n[R] / click — restart" % _score


# --- Enemies --------------------------------------------------------------

func _update_spawning(delta: float) -> void:
	_spawn_timer -= delta
	var max_enemies := mini(SPAWN_BASE_CAP + int(_time / SPAWN_CAP_STEP_TIME), SPAWN_MAX_CAP)
	if _spawn_timer <= 0.0 and _enemies.size() < max_enemies:
		_spawn_enemy()
		_spawn_timer = maxf(SPAWN_INTERVAL_MIN, SPAWN_INTERVAL_START - _time * SPAWN_INTERVAL_DECAY)


## Spawns a dart (or, with CUBE_SPAWN_CHANCE once CUBE_SPAWN_AFTER has passed, a cube) just outside the visible area, whatever the zoom,
## heading for its center.
func _spawn_enemy() -> void:
	var view := _view_rect().grow(SPAWN_MARGIN)
	var start: Vector2
	match randi() % 4:
		0: start = Vector2(randf_range(view.position.x, view.end.x), view.position.y)
		1: start = Vector2(randf_range(view.position.x, view.end.x), view.end.y)
		2: start = Vector2(view.position.x, randf_range(view.position.y, view.end.y))
		_: start = Vector2(view.end.x, randf_range(view.position.y, view.end.y))
	var heading := (view.get_center() - start).angle()
	var speed_bonus := minf(_time * SPAWN_SPEED_BONUS_RATE, SPAWN_SPEED_BONUS_MAX)
	if _time >= CUBE_SPAWN_AFTER and randf() < CUBE_SPAWN_CHANCE:
		_enemies.append(Cube.new(start, heading, speed_bonus))
	else:
		_enemies.append(Dart.new(start, heading, speed_bonus))


func _on_enemy_hit(d: Enemy, hit_pos: Vector2, hit_color: Color) -> void:
	_score += HIT_SCORE
	_burst(hit_pos, d.color(), HIT_BURST_COUNT, HIT_BURST_SPEED, HIT_BURST_SIZE)
	_burst(hit_pos, hit_color, HIT_SPARK_COUNT, HIT_SPARK_SPEED, HIT_SPARK_SIZE)


func _on_enemy_killed(d: Enemy, by_player: bool) -> void:
	if by_player:
		_score += KILL_SCORE
		_player.flash_mood(_player.mood_joy, MOOD_JOY_TIME)
	_camera.shake(SHAKE_KILL)
	for p in d.outline_points():
		_burst(p, d.color(), KILL_BURST_COUNT, KILL_BURST_SPEED, KILL_BURST_SIZE)
	_burst(d.pos, Color.WHITE, KILL_FLASH_COUNT, KILL_FLASH_SPEED, KILL_FLASH_SIZE)
	_add_ring(d.pos, d.color(), KILL_RING_RADIUS, KILL_RING_LIFE)


## Enemies cannot fly through walls: an enemy pushed out of a wall turns away from it.
func _bounce_enemies_off_walls() -> void:
	for d in _enemies:
		if d.dead:
			continue
		var fixed := _walls.resolve_circle(d.pos, d.hit_radius())
		if fixed != d.pos:
			d.bounce(fixed, (fixed - d.pos).normalized())


func _remove_dead_enemies() -> void:
	for i in range(_enemies.size() - 1, -1, -1):
		if _enemies[i].dead:
			_enemies.remove_at(i)


# --- Projectiles & effects ------------------------------------------------

## Every projectile follows the player, moves and reports its hits; the root applies the damage.
func _update_projectiles(delta: float) -> void:
	for p in _projectiles:
		p.set_anchor(_player.pos)
		for hit in p.update(delta, _enemies, _walls):
			_apply_hit(hit)


func _apply_hit(hit: Projectile.Hit) -> void:
	if hit.enemy.dead:
		return
	_damage_enemy(hit.enemy, hit.pos, hit.color, 1)


## The player's damage to an enemy (a projectile or a dash ram): hit effects and score, and the kill if it was the last hp.
func _damage_enemy(d: Enemy, hit_pos: Vector2, hit_color: Color, damage: int) -> void:
	var killed := d.take_hit(damage)
	_on_enemy_hit(d, hit_pos, hit_color)
	if killed:
		_on_enemy_killed(d, true)


# Runs after the update, so a projectile that hit an enemy on its last frame still counted.
func _remove_spent_projectiles() -> void:
	var bounds := _view_rect()
	for i in range(_projectiles.size() - 1, -1, -1):
		if _projectiles[i].is_spent(bounds):
			_projectiles.remove_at(i)


## Throws `count` particles from `pos`: all around, or with a `dir` within +-`spread` rad of it.
func _burst(pos: Vector2, color: Color, count: int, speed: float, size: float,
		dir := Vector2.ZERO, spread := PI) -> void:
	for i in count:
		var p := Particle.new()
		p.pos = pos
		var angle := dir.angle() + randf_range(-spread, spread) if dir != Vector2.ZERO else randf() * TAU
		p.vel = Vector2.from_angle(angle) * randf_range(0.2, 1.0) * speed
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
	for i in range(_dropped.size() - 1, -1, -1):
		_dropped[i].layer.update(delta)
		_dropped[i].life -= delta
		if _dropped[i].life <= 0.0:
			_dropped.remove_at(i)
	_update_trails(delta)
	_update_ghosts(delta)


# --- Drawing --------------------------------------------------------------

## The whole arena is neon light on the glow layer: grid, walls, enemies, projectiles, particles, rings and the player.
func _draw_glow(g: GlowCanvas) -> void:
	_draw_grid(g)
	_walls.draw_glow(g, _view_rect())
	for d in _enemies:
		d.draw_glow(g)

	for p in _projectiles:
		p.draw_glow(g)

	for p in _particles:
		var k := p.life / p.max_life
		var dir := p.vel.normalized() if p.vel.length_squared() > 0.0 else Vector2.RIGHT
		var length := maxf(p.vel.length() * PARTICLE_STREAK_TIME, p.size * PARTICLE_STREAK_MIN)
		NeonLine.halo(g, PackedVector2Array([p.pos - dir * length, p.pos]), p.color, _particle_glow, k)

	for r in _rings:
		var k := r.life / r.max_life
		var radius := r.max_radius * (1.0 - k * k)
		NeonLine.halo(g, NeonLine.circle_points(r.pos, radius, RING_SEGMENTS), r.color, _ring_glow, k)

	for d in _dropped:
		var k := d.life / DROP_LIFE
		d.layer.draw_glow(g, d.pose, k, (1.0 - k) * DROP_DRIFT)

	_draw_trails(g)
	_draw_ghosts(g)
	_player.draw_glow(g)


## A dim scrolling neon grid behind everything, endless: it fills whatever part of the world is visible.
func _draw_grid(g: GlowCanvas) -> void:
	var view := _view_rect().grow(GRID_STEP)
	var shift := fmod(_time * GRID_SCROLL_SPEED, GRID_STEP)
	var x := floorf((view.position.x - shift) / GRID_STEP) * GRID_STEP + shift
	while x < view.end.x:
		NeonLine.halo(g, PackedVector2Array([Vector2(x, view.position.y), Vector2(x, view.end.y)]),
			GRID_COLOR, _grid_glow)
		x += GRID_STEP
	var y := floorf((view.position.y - shift) / GRID_STEP) * GRID_STEP + shift
	while y < view.end.y:
		NeonLine.halo(g, PackedVector2Array([Vector2(view.position.x, y), Vector2(view.end.x, y)]),
			GRID_COLOR, _grid_glow)
		y += GRID_STEP


## The part of the world on screen: the viewport rect seen through the canvas transform (camera, debug zoom).
## The arena has no fixed size; the player, spawning, targeting, projectiles, the walls and the grid all use this.
func _view_rect() -> Rect2:
	var viewport := get_viewport()
	return viewport.canvas_transform.affine_inverse() * viewport.get_visible_rect()
