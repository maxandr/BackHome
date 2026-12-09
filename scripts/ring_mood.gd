class_name RingMood
extends RefCounted
## An emotion of the player ring, described as data: waves running along the outline, a shiver,
## a heartbeat pulse, a hop and a centre shake. A new emotion is a new preset, not new code.
## All offsets are in world units around the ring's normal radius, so the ring keeps its size.

## Presets. Keys are the member names below; a missing key keeps its default (no motion).
## Neutral is the plain player ring: no waves, the player's color.
const NEUTRAL := {
	"color": Player.COLOR,
}
## Fear: no regular waves (they read as a polygon), only a fine uneven shiver, a shrunk ring and flinches.
const FEAR := {
	"color": Color(0.55, 0.65, 1.0),
	"tremble": 0.35, "tremble_speed": 52.0,
	"radius_shift": -1.6,
	"pulse": -1.1, "pulse_rate": 0.7,
	"jitter": 0.45,
}
## Joy: a round ring that hops, squashing on landing and stretching in the air.
const JOY := {
	"color": Color(1.0, 0.85, 0.3),
	"bounce": 4.0, "bounce_rate": 1.8,
	"squash": 1.5,
}
const ANGER := {
	"color": Color(1.0, 0.22, 0.18),
	"lobes": 5, "amplitude": 1.7, "sharpness": 4.0, "spin": 2.2,
	"tremble": 0.25, "tremble_speed": 28.0,
	"radius_shift": 1.4,
	"pulse": 1.6, "pulse_rate": 1.8,
	"jitter": 0.3,
}

# Shape of the shiver and the shake: two unrelated harmonics so the motion does not look periodic.
# High coprime harmonics, so the shiver never reads as a regular polygon; a slow flutter makes it uneven in time.
const TREMBLE_HARMONIC_A := 11.0
const TREMBLE_HARMONIC_B := 17.0
const TREMBLE_SPEED_RATIO := 1.37
const TREMBLE_PHASE := 1.3
const TREMBLE_FLUTTER := Vector2(3.1, 1.7)
const TREMBLE_FLUTTER_DEPTH := 0.4
const JITTER_FREQ := Vector2(71.3, 57.9)
const PULSE_SHARPNESS := 4.0
# Squash and stretch of a hop: how briefly the landing squash lasts, and the in-air stretch relative to it.
const SQUASH_SHARPNESS := 6.0
const STRETCH_RATIO := 0.4

var color := Color.WHITE
var lobes := 0              ## Waves around the ring.
var amplitude := 0.0        ## Wave height.
var sharpness := 1.0        ## 1 = smooth sine; higher = narrow spikes on a tight base.
var spin := 0.0             ## Wave rotation, rad/s.
var tremble := 0.0          ## High-frequency shiver height.
var tremble_speed := 0.0
var radius_shift := 0.0     ## Constant radius change (negative shrinks).
var pulse := 0.0            ## Heartbeat: extra radius at the peak of a beat.
var pulse_rate := 0.0       ## Beats per second.
var bounce := 0.0           ## Hop height.
var bounce_rate := 0.0      ## Hops per second.
var squash := 0.0           ## Landing squash (wider, flatter); the ring stretches upward in the air.
var jitter := 0.0           ## Centre shake.


func _init(preset: Dictionary) -> void:
	for key: String in preset:
		set(key, preset[key])


## Radius change at `angle` on the outline at time `t`.
func radius_offset(angle: float, t: float) -> float:
	var q := 0.5 + 0.5 * sin(lobes * angle + spin * t)
	var wave := amplitude * (2.0 * pow(q, sharpness) - 1.0)
	var flutter := 1.0 - TREMBLE_FLUTTER_DEPTH * (0.5 + 0.5 * sin(TREMBLE_FLUTTER.x * t) * sin(TREMBLE_FLUTTER.y * t))
	var shiver := tremble * flutter * 0.5 * (
		sin(TREMBLE_HARMONIC_A * angle + tremble_speed * t)
		+ sin(TREMBLE_HARMONIC_B * angle - tremble_speed * TREMBLE_SPEED_RATIO * t + TREMBLE_PHASE))
	var beat := pulse * pow(0.5 + 0.5 * sin(TAU * pulse_rate * t), PULSE_SHARPNESS)
	# cos(2 * angle) is positive at the sides and negative at top and bottom: + widens, - stretches upward.
	var ground := pow(1.0 - _hop_height(t), SQUASH_SHARPNESS)
	var squash_now := squash * ((1.0 + STRETCH_RATIO) * ground - STRETCH_RATIO)
	return wave + shiver + radius_shift + beat + squash_now * cos(2.0 * angle)


## Where the ring's centre is drawn relative to its real position at time `t`.
func center_offset(t: float) -> Vector2:
	var hop := Vector2(0.0, -bounce * _hop_height(t))
	var shake := Vector2(sin(t * JITTER_FREQ.x), cos(t * JITTER_FREQ.y)) * jitter
	return hop + shake


## Hop phase at time `t`: 0 on the ground, 1 at the top.
func _hop_height(t: float) -> float:
	return absf(sin(PI * bounce_rate * t))
