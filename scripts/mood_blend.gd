class_name MoodBlend
extends RefCounted
## Cross-fades one RingMood into the next: the outline offsets, the centre offset and the color are blended
## over `blend_time` with a smoothstep. Shared by every ring or figure whose shape follows a mood.

var _from: RingMood
var _to: RingMood
var _blend := 1.0
var _blend_time: float


func _init(start: RingMood, blend_time: float) -> void:
	_from = start
	_to = start
	_blend_time = blend_time


func current() -> RingMood:
	return _to


## Starts a cross-fade to `mood`; a change during a fade starts from the current target.
func set_mood(mood: RingMood) -> void:
	if mood == _to:
		return
	_from = _to
	_to = mood
	_blend = 0.0


func advance(delta: float) -> void:
	_blend = minf(1.0, _blend + delta / _blend_time)


func radius_offset(angle: float, t: float) -> float:
	return lerpf(_from.radius_offset(angle, t), _to.radius_offset(angle, t), _weight())


func center_offset(t: float) -> Vector2:
	return _from.center_offset(t).lerp(_to.center_offset(t), _weight())


func color() -> Color:
	return _from.color.lerp(_to.color, _weight())


func _weight() -> float:
	return smoothstep(0.0, 1.0, _blend)
