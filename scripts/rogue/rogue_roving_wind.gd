extends RefCounted

const ID := "roving_eye"
const PUSH := "roving_wind_push"

var origin: Vector2
var grade: int
var hand: float
var followup: bool
var launch_time: float
var mount_offset := Vector3.INF
var pulse_at := -INF

var _curve: Vector2
var _landing: Vector2


func _init(run, start: Vector2, goal: Vector2, axis: Vector2, tier: int, side: float, second: bool) -> void:
	origin = start
	grade = tier
	hand = side
	followup = second
	var distance := start.distance_to(goal)
	var flank := axis.orthogonal() * hand * minf(distance * .20, 32.0 + grade * 1.8)
	_landing = run.clip_to_cave(start, start.lerp(goal, .64) + flank * (.62 if followup else .26))
	_curve = run.clip_to_cave(start, start.lerp(_landing, .44) + flank)
	launch_time = clampf(start.distance_to(_landing) / 487.0 + .16, .23, .66)


func launch_progress(age: float) -> float:
	return clampf(age / launch_time, 0.0, 1.0)


func launch_lift(age: float) -> float:
	return sin(PI * launch_progress(age)) * (16.0 + grade * 1.65)


func advance(run, field: Dictionary, dt: float) -> void:
	var last: Vector2 = field.pos
	var age := float(run.elapsed) - float(field.born)
	if age < launch_time + dt:
		var p := launch_progress(age)
		p += .16 * sin(PI * p)
		var point := origin.lerp(_curve, p).lerp(_curve.lerp(_landing, p), p)
		field.pos = run.clip_to_cave(last, point)
		var tangent := last.direction_to(field.pos)
		if not tangent.is_zero_approx(): field.axis = tangent
		return

	var aim: Vector2 = field.axis
	var focus: Dictionary = field.get("focus", {})
	if not focus.is_empty() and focus.hp > 0.0:
		var desired := last.direction_to(focus.pos)
		var closeness := 1.0 - smoothstep(20.0, float(field.radius) * 1.23, last.distance_to(focus.pos))
		desired = desired.rotated(hand * lerpf(.12, 1.28, closeness))
		if not desired.is_zero_approx():
			aim = aim.rotated(clampf(aim.angle_to(desired), -3.45 * dt, 3.45 * dt))

	# Test ahead before the narrow base reaches a wall so the funnel can steer along it.
	if not run.line_clear(last, last + aim * 30.0):
		var along := aim.rotated(hand * .88)
		if not run.line_clear(last, last + along * 33.0): along = aim.rotated(-hand * .88)
		aim = aim.rotated(clampf(aim.angle_to(along), -5.35 * dt, 5.35 * dt))
	field.pos = run.clip_to_cave(last, last + aim * (154.0 + float(field.rank) * 9.0) * dt)
	field.axis = aim
