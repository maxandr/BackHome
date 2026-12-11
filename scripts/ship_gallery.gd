extends Node2D
## Ship gallery: a separate map (numpad 5) that shows candidate ship designs in a grid, labeled, to pick a look
## for the player's ship. One row per family: the base design in the first column, its variations beside it.
## Top-down neon wireframes, nose up, each carrying the player's ring (frame and character, as in the arena) and
## gently bobbing with a flickering exhaust. A new design is a new entry in ROWS. No input besides the map switch.

const BG_COLOR := Color(0.012, 0.008, 0.03)
const SHIP_SCALE := 1.35                         # Design units to pixels.
const COLUMNS := 6                               # Grid columns; rows come from ROWS.
const GRID_TOP := 0.1                             # Top margin, 0..1 of the viewport: clear of the debug readout.
const ROW_SHIFT := -0.06                         # Ship centers above their cell's middle, 0..1 of a row: room for labels.
const LABEL_OFFSET := 74.0                       # Label distance below a ship's center, px.
const LABEL_SIZE := 14
const LABEL_COLOR := Color(0.75, 0.8, 1.0, 0.85)

const BOB_AMPLITUDE := 3.0                       # px.
const BOB_SPEED := 1.3                           # Radians per second.
const BOB_PHASE_STEP := 1.7                      # Phase offset between neighbors, so they do not bob in step.
const SWAY := 0.05                               # Max tilt, radians.
const FLAME_LENGTH := Vector2(7.0, 14.0)         # Exhaust length range in design units; it flickers within it.
const FLAME_FLICKER := 23.0
const FLAME_COLOR := Color(1.0, 0.55, 0.2)

const RING_RADIUS := 7.0                         # The player's frame ring, design units.
const CORE_RADIUS := 4.0                         # The character inside it, design units.
const RING_SEGMENTS := 32

const HULL_GLOW := {"brightness": 3.0, "core": 0.4, "reach": 18.0, "width": 1.0}
const FLAME_GLOW := {"brightness": 3.5, "core": 0.8, "reach": 14.0}

const MANTA_COLOR := Color(0.2, 1.0, 0.75)
const CRESCENT_COLOR := Color(0.7, 0.45, 1.0)

## Designs in design units: x starboard, y back (the nose points to -y). "center" strokes are drawn as they are,
## "half" strokes (x >= 0) are drawn and mirrored to port, "engines" are exhaust points (mirrored when x > 0),
## "ring" is where the player's ring sits; strokes keep clear of it. Crescent arcs are centered on the ring.
const ROWS: Array = [
	[   # A: Manta family, flying wings.
		{
			"name": "A1  Manta",
			"color": MANTA_COLOR,
			"ring": Vector2(0, 5),
			"center": [],
			"half": [
				[Vector2(0, -30), Vector2(10, -24), Vector2(22, -10), Vector2(46, 8), Vector2(48, 16), Vector2(32, 13),
					Vector2(18, 20), Vector2(9, 15), Vector2(0, 21)],
				[Vector2(0, -25), Vector2(5, -19), Vector2(5, -11), Vector2(0, -7)],
				[Vector2(12, -8), Vector2(30, 6), Vector2(34, 11)],
			],
			"engines": [Vector2(9, 16)],
		},
		{
			"name": "A2  Stingray",
			"color": Color(0.2, 0.9, 1.0),
			"ring": Vector2(0, 5),
			"center": [],
			"half": [
				# Wing tips swept far back, a long tail.
				[Vector2(0, -30), Vector2(9, -24), Vector2(20, -12), Vector2(42, 4), Vector2(50, 22), Vector2(36, 16),
					Vector2(20, 20), Vector2(10, 16), Vector2(4, 20), Vector2(2, 36), Vector2(0, 40)],
				[Vector2(0, -25), Vector2(5, -19), Vector2(5, -11), Vector2(0, -7)],
				[Vector2(12, -8), Vector2(34, 8), Vector2(44, 18)],
			],
			"engines": [Vector2(10, 17)],
		},
		{
			"name": "A3  Bat",
			"color": Color(0.3, 1.0, 0.45),
			"ring": Vector2(0, 5),
			"center": [],
			"half": [
				# Scalloped trailing edge.
				[Vector2(0, -28), Vector2(10, -22), Vector2(24, -8), Vector2(44, 0), Vector2(50, 6), Vector2(46, 16),
					Vector2(38, 12), Vector2(32, 18), Vector2(24, 13), Vector2(16, 20), Vector2(9, 14), Vector2(0, 20)],
				[Vector2(0, -24), Vector2(5, -18), Vector2(5, -10), Vector2(0, -6)],
				[Vector2(14, -6), Vector2(40, 4)],
			],
			"engines": [Vector2(9, 15)],
		},
		{
			"name": "A4  Delta",
			"color": Color(0.1, 0.85, 0.6),
			"ring": Vector2(0, 6),
			"center": [],
			"half": [
				# Straight triangular wing.
				[Vector2(0, -36), Vector2(8, -24), Vector2(40, 14), Vector2(40, 18), Vector2(14, 18), Vector2(10, 22),
					Vector2(0, 22)],
				[Vector2(0, -28), Vector2(4, -22), Vector2(4, -14), Vector2(0, -10)],
				[Vector2(10, -6), Vector2(28, 12)],
			],
			"engines": [Vector2(5, 22)],
		},
		{
			"name": "A5  Pod Wing",
			"color": Color(0.45, 1.0, 0.85),
			"ring": Vector2(0, 5),
			"center": [],
			"half": [
				# Leading edge into a wingtip pod, trailing edge out of it.
				[Vector2(0, -30), Vector2(10, -24), Vector2(22, -10), Vector2(40, 2)],
				[Vector2(40, 12), Vector2(30, 13), Vector2(18, 20), Vector2(9, 15), Vector2(0, 21)],
				[Vector2(44, -8), Vector2(48, -2), Vector2(48, 18), Vector2(44, 20), Vector2(40, 18), Vector2(40, -2),
					Vector2(44, -8)],
				[Vector2(0, -25), Vector2(5, -19), Vector2(5, -11), Vector2(0, -7)],
			],
			"engines": [Vector2(44, 20), Vector2(9, 16)],
		},
		{
			"name": "A6  Canard",
			"color": Color(0.2, 1.0, 0.6),
			"ring": Vector2(0, 5),
			"center": [],
			"half": [
				# Split nose, canards beside it.
				[Vector2(4, -34), Vector2(8, -24), Vector2(22, -10), Vector2(46, 8), Vector2(48, 16), Vector2(32, 13),
					Vector2(18, 20), Vector2(9, 15), Vector2(0, 21)],
				[Vector2(4, -34), Vector2(2, -22), Vector2(0, -20)],
				[Vector2(9, -22), Vector2(20, -30), Vector2(22, -26), Vector2(15, -17)],
				[Vector2(0, -16), Vector2(4, -12), Vector2(4, -8), Vector2(0, -6)],
				[Vector2(12, -8), Vector2(30, 6), Vector2(34, 11)],
			],
			"engines": [Vector2(9, 16)],
		},
	],
	[   # B: Crescent family, ring-shaped hulls around the player's ring.
		{
			"name": "B1  Crescent",
			"color": CRESCENT_COLOR,
			"ring": Vector2(0, 4),
			"center": [],
			"half": [
				# C-shaped hull open to the front with pincers: inner arc, pincer tip, outer arc.
				[Vector2(0, 24), Vector2(10, 21.3), Vector2(17.3, 14), Vector2(20, 4), Vector2(17.3, -6),
					Vector2(11.5, -12.4), Vector2(9, -32), Vector2(17.2, -20.6), Vector2(26, -11), Vector2(30, 4),
					Vector2(26, 19), Vector2(15, 30), Vector2(0, 34)],
				# Spokes from the ring to the hull.
				[Vector2(10, 4), Vector2(20, 4)],
				[Vector2(5.5, 11.5), Vector2(10, 21.3)],
			],
			"engines": [Vector2(8, 33)],
		},
		{
			"name": "B2  Halo",
			"color": Color(0.55, 0.5, 1.0),
			"ring": Vector2(0, 4),
			"center": [],
			"half": [
				# Closed inner ring, outer hull with two forward prongs.
				[Vector2(0, -12), Vector2(8, -9.9), Vector2(13.9, -4), Vector2(16, 4), Vector2(13.9, 12),
					Vector2(8, 17.9), Vector2(0, 20)],
				[Vector2(4, -19.7), Vector2(4, -36), Vector2(8.2, -30), Vector2(8.2, -18.6), Vector2(17.5, -12.5),
					Vector2(23, -2.9), Vector2(23.6, 8.2), Vector2(19.3, 18.3), Vector2(10.8, 25.4), Vector2(0, 28)],
				# Spokes.
				[Vector2(6.4, -2.4), Vector2(11.3, -7.3)],
				[Vector2(9, 4), Vector2(16, 4)],
				[Vector2(6.4, 10.4), Vector2(11.3, 15.3)],
			],
			"engines": [Vector2(8.2, 26.6)],
		},
		{
			"name": "B3  Horseshoe",
			"color": Color(0.85, 0.4, 1.0),
			"ring": Vector2(0, 4),
			"center": [],
			"half": [
				# Wide open front, thick hull, tips curling inward.
				[Vector2(0, 22), Vector2(8.3, 20), Vector2(14.7, 14.3), Vector2(17.8, 6.3), Vector2(16.9, -2.2),
					Vector2(10, -24), Vector2(24.6, -13.2), Vector2(29.5, -1.2), Vector2(29, 11.8), Vector2(23, 23.3),
					Vector2(12.7, 31.2), Vector2(0, 34)],
				[Vector2(9, 4), Vector2(18, 4)],
				[Vector2(4.5, 11.8), Vector2(9, 19.6)],
			],
			"engines": [Vector2(10.3, 32.2)],
		},
		{
			"name": "B4  Guard Arc",
			"color": Color(0.6, 0.35, 0.95),
			"ring": Vector2(0, 4),
			"center": [],
			"half": [
				# Narrow hull, blunt front end.
				[Vector2(0, 18), Vector2(6.6, 16.4), Vector2(11.6, 11.8), Vector2(13.9, 5.5), Vector2(13, -1.2),
					Vector2(9, -6.7), Vector2(13.5, -12.1), Vector2(19.5, -3.9), Vector2(20.9, 6.2), Vector2(17.4, 15.7),
					Vector2(9.9, 22.5), Vector2(0, 25)],
				# Separate outer guard arc on two struts.
				[Vector2(9.6, -22.3), Vector2(19.8, -15.8), Vector2(26.3, -5.6), Vector2(27.9, 6.4), Vector2(24.2, 18),
					Vector2(16.1, 26.9), Vector2(4.9, 31.6)],
				[Vector2(18.2, -6.5), Vector2(24.2, -10)],
				[Vector2(18.2, 14.5), Vector2(24.2, 18)],
				[Vector2(9, 4), Vector2(14, 4)],
			],
			"engines": [Vector2(5.4, 24.3)],
		},
		{
			"name": "B5  Claw",
			"color": Color(0.75, 0.55, 1.0),
			"ring": Vector2(0, 4),
			"center": [],
			"half": [
				# Round crescent (arcs every 10 degrees) with straight pincers as in B1 and a dagger spike between
				# them: inner arc r18, pincer up to its tip and back, outer arc r28.
				[Vector2(0, 22), Vector2(3.1, 21.7), Vector2(6.2, 20.9), Vector2(9, 19.6), Vector2(11.6, 17.8),
					Vector2(13.8, 15.6), Vector2(15.6, 13), Vector2(16.9, 10.2), Vector2(17.7, 7.1), Vector2(18, 4),
					Vector2(17.7, 0.9), Vector2(16.9, -2.2), Vector2(15.6, -5), Vector2(13.8, -7.6), Vector2(11.6, -9.8),
					Vector2(10.3, -10.7), Vector2(8, -31), Vector2(16.1, -18.9), Vector2(18, -17.4), Vector2(21.4, -14), Vector2(24.2, -10), Vector2(26.3, -5.6), Vector2(27.6, -0.9),
					Vector2(28, 4), Vector2(27.6, 8.9), Vector2(26.3, 13.6), Vector2(24.2, 18), Vector2(21.4, 22),
					Vector2(18, 25.4), Vector2(14, 28.2), Vector2(9.6, 30.3), Vector2(4.9, 31.6), Vector2(0, 32)],
				[Vector2(0, -6), Vector2(3, -12), Vector2(0, -32)],
				# Spokes from the ring to the hull, as in B1.
				[Vector2(9, 4), Vector2(18, 4)],
				[Vector2(4.5, 11.8), Vector2(9, 19.6)],
			],
			"engines": [Vector2(14, 28.2)],
		},
		{
			"name": "B6  Finned",
			"color": Color(0.65, 0.4, 1.0),
			"ring": Vector2(0, 4),
			"center": [],
			"half": [
				[Vector2(0, 24), Vector2(10, 21.3), Vector2(17.3, 14), Vector2(20, 4), Vector2(17.3, -6),
					Vector2(11.5, -12.4), Vector2(9, -32), Vector2(17.2, -20.6), Vector2(26, -11), Vector2(30, 4),
					Vector2(26, 19), Vector2(15, 30), Vector2(0, 34)],
				# Side fins.
				[Vector2(29.5, 9.2), Vector2(40, 16), Vector2(40, 26), Vector2(24.6, 21.2)],
				[Vector2(10, 4), Vector2(20, 4)],
				[Vector2(5.5, 11.5), Vector2(10, 21.3)],
			],
			"engines": [Vector2(36, 25), Vector2(8, 33)],
		},
	],
	[   # C: new directions.
		{
			"name": "C1  Needle",
			"color": Color(0.3, 0.65, 1.0),
			"ring": Vector2(0, 3),
			"center": [],
			"half": [
				# Long thin hull, the ring caged in a bulge midway.
				[Vector2(0, -50), Vector2(3, -40), Vector2(4, -12), Vector2(10, -8), Vector2(11, 14), Vector2(4, 18),
					Vector2(3, 36), Vector2(0, 40)],
				[Vector2(4, -26), Vector2(11, -21), Vector2(11, -18), Vector2(4, -19)],
				[Vector2(3, 26), Vector2(14, 34), Vector2(14, 38), Vector2(3, 34)],
			],
			"engines": [Vector2(0, 40), Vector2(12, 38)],
		},
		{
			"name": "C2  Hex Carrier",
			"color": Color(1.0, 0.75, 0.25),
			"ring": Vector2(0, 0),
			"center": [],
			"half": [
				# Flat hexagon disc, inner hexagon around the ring, radial panel lines.
				[Vector2(0, -32), Vector2(26, -16), Vector2(26, 16), Vector2(0, 32)],
				[Vector2(0, -13), Vector2(11, -7), Vector2(11, 7), Vector2(0, 13)],
				[Vector2(11, -7), Vector2(26, -16)],
				[Vector2(11, 7), Vector2(26, 16)],
				[Vector2(0, -13), Vector2(0, -32)],
			],
			"engines": [Vector2(13, 24)],
		},
		{
			"name": "C3  Moth",
			"color": Color(1.0, 0.35, 0.6),
			"ring": Vector2(0, 2),
			"center": [],
			"half": [
				# Forward-swept wings, small rear wings.
				[Vector2(0, -20), Vector2(7, -14), Vector2(10, -6), Vector2(30, -26), Vector2(38, -24), Vector2(34, -6),
					Vector2(24, 10), Vector2(10, 14), Vector2(6, 22), Vector2(0, 24)],
				[Vector2(13, -5), Vector2(32, -22)],
				[Vector2(10, 14), Vector2(20, 24), Vector2(18, 28), Vector2(6, 22)],
			],
			"engines": [Vector2(3, 24)],
		},
	],
]


## A design's strokes in design units, built once, and its grid cell.
class ShipShape:
	var color: Color
	var label: String
	var strokes: Array[PackedVector2Array] = []
	var engines := PackedVector2Array()
	var ring := Vector2.ZERO
	var cell := Vector2i.ZERO                    # (column, row).


var _glow: Node2D   ## The glow layer: redraw it each frame.
var _glow_canvas: CanvasGlow
var _hull_glow := GlowStyles.style("gallery_hull", HULL_GLOW)
var _flame_glow := GlowStyles.style("gallery_flame", FLAME_GLOW)
# The arena's player styles, so the ring looks and tunes the same as in the game.
var _ring_glow := GlowStyles.style("player", Player.GLOW)
var _core_glow := GlowStyles.style("player_character", Player.CHARACTER_GLOW)
var _ships: Array[ShipShape] = []
var _time := 0.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(BG_COLOR)
	for row in ROWS.size():
		var designs: Array = ROWS[row]
		for column in designs.size():
			_ships.append(_build_shape(designs[column], Vector2i(column, row)))
	_glow = NeonLine.add_glow(self, _draw_glow, GlowStyles.tonemap_material())
	_glow_canvas = CanvasGlow.new(_glow)


static func _build_shape(design: Dictionary, cell: Vector2i) -> ShipShape:
	var shape := ShipShape.new()
	shape.color = design["color"]
	shape.label = design["name"]
	shape.ring = design["ring"]
	shape.cell = cell
	for stroke: Array in design["center"]:
		shape.strokes.append(PackedVector2Array(stroke))
	for stroke: Array in design["half"]:
		shape.strokes.append(PackedVector2Array(stroke))
		shape.strokes.append(_mirrored(PackedVector2Array(stroke)))
	for p: Vector2 in design["engines"]:
		shape.engines.append(p)
		if p.x > 0.0:
			shape.engines.append(Vector2(-p.x, p.y))
	return shape


static func _mirrored(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in points:
		result.append(Vector2(-p.x, p.y))
	return result


func _process(delta: float) -> void:
	_time += delta
	_glow.queue_redraw()
	queue_redraw()


## Resting center of a grid cell, px.
func _cell_center(cell: Vector2i) -> Vector2:
	var size := get_viewport_rect().size
	var top := size.y * GRID_TOP
	return Vector2(size.x * (cell.x + 0.5) / COLUMNS, top + (size.y - top) * (cell.y + 0.5 + ROW_SHIFT) / ROWS.size())


## A ship's placement this frame: its cell center, bobbing and swaying.
func _ship_transform(ship: ShipShape) -> Transform2D:
	var phase := _time * BOB_SPEED + (ship.cell.x + ship.cell.y * COLUMNS) * BOB_PHASE_STEP
	var center := _cell_center(ship.cell) + Vector2(0.0, sin(phase) * BOB_AMPLITUDE)
	return Transform2D(sin(phase * 0.7) * SWAY, Vector2(SHIP_SCALE, SHIP_SCALE), 0.0, center)


func _draw_glow() -> void:
	for ship in _ships:
		var xf := _ship_transform(ship)
		for stroke in ship.strokes:
			NeonLine.halo(_glow_canvas, xf * stroke, ship.color, _hull_glow)
		NeonLine.halo(_glow_canvas, xf * NeonLine.circle_points(ship.ring, RING_RADIUS, RING_SEGMENTS), Player.FRAME_COLOR,
			_ring_glow)
		NeonLine.halo(_glow_canvas, xf * NeonLine.circle_points(ship.ring, CORE_RADIUS, RING_SEGMENTS),
			Player.CHARACTER_IDLE["color"], _core_glow)
		for e in ship.engines:
			var flicker := 0.5 + 0.5 * sin(_time * FLAME_FLICKER + e.x * 3.1 + ship.cell.x)
			var length := lerpf(FLAME_LENGTH.x, FLAME_LENGTH.y, flicker)
			NeonLine.halo(_glow_canvas, PackedVector2Array([xf * e, xf * (e + Vector2(0, length))]), FLAME_COLOR,
				_flame_glow, 0.6 + 0.4 * flicker)


## Labels under the ships.
func _draw() -> void:
	var font := ThemeDB.fallback_font
	var width := get_viewport_rect().size.x / COLUMNS
	for ship in _ships:
		var center := _cell_center(ship.cell)
		draw_string(font, Vector2(center.x - width * 0.5, center.y + LABEL_OFFSET), ship.label,
			HORIZONTAL_ALIGNMENT_CENTER, width, LABEL_SIZE, LABEL_COLOR)
