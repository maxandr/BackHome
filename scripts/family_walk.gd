extends Node2D
## Family walk: a wordless neon cartoon map. A pink triangle mother and a violet rectangle father walk through a
## night forest with their child, a small cyan circle. No faces and no text: the figures act with
## their whole body. The child sees other children playing ball, begs its mother with eager hops, the parents
## agree with a nod, and the happy child runs off to play.
## No player control: the story is a timeline of cues (`_build_cues`). It replays on its own;
## the `restart` action replays it at once (ADR 0002).

const BG_COLOR := Color(0.012, 0.008, 0.03)
const GROUND_FILL := Color(0.02, 0.025, 0.05)
const GROUND_COLOR := Color(0.15, 0.9, 0.65)
const GRASS_COLOR := Color(0.15, 0.75, 0.45, 0.45)
# The forest is scenery: dim and deep, so only the characters burn bright.
const MID_TREE_COLOR := Color(0.05, 0.7, 0.55, 0.4)
const BACK_TREE_COLOR := Color(0.3, 0.1, 0.9, 0.22)
const STAR_COLOR := Color(0.8, 0.85, 1.0)
const MOON_COLOR := Color(0.85, 0.9, 1.0)
const FIREFLY_COLOR := Color(0.85, 1.0, 0.35)
const BALL_COLOR := Color(1.0, 0.95, 0.55)

const MOTHER_COLOR := Color(1.0, 0.35, 0.75)
const FATHER_COLOR := Color(0.6, 0.4, 1.0)
const FRIEND_COLORS: Array[Color] = [Color(0.55, 1.0, 0.3), Color(1.0, 0.55, 0.15), Color(1.0, 0.3, 0.35)]

# --- Story layout (world units; the ground is y = 0) ---
const FATHER_START := 240.0
const KID_START := 340.0
const MOTHER_START := 440.0
const FRIEND_XS: Array[float] = [1150.0, 1240.0, 1330.0]
const KID_ASK_GAP := 55.0           # How close the child comes to its mother to ask.
const KID_JOIN_X := 1070.0
const FATHER_WATCH_X := 870.0
const MOTHER_WATCH_X := 975.0
const WALK_SPEED := 65.0
const EAGER_SPEED := 90.0
const RUN_SPEED := 150.0
const STROLL_SPEED := 40.0
const FAR_AWAY := 5000.0            # Walk target while the family strolls until a cue stops them.

# --- Timeline (seconds) ---
const FADE_IN := 1.5
const FADE_OUT := 2.5
const END_TIME := 28.0

# --- Camera ---
const CAMERA_Y := -140.0
const CAMERA_EASE := 1.8
const WALK_LEAD := 140.0            # While the family walks the camera looks this far ahead: they walk in the left third.
const ZOOM_WALK := 1.5
const ZOOM_REVEAL := 1.25
const ZOOM_ASK := 1.6
const ZOOM_PLAY := 1.4

# --- Forest ---
const FOREST_SEED := 7
const MID_TREES_RANGE := Vector2(-300.0, 1900.0)
const CLEARING := Vector2(1030.0, 1450.0)
const MID_TREE_GAP := Vector2(70.0, 140.0)
const MID_TREE_HEIGHT := Vector2(150.0, 270.0)
const BACK_TREES_RANGE := Vector2(-700.0, 1500.0)
const BACK_TREE_GAP := Vector2(60.0, 120.0)
const BACK_TREE_HEIGHT := Vector2(200.0, 340.0)
const BACK_PARALLAX := 0.5
const SKY_PARALLAX := 0.95
const TREE_TIERS := 3
const MOON_POINTS := 64

# --- Neon glow of each element (NeonLine.Style presets: brightness, core px, reach px, optional fade) ---
const TREE_GLOW := {"brightness": 1.4, "core": 1.1, "reach": 45.0}      # Times the tree color's alpha.
const GROUND_GLOW := {"brightness": 4.0, "core": 1.5, "reach": 60.0}
const MOON_GLOW := {"brightness": 4.0, "core": 1.5, "reach": 60.0}
const CRESCENT_STRENGTH := 0.5                                           # The crescent glows with the moon, dimmer.
const GROUND_RANGE := Vector2(-800.0, 2400.0)
const GRASS_STEP := Vector2(6.0, 14.0)
const GRASS_HEIGHT := Vector2(4.0, 10.0)
const STAR_COUNT := 90
const STAR_AREA := Rect2(-800.0, -520.0, 2000.0, 360.0)
const MOON_POS := Vector2(250.0, -330.0)
const MOON_RADIUS := 34.0
const FIREFLY_COUNT := 45
const FIREFLY_AREA := Rect2(-200.0, -220.0, 2100.0, 200.0)
const FIREFLY_DRIFT := Vector2(18.0, 10.0)

# --- Ball game ---
const BALL_RADIUS := 5.0
const PASS_TIME := 0.85
const PASS_ARC := 55.0
const HOLD_TIME := 0.3
const THROW_JUMP := 160.0
const CATCH_JUMP := 120.0
const ASK_JUMP := 140.0            # The child's pleading hops at its mother.

# --- Effects ---
const SPARK_TIME := 0.7
const SPARK_LINES := 5
const SPARK_LENGTH := 12.0
const CONFETTI_GRAVITY := 380.0
const CONFETTI_SPEED := Vector2(110.0, 250.0)

# Moods as data (RingMood presets, see ring_mood.gd).
const EAGER := {"color": Player.COLOR, "bounce": 2.0, "bounce_rate": 3.0, "squash": 0.8}
const JOY_RUN := {"bounce": 6.0, "bounce_rate": 2.6, "squash": 1.5}
const PLAYFUL := {"bounce": 1.2, "bounce_rate": 1.3, "squash": 0.6}
const GLAD := {"bounce": 1.0, "bounce_rate": 1.1, "squash": 0.4}   # Parents at the end: a gentle bounce.


class Particle:
	var pos: Vector2
	var vel: Vector2
	var life: float
	var max_life: float
	var color: Color
	var size: float


class Spark:
	var actor: ToonActor
	var age := 0.0


class TreeLayer:
	var parallax: float
	var lines: Array[PackedVector2Array] = []
	var colors := PackedColorArray()
	var halos: Array[NeonLine.HaloShape] = []    ## NeonLine.halo_shape of each line, built once: the lines never change.


var _time := 0.0
var _cues: Array[Array] = []        # [time: float, action: Callable], sorted by time.
var _next_cue := 0

var _camera: Camera2D
var _cam_focus: Callable            # Returns the x the camera eases toward.
var _cam_zoom := ZOOM_WALK
var _glow: Node2D   ## The glow layer: redraw it each frame, and draw its plain (non-neon) lights on it.
var _glow_canvas: CanvasGlow
var _tree_glow := GlowStyles.style("walk_tree", TREE_GLOW)
var _ground_glow := GlowStyles.style("walk_ground", GROUND_GLOW)
var _moon_glow := GlowStyles.style("walk_moon", MOON_GLOW)

var _father: ToonActor
var _mother: ToonActor
var _kid: ToonActor
var _friends: Array[ToonActor] = []
var _actors: Array[ToonActor] = []

var _players: Array[ToonActor] = []
var _holder: ToonActor
var _catcher: ToonActor
var _next_catcher: ToonActor
var _ball_paused := false
var _hold := HOLD_TIME
var _pass_t := 0.0
var _throw_from := Vector2.ZERO
var _ball_pos := Vector2.ZERO
var _ball_spin := 0.0

var _particles: Array[Particle] = []
var _sparks: Array[Spark] = []

var _layers: Array[TreeLayer] = []
var _grass := PackedVector2Array()
var _stars := PackedVector2Array()
var _fireflies := PackedVector2Array()
var _firefly_phase := PackedFloat32Array()


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)
	_build_forest()
	_build_actors()
	_build_cues()
	_build_glow_layer()
	_build_camera()


# --- Setup ---

func _build_actors() -> void:
	_father = ToonActor.new(ToonActor.rect(48.0, 108.0), RingMood.new({"color": FATHER_COLOR}),
		Vector2(FATHER_START, 0.0),
		{"mood_scale": 4.0})
	_mother = ToonActor.new(ToonActor.triangle(78.0, 92.0), RingMood.new({"color": MOTHER_COLOR}),
		Vector2(MOTHER_START, 0.0),
		{"mood_scale": 3.5})
	_kid = ToonActor.new(ToonActor.circle(14.0), RingMood.new(RingMood.NEUTRAL), Vector2(KID_START, 0.0),
		{"mood_scale": 1.5})

	var shapes: Array[PackedVector2Array] = [
		ToonActor.rect(22.0, 22.0), ToonActor.triangle(28.0, 28.0), ToonActor.circle(12.0)]
	for i in FRIEND_XS.size():
		var friend := ToonActor.new(shapes[i], _tinted(PLAYFUL, FRIEND_COLORS[i]), Vector2(FRIEND_XS[i], 0.0),
			{"mood_scale": 1.3})
		friend.look_at(_ball_position)
		_friends.append(friend)

	_actors = [_father, _mother, _kid]
	_actors.append_array(_friends)
	_players = _friends.duplicate()
	_holder = _friends[0]


func _tinted(preset: Dictionary, color: Color) -> RingMood:
	return RingMood.new(preset.merged({"color": color}, true))


func _build_glow_layer() -> void:
	# Additive HDR layer for the halos, drawn behind the solid lines (as in the arena).
	_glow = NeonLine.add_glow(self, _draw_glow, GlowStyles.tonemap_material())
	_glow_canvas = CanvasGlow.new(_glow)


func _build_camera() -> void:
	_cam_focus = _walk_x
	_camera = Camera2D.new()
	_camera.position = Vector2(_walk_x(), CAMERA_Y)
	_camera.zoom = Vector2(_cam_zoom, _cam_zoom)
	add_child(_camera)
	_camera.make_current()


func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = FOREST_SEED
	_layers.append(_tree_layer(rng, BACK_PARALLAX, BACK_TREES_RANGE, BACK_TREE_GAP, BACK_TREE_HEIGHT,
		BACK_TREE_COLOR, Vector2.ZERO))
	_layers.append(_tree_layer(rng, 1.0, MID_TREES_RANGE, MID_TREE_GAP, MID_TREE_HEIGHT, MID_TREE_COLOR, CLEARING))

	var x := GROUND_RANGE.x
	while x < GROUND_RANGE.y:
		var h := rng.randf_range(GRASS_HEIGHT.x, GRASS_HEIGHT.y)
		var lean := rng.randf_range(-3.0, 3.0)
		_grass.append_array([Vector2(x, 0.0), Vector2(x + lean - 2.0, -h),
			Vector2(x, 0.0), Vector2(x + lean + 2.0, -h * 0.8)])
		x += rng.randf_range(GRASS_STEP.x, GRASS_STEP.y)

	for i in STAR_COUNT:
		_stars.append(STAR_AREA.position + Vector2(rng.randf(), rng.randf()) * STAR_AREA.size)
	for i in FIREFLY_COUNT:
		_fireflies.append(FIREFLY_AREA.position + Vector2(rng.randf(), rng.randf()) * FIREFLY_AREA.size)
		_firefly_phase.append(rng.randf() * TAU)


## Neon pines from `range.x` to `range.y`, skipping the `skip` x range (empty when skip.x >= skip.y).
func _tree_layer(rng: RandomNumberGenerator, parallax: float, range_x: Vector2, gap: Vector2, height: Vector2,
		color: Color, skip: Vector2) -> TreeLayer:
	var layer := TreeLayer.new()
	layer.parallax = parallax
	var x := range_x.x
	while x < range_x.y:
		if not (x > skip.x and x < skip.y):
			var h := rng.randf_range(height.x, height.y)
			var col := Color.from_hsv(color.h + rng.randf_range(-0.04, 0.04), color.s, color.v, color.a)
			layer.lines.append(PackedVector2Array([Vector2(x, 0.0), Vector2(x, -h * 0.3)]))
			layer.colors.append(col)
			for tier in TREE_TIERS:
				var base := -h * (0.18 + 0.2 * tier)
				var half := h * (0.32 - 0.07 * tier)
				var apex := base - h * 0.42
				layer.lines.append(PackedVector2Array([Vector2(x - half, base), Vector2(x, apex),
					Vector2(x + half, base), Vector2(x - half, base)]))
				layer.colors.append(col)
		x += rng.randf_range(gap.x, gap.y)
	for line in layer.lines:
		layer.halos.append(NeonLine.halo_shape(line, _tree_glow))
	return layer


# --- Story ---

## The whole cartoon as data: each cue fires once when the clock passes its time.
func _build_cues() -> void:
	_cues = [
		[0.0, _start_walk],
		[2.4, func() -> void:
			_mother.look_at_actor(_father)
			_father.look_at_actor(_mother)],
		[3.0, func() -> void: _kid.look_at(func() -> Vector2: return _kid.center() + Vector2(50.0, -120.0))],
		[3.8, func() -> void:
			_mother.look_ahead()
			_father.look_ahead()],
		[4.8, func() -> void: _kid.look_ahead()],
		# The child hears the game, stops and sees the other children.
		[6.2, func() -> void: _kid.look_at(_ball_position)],
		[7.0, _kid_notices],
		[7.6, func() -> void:
			_father.stop()
			_father.look_at_actor(_kid)],
		[8.0, func() -> void:
			_mother.stop()
			_mother.look_at_actor(_kid)],
		# It runs up to its mother and asks with its whole body: hops at her, glances at the game, hops again.
		[9.2, func() -> void:
			_cam_focus = _family_x
			_cam_zoom = ZOOM_ASK
			_kid.set_mood(RingMood.new(EAGER))
			_kid.look_at_actor(_mother)
			_kid.walk_to(_mother.pos.x - KID_ASK_GAP, EAGER_SPEED)],
		[10.4, func() -> void: _kid.jump(ASK_JUMP)],
		[10.9, func() -> void: _kid.jump(ASK_JUMP)],
		[11.4, func() -> void: _kid.look_at(_ball_position)],
		[12.0, func() -> void:
			_kid.look_at_actor(_mother)
			_kid.jump(ASK_JUMP)],
		# The parents agree.
		[13.0, func() -> void:
			_mother.look_at_actor(_father)
			_father.look_at_actor(_mother)],
		[13.6, func() -> void: _father.nod()],
		[14.4, func() -> void:
			_mother.look_at_actor(_kid)
			_mother.nod()],
		[16.0, _kid_rejoices],
		[16.8, func() -> void:
			_kid.set_mood(RingMood.new(RingMood.JOY.merged(JOY_RUN, true)))
			_kid.look_at(_ball_position)
			_kid.walk_to(KID_JOIN_X, RUN_SPEED)
			_father.look_at_actor(_kid)
			_mother.look_at_actor(_kid)
			_cam_focus = _play_x
			_cam_zoom = ZOOM_PLAY],
		[17.2, func() -> void:
			_father.walk_to(FATHER_WATCH_X, STROLL_SPEED)
			_mother.walk_to(MOTHER_WATCH_X, STROLL_SPEED)],
		# The children welcome it and they all play; the parents are glad together.
		[18.0, _friends_welcome],
		[19.2, _start_play_together],
		[19.6, func() -> void:
			_father.look_at_actor(_mother)
			_mother.look_at_actor(_father)
			_father.set_mood(_tinted(GLAD, FATHER_COLOR))
			_mother.set_mood(_tinted(GLAD, MOTHER_COLOR))],
		[22.0, func() -> void:
			_father.look_at(_ball_position)
			_mother.look_at(_ball_position)],
	]
	_cues.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


func _start_walk() -> void:
	for a: ToonActor in [_father, _kid, _mother]:
		a.walk_to(FAR_AWAY, WALK_SPEED)


func _kid_notices() -> void:
	_kid.stop()
	_kid.jump(CATCH_JUMP)
	var spark := Spark.new()
	spark.actor = _kid
	_sparks.append(spark)
	_cam_focus = _reveal_x
	_cam_zoom = ZOOM_REVEAL


func _kid_rejoices() -> void:
	_kid.set_mood(RingMood.new(RingMood.JOY))
	_kid.jump(THROW_JUMP * 1.5)
	_burst(_kid.center(), [RingMood.JOY["color"], Player.COLOR, MOTHER_COLOR], 26)


func _friends_welcome() -> void:
	_ball_paused = true
	for i in _friends.size():
		var f := _friends[i]
		f.look_at_actor(_kid)
		f.set_mood(_tinted(RingMood.JOY, FRIEND_COLORS[i]))
		f.jump(THROW_JUMP)
		_burst(f.top(), [FRIEND_COLORS[i]], 10)
	_kid.look_at_actor(_friends[0])


func _start_play_together() -> void:
	for i in _friends.size():
		_friends[i].set_mood(_tinted(PLAYFUL, FRIEND_COLORS[i]))
		_friends[i].look_at(_ball_position)
	_kid.set_mood(_tinted(PLAYFUL, RingMood.JOY["color"]))
	_kid.look_at(_ball_position)
	_players.append(_kid)
	_next_catcher = _kid
	_ball_paused = false


# --- Camera targets ---

func _family_x() -> float:
	return (_father.pos.x + _kid.pos.x + _mother.pos.x) / 3.0


## Ahead of the walking family, leaving room in the direction they walk.
func _walk_x() -> float:
	return _family_x() + WALK_LEAD


func _reveal_x() -> float:
	return (_kid.pos.x + FRIEND_XS[1]) * 0.5


func _play_x() -> float:
	return (_father.pos.x + FRIEND_XS[FRIEND_XS.size() - 1]) * 0.5


# --- Frame ---

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputActions.RESTART):
		get_viewport().set_input_as_handled()
		get_tree().reload_current_scene()


func _process(delta: float) -> void:
	_time += delta
	if _time >= END_TIME:
		get_tree().reload_current_scene()
		return
	while _next_cue < _cues.size() and _time >= (_cues[_next_cue][0] as float):
		(_cues[_next_cue][1] as Callable).call()
		_next_cue += 1

	for a in _actors:
		a.update(delta)
	_update_ball(delta)
	_update_effects(delta)
	_update_camera(delta)
	queue_redraw()
	_glow.queue_redraw()


func _update_camera(delta: float) -> void:
	var k := 1.0 - exp(-CAMERA_EASE * delta)
	_camera.position.x = lerpf(_camera.position.x, _cam_focus.call(), k)
	var z := lerpf(_camera.zoom.x, _cam_zoom, k)
	_camera.zoom = Vector2(z, z)


# --- Ball game ---

func _ball_position() -> Vector2:
	return _ball_pos


func _rest_on(actor: ToonActor) -> Vector2:
	return actor.top() + Vector2(0.0, -BALL_RADIUS - 1.0)


func _update_ball(delta: float) -> void:
	if _catcher == null:
		_ball_pos = _rest_on(_holder)
		if _ball_paused:
			return
		_hold -= delta
		if _hold <= 0.0:
			_throw()
		return
	_pass_t += delta / PASS_TIME
	_ball_spin += delta * TAU * 1.5
	if _pass_t >= 1.0:
		_holder = _catcher
		_catcher = null
		_hold = HOLD_TIME
		_holder.jump(CATCH_JUMP)
		_ball_pos = _rest_on(_holder)
		return
	var t := _pass_t
	_ball_pos = _throw_from.lerp(_rest_on(_catcher), t) + Vector2(0.0, -PASS_ARC * 4.0 * t * (1.0 - t))


func _throw() -> void:
	_holder.jump(THROW_JUMP)
	if _next_catcher != null:
		_catcher = _next_catcher
		_next_catcher = null
	else:
		var others := _players.filter(func(p: ToonActor) -> bool: return p != _holder)
		_catcher = others[randi() % others.size()]
	_throw_from = _ball_pos
	_pass_t = 0.0


# --- Effects ---

func _burst(at: Vector2, colors: Array, count: int) -> void:
	for i in count:
		var p := Particle.new()
		p.pos = at
		p.vel = Vector2.from_angle(randf_range(-PI * 0.95, -PI * 0.05)) \
			* randf_range(CONFETTI_SPEED.x, CONFETTI_SPEED.y)
		p.max_life = randf_range(0.8, 1.4)
		p.life = p.max_life
		p.color = colors[randi() % colors.size()]
		p.size = randf_range(1.5, 3.0)
		_particles.append(p)


func _update_effects(delta: float) -> void:
	for p in _particles:
		p.life -= delta
		p.vel.y += CONFETTI_GRAVITY * delta
		p.pos += p.vel * delta
		if p.pos.y > 0.0:   # Confetti settles on the ground instead of falling through it.
			p.pos.y = 0.0
			p.vel = Vector2.ZERO
	_particles = _particles.filter(func(p: Particle) -> bool: return p.life > 0.0)

	for s in _sparks:
		s.age += delta
	_sparks = _sparks.filter(func(s: Spark) -> bool: return s.age < SPARK_TIME)



# --- Drawing ---

func _draw() -> void:
	# Neon lines (trees, ground, moon, characters) are only their glow, drawn in _draw_glow.
	_draw_sky()
	draw_rect(Rect2(GROUND_RANGE.x, 0.0, GROUND_RANGE.y - GROUND_RANGE.x, 1000.0), GROUND_FILL)
	draw_multiline(_grass, GRASS_COLOR, 1.0, true)

	draw_circle(_ball_pos, BALL_RADIUS, BALL_COLOR, true, -1.0, true)
	draw_line(_ball_pos - Vector2.from_angle(_ball_spin) * BALL_RADIUS,
		_ball_pos + Vector2.from_angle(_ball_spin) * BALL_RADIUS, BG_COLOR, 1.2, true)

	for p in _particles:
		draw_circle(p.pos, p.size, Color(p.color.lightened(0.3), p.life / p.max_life), true, -1.0, true)
	for s in _sparks:
		_draw_spark(s)
	_draw_fade()


func _draw_glow() -> void:
	var g := _glow_canvas
	_draw_moon(g)
	for layer in _layers:
		_draw_tree_layer(g, layer)
	NeonLine.halo(g, _ground_line(), GROUND_COLOR, _ground_glow)
	for i in _fireflies.size():
		var p := _firefly_pos(i)
		var a := 0.5 + 0.5 * sin(_time * 2.3 + _firefly_phase[i] * 3.0)
		_glow.draw_circle(p, 6.0, Color(FIREFLY_COLOR, 0.18 * a))
		_glow.draw_circle(p, 1.6, Color(FIREFLY_COLOR, 0.9 * a))
	for a in _actors:
		a.draw_glow(g)
	_glow.draw_circle(_ball_pos, BALL_RADIUS * 2.5, Color(BALL_COLOR, 0.12))
	for p in _particles:
		_glow.draw_circle(p.pos, p.size * 3.0, Color(p.color, 0.25 * p.life / p.max_life))


func _ground_line() -> PackedVector2Array:
	return PackedVector2Array([Vector2(GROUND_RANGE.x, 0.0), Vector2(GROUND_RANGE.y, 0.0)])


## The moon's rim and, dimmer, a crescent arc offset inward.
func _draw_moon(g: GlowCanvas) -> void:
	var moon := _sky_offset() + MOON_POS
	NeonLine.halo(g, NeonLine.circle_points(moon, MOON_RADIUS, MOON_POINTS), MOON_COLOR, _moon_glow)
	var crescent := NeonLine.arc_points(moon + Vector2(10.0, -6.0), MOON_RADIUS * 0.85, PI * 0.55, PI * 1.45,
		MOON_POINTS / 2)
	NeonLine.halo(g, crescent, MOON_COLOR, _moon_glow, CRESCENT_STRENGTH)


## Sky drawn almost fixed to the camera: it moves at (1 - SKY_PARALLAX) of the camera speed.
func _sky_offset() -> Vector2:
	return Vector2(_camera.position.x * SKY_PARALLAX, 0.0) if _camera != null else Vector2.ZERO


func _draw_sky() -> void:
	var off := _sky_offset()
	for i in _stars.size():
		var tw := 0.45 + 0.35 * sin(_time * (1.0 + i % 5) + i)
		draw_circle(off + _stars[i], 0.9 + (i % 3) * 0.4, Color(STAR_COLOR, tw), true, -1.0, true)


## Draws a tree layer's dimmed NeonLine halos.
func _draw_tree_layer(g: GlowCanvas, layer: TreeLayer) -> void:
	var cam_x := _camera.position.x if _camera != null else 0.0
	g.set_transform(Transform2D(0.0, Vector2(cam_x * (1.0 - layer.parallax), 0.0)))
	for i in layer.halos.size():
		var col := layer.colors[i]
		NeonLine.draw_halo(g, layer.halos[i], col, _tree_glow, col.a)
	g.set_transform(Transform2D.IDENTITY)


func _firefly_pos(i: int) -> Vector2:
	var ph := _firefly_phase[i]
	return _fireflies[i] + Vector2(sin(_time * 0.7 + ph) * FIREFLY_DRIFT.x, cos(_time * 1.1 + ph * 2.0) * FIREFLY_DRIFT.y)


func _draw_spark(s: Spark) -> void:
	var k := s.age / SPARK_TIME
	var head := s.actor.top() + Vector2(0.0, -6.0)
	for i in SPARK_LINES:
		var dir := Vector2.from_angle(lerpf(-PI * 0.85, -PI * 0.15, float(i) / (SPARK_LINES - 1)))
		var from := head + dir * (4.0 + 10.0 * k)
		draw_line(from, from + dir * SPARK_LENGTH * (1.0 - k), Color(BALL_COLOR, 1.0 - k), 2.0, true)



func _draw_fade() -> void:
	var a := 1.0 - clampf(_time / FADE_IN, 0.0, 1.0)
	a = maxf(a, clampf((_time - (END_TIME - FADE_OUT)) / FADE_OUT, 0.0, 1.0))
	if a <= 0.0:
		return
	var view := get_viewport_rect().size / _camera.zoom
	draw_rect(Rect2(_camera.position - view, view * 2.0), Color(BG_COLOR, a))
