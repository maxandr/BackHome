class_name GearLayer
extends RefCounted
## A gear module of the player's ship that is also a weapon: hull parts (wings, pods) bolted to the ship, or drones
## orbiting it. Plain data class (ADR 0001): a new module is a new preset, whose "weapon" has a "kind" (a Weapon
## subclass). Index 0 of `Player.layers` is the innermost (shed last).
## Coordinates are ship-local pixels, +x is the nose. The module draws its `strokes` and fires from its `muzzles` in
## each of its frames: one frame on the hull (it turns, banks and stretches with the ship), or with `orbit_radius` > 0
## `copies` drone frames around the ship that keep their own spin. A muzzle fires along its direction from the
## frame's center (a muzzle at the center fires along the frame's facing).

const PRESETS: Array[Dictionary] = [
	{   # Wings: an arrowhead around the core with an exhaust chevron; scissor lasers from the nose.
		"color": Color(0.75, 1.0, 0.2), "hit_radius": 20.0,
		"strokes": [
			[Vector2(24, 0), Vector2(-16, 20), Vector2(-9, 13), Vector2(12, 4), Vector2(12, -4), Vector2(-9, -13),
				Vector2(-16, -20), Vector2(24, 0)],
			[Vector2(-13, 6), Vector2(-18, 0), Vector2(-13, -6)],
		],
		"muzzles": [Vector2(24, 0)],
		"weapon": {"kind": preload("res://scripts/laser_weapon.gd"), "interval": 1.5, "beams": 2, "sweep": 0.9, "duration": 0.5,
			"length": 900.0, "hit_cooldown": 0.12},
	},
	{   # Outer blades swept along the wings' leading edges: a homing missile from each blade's root and tip.
		"color": Color(1.0, 0.25, 0.85), "hit_radius": 26.0,
		"strokes": [
			[Vector2(8, 15), Vector2(-30, 38), Vector2(-25, 28), Vector2(-12, 22), Vector2(8, 15)],
			[Vector2(-4, 21), Vector2(-22, 31)],
			[Vector2(8, -15), Vector2(-30, -38), Vector2(-25, -28), Vector2(-12, -22), Vector2(8, -15)],
			[Vector2(-4, -21), Vector2(-22, -31)],
		],
		"muzzles": [Vector2(8, 15), Vector2(-30, 38), Vector2(8, -15), Vector2(-30, -38)],
		"weapon": {"kind": preload("res://scripts/missile_weapon.gd"), "interval": 1.1, "count": 1},
	},
	{   # Two spinning star drones on an orbit: chain lightning from each.
		"color": Color(0.2, 1.0, 0.45), "hit_radius": 30.0,
		"orbit_radius": 62.0, "orbit_speed": 1.8, "copies": 2, "spin": 5.0,
		"strokes": [
			[Vector2(9, 0), Vector2(2, 2), Vector2(0, 9), Vector2(-2, 2), Vector2(-9, 0), Vector2(-2, -2), Vector2(0, -9),
				Vector2(2, -2), Vector2(9, 0)],
			[Vector2(4, 4), Vector2(-4, 4), Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4)],
		],
		"muzzles": [Vector2.ZERO],
		"weapon": {"kind": preload("res://scripts/arc_weapon.gd"), "interval": 1.0, "reach": 300.0, "chain": 4, "chain_range": 180.0},
	},
]

const GLOW := {"brightness": 3.5, "core": 0.35, "reach": 16.0, "width": 1.0}   # NeonLine.Style preset: thin, sharp.
const KICK_DECAY := 9.0     # Per second: how fast the fire kick fades.
const KICK_GLOW := 1.8      # Extra brightness at the moment of firing.
const RECOIL := 5.0         # Px a hull module jumps back (a drone jumps out) at the moment of firing.
const DRONE_KICK_SCALE := 0.3   # Extra drone size at the moment of firing.
const MUZZLE_OFFSET := 2.0

static var _glow := GlowStyles.style("player_gear", GLOW)

var color := Color.WHITE
var hit_radius := 16.0   ## The player's hit radius while this is the outermost module.
var strokes: Array = []  ## Polylines in ship-local px; a closed one repeats its first point.
var muzzles: Array = []  ## Ship-local points the weapon fires from, in every frame.
var orbit_radius := 0.0  ## 0: bolted to the hull; otherwise drones at this distance from the ship's center.
var orbit_speed := 0.0   ## rad/s of the drones around the ship.
var copies := 1          ## Drones on the orbit.
var spin := 0.0          ## rad/s of each drone around its own center.
var weapon: Weapon
var kick := 0.0          ## 1 right after firing, fades to 0: the module recoils and flashes.
var _orbit_angle := 0.0
var _spin_angle := 0.0


func _init(preset: Dictionary) -> void:
	for key: String in preset:
		if key != "weapon":
			set(key, preset[key])
	var weapon_preset: Dictionary = preset["weapon"]
	weapon = weapon_preset["kind"].new(weapon_preset)
	weapon.color = color


func update(delta: float) -> void:
	_orbit_angle += orbit_speed * delta
	_spin_angle += spin * delta
	kick = maxf(0.0, kick - KICK_DECAY * delta)


func on_fired() -> void:
	kick = 1.0


## Where the module is drawn and fires from, given the ship's `hull` transform; `spread` pushes a dropped module
## outward (0 while worn).
func frames(hull: Transform2D, spread := 0.0) -> Array[Transform2D]:
	var recoil := RECOIL * _recoil_curve()
	if orbit_radius <= 0.0:
		return [hull * Transform2D(0.0, Vector2(-recoil - spread, 0.0))]
	var result: Array[Transform2D] = []
	var size := 1.0 + DRONE_KICK_SCALE * _recoil_curve()
	for i in copies:
		var around := Vector2.from_angle(_orbit_angle + TAU * i / copies) * (orbit_radius + recoil + spread)
		result.append(Transform2D(_spin_angle, Vector2.ONE * size, 0.0, hull.origin + around))
	return result


## One transform per muzzle per frame: origin at the muzzle, rotation along its firing direction.
func muzzle_frames(hull: Transform2D) -> Array[Transform2D]:
	var result: Array[Transform2D] = []
	for frame in frames(hull):
		for m: Vector2 in muzzles:
			var direction := frame.basis_xform(m if m != Vector2.ZERO else Vector2.RIGHT)
			result.append(Transform2D(direction.angle(), frame * m))
	return result


## Every muzzle point: where the module bursts when it drops.
func tips(hull: Transform2D) -> PackedVector2Array:
	var result := PackedVector2Array()
	for m in muzzle_frames(hull):
		result.append(m.origin)
	return result


func draw_glow(ci: CanvasItem, hull: Transform2D, strength := 1.0, spread := 0.0) -> void:
	var brightness := strength * (1.0 + kick * KICK_GLOW)
	for frame in frames(hull, spread):
		for stroke: Array in strokes:
			NeonLine.halo(ci, frame * PackedVector2Array(stroke), color, _glow, brightness)


## The kick shaped for motion: a snap back that eases home.
func _recoil_curve() -> float:
	return kick * kick
