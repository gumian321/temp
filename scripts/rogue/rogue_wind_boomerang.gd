extends RefCounted

const RELEASE_HEIGHT := 19.0
const CONTACT := "wind_boomerang_contact"
const FADE := "wind_boomerang_fade"
const MAX_TRACE := 54

var origin: Vector2
var home: Vector2
var grade: int
var hand: float
var followup: bool
var departure: Vector2
var age := 0.0
var spent := false
var caught := false
var mount_offset := Vector3.INF
var catch_offset := Vector3.INF
# A sample stores ground x/y, lift in map pixels, and seconds since the throw.
var trace := PackedVector4Array()

var _path: Curve2D
var _length: float
var _turn: float
var _duration: float
var _focus: Dictionary
var _target_origin: Vector2
var _target_offset := Vector2.ZERO


func _init(run, start: Vector2, target: Dictionary, forward: Vector2, tier: int, side: float, second: bool) -> void:
	origin = start
	home = start
	grade = tier
	hand = side
	followup = second
	_focus = target
	_target_origin = target.pos
	var range_to_target := maxf(48.0, origin.distance_to(_target_origin))
	var goal: Vector2 = run.clip_to_cave(origin, origin + forward * range_to_target)
	var reach := origin.distance_to(goal)
	var width := minf(48.0 + grade * 5.4 + reach * .13, reach * .54 + 19.0)
	if followup: width *= .84
	for scale: float in [1.0, .61, .34, .15, 0.0]:
		_path = _bake(goal, forward, reach, width * scale)
		if _fits(run, _path): break
	_length = _path.get_baked_length()
	departure = origin.direction_to(_path.sample_baked(minf(12.0, _length)))
	if departure.is_zero_approx(): departure = forward
	_turn = clampf(_path.get_closest_offset(goal) / maxf(1.0, _length), .32, .68)
	_duration = clampf(_length / 465.0 + .13, .58, 2.57) * (.96 if followup else 1.0)
	record(origin)


func _bake(goal: Vector2, forward: Vector2, reach: float, width: float) -> Curve2D:
	var flank := forward.orthogonal() * hand
	var outbound := forward * (reach * .25) + flank * (width * .98)
	var turn := flank * (width * .94) - forward * minf(reach * .076, width * .21)
	var inbound := forward * (reach * .35) - flank * (width * .86)
	var path := Curve2D.new()
	path.bake_interval = 5.0
	path.add_point(origin, Vector2.ZERO, outbound)
	path.add_point(goal, turn, -turn * .94)
	path.add_point(origin, inbound)
	return path


static func _fits(run, path: Curve2D) -> bool:
	var previous := path.get_point_position(0)
	var length := path.get_baked_length()
	var samples := maxi(12, ceili(length / 37.0))
	for i in range(1, samples + 1):
		var next := path.sample_baked(length * float(i) / samples)
		if not run.line_clear(previous, next): return false
		previous = next
	return true


func duration() -> float:
	return _duration


func progress_at(time: float) -> float:
	return clampf(time / _duration, 0.0, 1.0)


func height_at(time: float) -> float:
	var progress := progress_at(time)
	var lift := sin(PI * progress) * lerpf(1.0, .58, progress)
	var rise := (24.0 + grade * 2.5) * (.79 if followup else 1.0)
	return RELEASE_HEIGHT + lift * rise


func spin_at(time: float) -> float:
	return hand * (TAU * (.28 + time * (1.72 + grade * .041)) + (.7 if followup else 0.0))


func destination(run, shot: Dictionary, dt: float) -> Vector2:
	age = minf(age + dt, _duration)
	var progress := progress_at(age)
	var travel := progress - .033 * sin(TAU * progress)
	if travel < _turn and float(_focus.hp) > 0.0:
		var movement := (Vector2(_focus.pos) - _target_origin).limit_length(60.0)
		_target_offset = _target_offset.move_toward(movement, dt * 162.0)
	var position := _path.sample_baked(travel * _length, true)
	var turn_blend := smoothstep(.12, _turn, travel) * (1.0 - smoothstep(_turn, .91, travel))
	var catch_blend := smoothstep(_turn + .06, 1.0, travel)
	home = run.cast_origin(shot.source_weapon)
	position += _target_offset * turn_blend + (home - origin) * catch_blend
	var step := position - Vector2(shot.pos)
	if not step.is_zero_approx(): shot.velocity = step / dt
	return position


func record(position: Vector2) -> void:
	var sample := Vector4(position.x, position.y, height_at(age), age)
	if trace.size() > 1 and age - trace[-2].w < .010:
		trace[-1] = sample
	else:
		trace.append(sample)
	if trace.size() > MAX_TRACE: trace.remove_at(0)
